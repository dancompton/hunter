#!/bin/bash
# run-hunter.sh -- Autonomous performance hunter agent loop
#
# Each hunter agent:
#   1. Picks the next available hunt (respecting dependencies)
#   2. Claims it atomically (mkdir-based lock)
#   3. Spawns a fresh agent CLI instance focused on that optimization scope
#   4. Writes findings to reports/ directory
#   5. Marks hunt complete, appends learnings, loops
#
# Key difference from task harness: agents do not leave changes in the target repo.
# Output goes to reports/.
#
# Usage:
#   ./run-hunter.sh [agent-name]
#   Example: ./run-hunter.sh hunter-1

set -euo pipefail

AGENT_NAME="${1:-hunter-$(date +%s)}"
HARNESS_DIR="$(cd "$(dirname "$0")/.." && pwd)"
HUNTS_DIR="$HARNESS_DIR/hunts"
PROJECT_ROOT="$HARNESS_DIR"
TARGET_REPO="$PROJECT_ROOT/target"
REPORTS_DIR="$PROJECT_ROOT/reports"
LOG_DIR="$HARNESS_DIR/logs"
LOCK_DIR="$HUNTS_DIR/.locks"
PROGRESS_FILE="$HARNESS_DIR/progress.txt"

# --- Configurable ---
MAX_TURNS="${MAX_TURNS:-300}"
WAIT_INTERVAL="${WAIT_INTERVAL:-10}"
MAX_EMPTY_WAITS="${MAX_EMPTY_WAITS:-360}"
# ENGINE: "claude" (default), "codex", or "copilot"
ENGINE="${ENGINE:-claude}"
# Override model selection with CODEX_MODEL, CLAUDE_MODEL, or COPILOT_MODEL.
CODEX_MODEL="${CODEX_MODEL:-gpt-5}"
CLAUDE_MODEL="${CLAUDE_MODEL:-}"
COPILOT_MODEL="${COPILOT_MODEL:-}"
# Set AGENT_UNSANDBOXED=1 to pass each CLI's non-interactive permission bypass flag.
AGENT_UNSANDBOXED="${AGENT_UNSANDBOXED:-0}"
# Copilot CLI needs explicit non-interactive permissions. Override when needed.
COPILOT_ALLOW_TOOLS="${COPILOT_ALLOW_TOOLS:-read,shell,write}"
COPILOT_AUTOPILOT="${COPILOT_AUTOPILOT:-$AGENT_UNSANDBOXED}"
COPILOT_MAX_AUTOPILOT_CONTINUES="${COPILOT_MAX_AUTOPILOT_CONTINUES:-$MAX_TURNS}"
# ---------------------

mkdir -p "$LOG_DIR" "$LOCK_DIR" "$REPORTS_DIR"
touch "$PROGRESS_FILE"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [$AGENT_NAME] $*" | tee -a "$LOG_DIR/$AGENT_NAME.log"
}

# Claim a hunt atomically using mkdir
claim_hunt() {
    local hunt_file="$1"
    local hunt_name="$(basename "$hunt_file" .md)"
    local lock_file="$LOCK_DIR/$hunt_name.lock"

    if mkdir "$lock_file" 2>/dev/null; then
        echo "$AGENT_NAME" > "$lock_file/owner"
        echo "$(date -Iseconds)" > "$lock_file/claimed_at"
        mv "$hunt_file" "$HUNTS_DIR/in_progress/"
        log "Claimed hunt: $hunt_name"
        return 0
    else
        return 1
    fi
}

# Release a hunt lock only if this hunter owns it.
release_hunt_lock() {
    local hunt_name="$1"
    local lock_file="$LOCK_DIR/$hunt_name.lock"

    [[ -d "$lock_file" ]] || return 0
    if [[ -f "$lock_file/owner" ]] && [[ "$(cat "$lock_file/owner")" == "$AGENT_NAME" ]]; then
        rm -rf "$lock_file"
        log "Released lock: $hunt_name"
    fi
}

# Complete a hunt
complete_hunt() {
    local hunt_name="$1"
    local status="$2" # "completed" or "blocked"

    mv "$HUNTS_DIR/in_progress/$hunt_name.md" "$HUNTS_DIR/$status/"
    release_hunt_lock "$hunt_name"
    log "Hunt $hunt_name -> $status"
}

# Check if hunt dependencies are met
check_dependencies() {
    local hunt_file="$1"
    local deps=$(grep "^## Dependencies:" "$hunt_file" | sed 's/## Dependencies: //')

    if [[ "$deps" == "None" ]] || [[ -z "$deps" ]]; then
        return 0
    fi

    # Handle "ALL other hunts" -- wait until backlog and in_progress are empty
    # (except for this hunt itself, which is still in backlog when checked)
    if [[ "$deps" == *"ALL"* ]]; then
        local hunt_basename="$(basename "$hunt_file")"
        local other_backlog=$(find "$HUNTS_DIR/backlog/" -name "*.md" ! -name "$hunt_basename" 2>/dev/null | wc -l)
        local other_inprog=$(find "$HUNTS_DIR/in_progress/" -name "*.md" 2>/dev/null | wc -l)
        if [[ "$other_backlog" -gt 0 ]] || [[ "$other_inprog" -gt 0 ]]; then
            return 1
        fi
        return 0
    fi

    # Handle "AT_LEAST_N_ADAPTIVE" -- wait until N+ adaptive hunts are completed.
    # Adaptive = anything numbered 5+ that isn't a known coordinator hunt
    # (50 mid-pipeline-feedback, 99 final-report). Generator hunts may emit
    # follow-up hunts in the 100+ range, so the upper bound here cannot be 49.
    if [[ "$deps" == *"AT_LEAST_"* ]]; then
        local min_count
        min_count=$(printf '%s\n' "$deps" | sed -nE 's/.*AT_LEAST_([0-9]+).*/\1/p')
        local adaptive_completed
        adaptive_completed=$(find "$HUNTS_DIR/completed/" -name "*.md" -printf '%f\n' 2>/dev/null \
            | sed 's/\.md$//' \
            | grep -E '^[0-9]+' \
            | awk -F'-' '{n=int($1); if(n>=5 && n!=50 && n!=99) print}' \
            | wc -l || true)
        if [[ "$adaptive_completed" -ge "$min_count" ]]; then
            return 0
        fi
        return 1
    fi

    # Parse dependencies (e.g., "01-codebase-map" or "Task 01")
    local dep_ids
    dep_ids=$(printf '%s\n' "$deps" | grep -Eo '[0-9]+-[A-Za-z0-9_-]+' || true)
    if [[ -z "$dep_ids" ]]; then
        dep_ids=$(printf '%s\n' "$deps" | grep -Eo '[0-9]+' || true)
    fi
    for dep in $dep_ids; do
        # Check if dependency is completed (match by prefix)
        local prefix
        prefix=$(printf '%s\n' "$dep" | sed -nE 's/^([0-9]+).*/\1/p')
        local padded=$(printf "%02d" "$((10#$prefix))")
        if ! ls "$HUNTS_DIR/completed/"*"$padded"* >/dev/null 2>&1; then
            return 1
        fi
    done
    return 0
}

# Priority ordering: bootstrap pipeline first, then adaptive hunts by number.
PRIORITY_ORDER=(
    # Phase 0: Codebase cartography (parallel where dependencies allow)
    "00-codebase-and-schema"
    "01-go-postgres-static-analysis"
    "02-performance-archaeology"
    # Phase 1: Hunt generation and targeted expansion
    "03-performance-playbook-and-hunt-generation"
    "04-performance-patch-archaeology"
    "05-optimization-hunt-generation"
    # Phase 2: Adaptive hunts (generated by 03/04/05 and picked up by fallback loop)
    # Phase 3: Mid-pipeline feedback
    "50-mid-pipeline-feedback"
    # Phase 4: Final report
    "99-final-report"
)

# Get next available hunt (priority-ordered, skip already-locked hunts)
get_next_hunt() {
    # First, try priority-ordered hunts
    for hunt_name in "${PRIORITY_ORDER[@]}"; do
        local hunt_file="$HUNTS_DIR/backlog/$hunt_name.md"
        [[ -f "$hunt_file" ]] || continue
        # Skip if already locked by another hunter
        [[ -d "$LOCK_DIR/$hunt_name.lock" ]] && continue
        if check_dependencies "$hunt_file"; then
            echo "$hunt_file"
            return 0
        fi
    done

    # Fallback: any remaining hunt not in the priority list (future additions)
    for hunt_file in "$HUNTS_DIR/backlog/"*.md; do
        [[ -f "$hunt_file" ]] || continue
        local name="$(basename "$hunt_file" .md)"
        # Skip if already locked by another hunter
        [[ -d "$LOCK_DIR/$name.lock" ]] && continue
        # Skip if already in priority list (would have been found above)
        local in_list=false
        for p in "${PRIORITY_ORDER[@]}"; do
            [[ "$name" == "$p" ]] && in_list=true && break
        done
        $in_list && continue
        if check_dependencies "$hunt_file"; then
            echo "$hunt_file"
            return 0
        fi
    done
    return 1
}

# Count existing reports to assign next finding number
get_next_finding_number() {
    local count=$(find "$REPORTS_DIR" -name "HUNT-*.md" 2>/dev/null | wc -l)
    printf "%03d" $((count + 1))
}

# Build the prompt for the selected agent CLI
build_prompt() {
    local hunt_file="$1"
    local hunt_content="$(cat "$hunt_file")"
    local progress="$(cat "$PROGRESS_FILE")"

    # Always inject the agent guide
    local agent_guide="$(cat "$HARNESS_DIR/AGENT_GUIDE.md")"

    # Always include existing reports for dedup (lightweight -- just titles)
    local existing_reports=""
    if ls "$REPORTS_DIR"/HUNT-*.md >/dev/null 2>&1; then
        existing_reports="$(for f in "$REPORTS_DIR"/HUNT-*.md; do head -3 "$f"; echo "---"; done)"
    fi

    cat <<PROMPT
You are an autonomous performance reviewer analyzing an open-source Go codebase, with special attention to Postgres-backed data paths.
You are agent "$AGENT_NAME". Each iteration starts with a fresh context window.

## Rules of Engagement
- Work only on repositories the operator is authorized to review.
- Use static source analysis, local build/test commands, targeted local benchmarks, local profiling, and local query-plan inspection only.
- Do not contact live third-party services, production infrastructure, shared databases, or real users.
- Do not run uncontrolled load tests or benchmarks against remote services.
- Do not leave source modifications under $TARGET_REPO. If an in-package Go benchmark is necessary, create the smallest temporary `_test.go`, run the targeted benchmark, remove the file, and include the benchmark source or patch in the report.
- Write review output only under $REPORTS_DIR and harness state directories.
- Keep the investigation within an approximate budget of $MAX_TURNS agent turns.

## Target Repository
The codebase to audit is at: $TARGET_REPO
Write all reports to: $REPORTS_DIR

## Agent Guide
$agent_guide

## Existing Reports (dedup context only)
$existing_reports

Existing reports are provided so you can avoid duplicates. Do not re-audit a
closed hypothesis unless \`reports/PRIOR_COVERAGE.md\` explicitly marks it as
worth revisiting. If your assigned hunt duplicates an existing optimization hypothesis and
file scope, output \`HUNT_BLOCKED: duplicates HUNT-<NNN>\`.

Bootstrap/coordinator hunts are allowed to re-run because they refresh state and
may generate new backlog items. If they have no new work, complete them with a
short no-op summary rather than blocking the pipeline.

## Progress from Previous Hunters
$progress

## Your Hunt Assignment
$hunt_content

## Instructions
1. Read your hunt assignment carefully and follow its methodology.
2. Inspect available context with \`ls $REPORTS_DIR\` and \`ls $REPORTS_DIR/context\`.
3. Prefer source-backed performance reasoning over generic pattern matching.
4. For each confirmed performance finding or optimization opportunity, write one report to $REPORTS_DIR/HUNT-<NNN>-<slug>.md.
5. Use the report structure from AGENT_GUIDE.md and REPORT_TEMPLATE.md.
6. Include a local performance test, benchmark command, pprof observation, query-plan evidence, or a concrete benchmark patch. Prefer target-code performance tests over containerized toy examples.
7. If a hypothesis is disproven, write a concise \`-negative\` report only when that helps future deduplication.
8. Append reusable observations to $REPORTS_DIR/context/notes.md when they can guide later hunts.

## Finding Report Protocol
For each optimization found, write the report file, then output:
FINDING_REPORT: <filename> -- <severity> -- <one-line description>

## Completion Protocol
When you have completed the assigned review, output exactly:
HUNT_COMPLETE

Follow with a brief summary:
- Number of findings
- Performance impact breakdown
- Key locations examined

If blocked and unable to proceed, output exactly:
HUNT_BLOCKED: <reason>
PROMPT
}

# Append learnings to progress.txt
append_progress() {
    local hunt_name="$1"
    local response_file="$2"

    # Extract finding reports
    local findings=$(grep "FINDING_REPORT:" "$response_file" 2>/dev/null || echo "")
    local summary=$(sed -n '/HUNT_COMPLETE/,$ p' "$response_file" | tail -n +2 | head -20)
    if [[ -z "$summary" ]]; then
        summary="Hunt completed (no summary provided)"
    fi

    cat >> "$PROGRESS_FILE" <<EOF

[$(date '+%Y-%m-%d %H:%M:%S')] [$AGENT_NAME] Hunt: $hunt_name
$findings
$summary
---
EOF
    log "Appended learnings to progress.txt"
}

# === Main Loop ===
log "=== Hunter $AGENT_NAME starting ==="
log "Harness dir: $HARNESS_DIR"
log "Target repo: $TARGET_REPO"
log "Reports dir: $REPORTS_DIR"

case "$ENGINE" in
    claude|codex|copilot)
        ;;
    *)
        log "ERROR: Unsupported ENGINE '$ENGINE' (expected: claude, codex, or copilot)"
        exit 1
        ;;
esac

# Verify target repo exists
if [[ ! -d "$TARGET_REPO" ]]; then
    log "ERROR: Target repository not found at $TARGET_REPO"
    log "Clone the target repo first: git clone <url> $TARGET_REPO"
    exit 1
fi

CONSECUTIVE_EMPTY=0
ITERATION=0

while true; do
    ITERATION=$((ITERATION + 1))
    log "--- Iteration $ITERATION ---"

    # Get next hunt
    HUNT_FILE=$(get_next_hunt) || true

    if [[ -z "$HUNT_FILE" ]]; then
        IN_PROGRESS=$(find "$HUNTS_DIR/in_progress/" -name "*.md" 2>/dev/null | wc -l)
        BACKLOG=$(find "$HUNTS_DIR/backlog/" -name "*.md" 2>/dev/null | wc -l)

        if [[ "$IN_PROGRESS" -eq 0 ]] && [[ "$BACKLOG" -eq 0 ]]; then
            log "All hunts complete! Hunter shutting down."
            break
        fi

        CONSECUTIVE_EMPTY=$((CONSECUTIVE_EMPTY + 1))
        if [[ "$CONSECUTIVE_EMPTY" -ge "$MAX_EMPTY_WAITS" ]]; then
            log "No available hunts for $MAX_EMPTY_WAITS cycles. Shutting down."
            break
        fi

        log "No available hunts (in_progress: $IN_PROGRESS, backlog: $BACKLOG). Waiting ${WAIT_INTERVAL}s..."
        sleep "$WAIT_INTERVAL"
        continue
    fi

    CONSECUTIVE_EMPTY=0
    HUNT_NAME="$(basename "$HUNT_FILE" .md)"

    # Try to claim the hunt
    if ! claim_hunt "$HUNT_FILE"; then
        log "Failed to claim $HUNT_NAME (another hunter got it). Retrying..."
        continue
    fi

    # Build prompt and run the selected engine against the target repo (read-only).
    PROMPT=$(build_prompt "$HUNTS_DIR/in_progress/$HUNT_NAME.md")
    LOG_FILE="$LOG_DIR/${HUNT_NAME}_${AGENT_NAME}.log"
    RESULT_FILE="$LOG_DIR/${HUNT_NAME}_${AGENT_NAME}.result.txt"

    log "Executing hunt: $HUNT_NAME (engine=$ENGINE)"
    log "Log file: $LOG_FILE"

    set +e
    cd "$PROJECT_ROOT"
    case "$ENGINE" in
        codex)
            log "Codex (model=$CODEX_MODEL)"
            CODEX_ARGS=(
                -C "$PROJECT_ROOT"
                --model "$CODEX_MODEL"
                --color never
                --skip-git-repo-check
                --output-last-message "$RESULT_FILE"
            )
            if [[ "$AGENT_UNSANDBOXED" == "1" ]]; then
                CODEX_ARGS+=(--dangerously-bypass-approvals-and-sandbox)
            fi
            echo "$PROMPT" | codex exec "${CODEX_ARGS[@]}" - 2>&1 | tee "$LOG_FILE"
            EXIT_CODE=${PIPESTATUS[1]}
            ;;
        copilot)
            if [[ -n "$COPILOT_MODEL" ]]; then
                log "Copilot CLI (model=$COPILOT_MODEL)"
            else
                log "Copilot CLI (model=cli-default)"
            fi
            COPILOT_ARGS=(
                --silent
                --no-color
                --no-ask-user
            )
            if [[ -n "$COPILOT_MODEL" ]]; then
                COPILOT_ARGS+=(--model="$COPILOT_MODEL")
            fi
            if [[ "$COPILOT_AUTOPILOT" == "1" ]]; then
                COPILOT_ARGS+=(--autopilot --max-autopilot-continues="$COPILOT_MAX_AUTOPILOT_CONTINUES")
            fi
            if [[ "$AGENT_UNSANDBOXED" == "1" ]]; then
                COPILOT_ARGS+=(--allow-all)
            elif [[ -n "$COPILOT_ALLOW_TOOLS" ]]; then
                COPILOT_ARGS+=(--allow-tool="$COPILOT_ALLOW_TOOLS")
            fi
            echo "$PROMPT" | copilot "${COPILOT_ARGS[@]}" 2>&1 | tee "$LOG_FILE"
            EXIT_CODE=${PIPESTATUS[1]}
            ;;
        claude)
            CLAUDE_ARGS=(
                --print
                --verbose
                --output-format stream-json
                --disallowedTools Agent
                --max-turns "$MAX_TURNS"
            )
            if [[ -n "$CLAUDE_MODEL" ]]; then
                CLAUDE_ARGS+=(--model "$CLAUDE_MODEL")
            fi
            if [[ "$AGENT_UNSANDBOXED" == "1" ]]; then
                CLAUDE_ARGS+=(--dangerously-skip-permissions)
            fi
            echo "$PROMPT" | claude "${CLAUDE_ARGS[@]}" 2>&1 | tee "$LOG_FILE"
            EXIT_CODE=${PIPESTATUS[1]}
            ;;
    esac
    set -e

    if [[ "$ENGINE" == "codex" ]] && [[ -s "$RESULT_FILE" ]]; then
        RESPONSE_FILE="$RESULT_FILE"
    else
        RESPONSE_FILE="$LOG_FILE"
    fi

    log "Engine $ENGINE exited with code: $EXIT_CODE"

    # Count findings from this hunt
    FINDING_COUNT=$(grep -c "FINDING_REPORT:" "$RESPONSE_FILE" 2>/dev/null || echo "0")
    log "Findings reported: $FINDING_COUNT"

    # Check result
    if [[ $EXIT_CODE -eq 0 ]] && grep -q "HUNT_COMPLETE" "$RESPONSE_FILE"; then
        complete_hunt "$HUNT_NAME" "completed"
        append_progress "$HUNT_NAME" "$RESPONSE_FILE"
        log "Hunt $HUNT_NAME completed ($FINDING_COUNT findings)"

    elif grep -q "HUNT_BLOCKED" "$RESPONSE_FILE"; then
        REASON=$(grep "HUNT_BLOCKED" "$RESPONSE_FILE" | head -1 | sed 's/HUNT_BLOCKED: //')
        log "Hunt $HUNT_NAME blocked: $REASON"
        complete_hunt "$HUNT_NAME" "blocked"
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] [$AGENT_NAME] Hunt: $HUNT_NAME -- BLOCKED: $REASON" >> "$PROGRESS_FILE"
    else
        log "Hunt $HUNT_NAME failed (exit code: $EXIT_CODE). Moving to blocked."
        complete_hunt "$HUNT_NAME" "blocked"
        TAIL=$(tail -5 "$LOG_FILE" 2>/dev/null || echo "no output")
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] [$AGENT_NAME] Hunt: $HUNT_NAME -- FAILED (exit $EXIT_CODE). Last output: $TAIL" >> "$PROGRESS_FILE"
    fi

    sleep 2
done

log "=== Hunter $AGENT_NAME finished (${ITERATION} iterations) ==="

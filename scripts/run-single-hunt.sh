#!/bin/bash
# run-single-hunt.sh -- Run a specific hunt autonomously (one-shot, no loop)
#
# Usage:
#   ./run-single-hunt.sh 01-recon
#   ./run-single-hunt.sh 02-performance-archaeology
#
# Select an agent CLI with ENGINE=claude, ENGINE=codex, or ENGINE=copilot.

set -euo pipefail

HUNT_NAME="$1"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
HARNESS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
HUNTS_DIR="$HARNESS_DIR/hunts"
PROJECT_ROOT="$HARNESS_DIR"
TARGET_REPO="$PROJECT_ROOT/target"
REPORTS_DIR="$PROJECT_ROOT/reports"
LOG_DIR="$HARNESS_DIR/logs"
PROGRESS_FILE="$HARNESS_DIR/progress.txt"
MAX_TURNS="${MAX_TURNS:-150}"
ENGINE="${ENGINE:-claude}"
CODEX_MODEL="${CODEX_MODEL:-gpt-5}"
CLAUDE_MODEL="${CLAUDE_MODEL:-}"
AGENT_UNSANDBOXED="${AGENT_UNSANDBOXED:-0}"
COPILOT_MODEL="${COPILOT_MODEL:-}"
COPILOT_ALLOW_TOOLS="${COPILOT_ALLOW_TOOLS:-read,shell,write}"
COPILOT_AUTOPILOT="${COPILOT_AUTOPILOT:-$AGENT_UNSANDBOXED}"
COPILOT_MAX_AUTOPILOT_CONTINUES="${COPILOT_MAX_AUTOPILOT_CONTINUES:-$MAX_TURNS}"

mkdir -p "$LOG_DIR" "$REPORTS_DIR"
touch "$PROGRESS_FILE"

case "$ENGINE" in
    claude|codex|copilot)
        ;;
    *)
        echo "ERROR: Unsupported ENGINE '$ENGINE' (expected: claude, codex, or copilot)"
        exit 1
        ;;
esac

# Verify target exists
if [[ ! -d "$TARGET_REPO" ]]; then
    echo "ERROR: Target repository not found at $TARGET_REPO"
    echo "Clone the target repo first."
    exit 1
fi

# Find the hunt file
HUNT_FILE=""
for dir in backlog in_progress blocked completed; do
    if [[ -f "$HUNTS_DIR/$dir/$HUNT_NAME.md" ]]; then
        HUNT_FILE="$HUNTS_DIR/$dir/$HUNT_NAME.md"
        break
    fi
done

if [[ -z "$HUNT_FILE" ]]; then
    echo "Hunt not found: $HUNT_NAME"
    echo ""
    echo "Available hunts:"
    for dir in backlog in_progress blocked completed; do
        for f in "$HUNTS_DIR/$dir/"*.md; do
            [[ -f "$f" ]] && echo "  [$dir] $(basename "$f" .md)"
        done
    done
    exit 1
fi

echo "=== Running hunt: $HUNT_NAME ==="
echo "Hunt file: $HUNT_FILE"
echo "Target: $TARGET_REPO"
echo "Reports: $REPORTS_DIR"
echo ""

# Read hunt content and progress
HUNT_CONTENT="$(cat "$HUNT_FILE")"
PROGRESS="$(cat "$PROGRESS_FILE")"

# Always inject the agent guide
AGENT_GUIDE="$(cat "$HARNESS_DIR/AGENT_GUIDE.md")"

# Always include existing reports for dedup (lightweight -- just titles)
EXISTING_REPORTS=""
if ls "$REPORTS_DIR"/HUNT-*.md >/dev/null 2>&1; then
    EXISTING_REPORTS="$(for f in "$REPORTS_DIR"/HUNT-*.md; do head -3 "$f"; echo "---"; done)"
fi

# Build prompt
PROMPT="You are an autonomous performance reviewer analyzing an open-source Go codebase, with special attention to Postgres-backed data paths.

## Rules of Engagement
- Work only on repositories the operator is authorized to review.
- Use static source analysis, local build/test commands, targeted local benchmarks, local profiling, and local query-plan inspection only.
- Do not contact live third-party services, production infrastructure, shared databases, or real users.
- Do not run uncontrolled load tests or benchmarks against remote services.
- Do not leave source modifications under the target repository. If an in-package Go benchmark is necessary, create the smallest temporary \`_test.go\`, run the targeted benchmark, remove the file, and include the benchmark source or patch in the report.
- Keep the investigation within an approximate budget of $MAX_TURNS agent turns.

## Target Repository
The codebase to audit is at: $TARGET_REPO
Write all reports to: $REPORTS_DIR

## Agent Guide
$AGENT_GUIDE

## Existing Reports (dedup context only)
$EXISTING_REPORTS

## Progress from Previous Hunters
$PROGRESS

## Your Hunt Assignment
$HUNT_CONTENT

## Instructions
1. Read your hunt assignment carefully.
2. Check what context is available: run \`ls $REPORTS_DIR/\` and \`ls $REPORTS_DIR/context/\`. Read whatever is relevant to your hunt before starting.
3. Check existing reports to avoid duplicating findings.
4. Prioritize findings that require performance reasoning about the system -- not just pattern matching.
   Ask: could a grep find this? If yes, someone else already reported it.
5. For EACH performance finding or optimization opportunity, write a separate report file to $REPORTS_DIR/HUNT-<NNN>-<slug>.md
6. Quality over quantity. Unique findings over common ones.
7. Include a local performance test, benchmark command, pprof observation, query-plan evidence, or a concrete benchmark patch. Prefer target-code performance tests over containerized toy examples.
8. Append reusable observations to $REPORTS_DIR/context/notes.md when they can guide later hunts.

## Finding Report Protocol
For each optimization found, write the report file, then output:
FINDING_REPORT: <filename> -- <severity> -- <one-line description>

## Completion Protocol
When done, output:
HUNT_COMPLETE

Followed by a summary of findings."

LOG_FILE="$LOG_DIR/${HUNT_NAME}_manual.log"
RESULT_FILE="$LOG_DIR/${HUNT_NAME}_manual.result.txt"

echo "Launching agent engine: $ENGINE"
echo "Log: $LOG_FILE"
echo ""

cd "$PROJECT_ROOT"
case "$ENGINE" in
    codex)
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
        ;;
    copilot)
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
        ;;
    claude)
        CLAUDE_ARGS=(--print --output-format text --max-turns "$MAX_TURNS")
        if [[ -n "$CLAUDE_MODEL" ]]; then
            CLAUDE_ARGS+=(--model "$CLAUDE_MODEL")
        fi
        if [[ "$AGENT_UNSANDBOXED" == "1" ]]; then
            CLAUDE_ARGS+=(--dangerously-skip-permissions)
        fi
        echo "$PROMPT" | claude "${CLAUDE_ARGS[@]}" 2>&1 | tee "$LOG_FILE"
        ;;
esac

echo ""
echo "=== Hunt execution finished ==="

if [[ "$ENGINE" == "codex" ]] && [[ -s "$RESULT_FILE" ]]; then
    RESPONSE_FILE="$RESULT_FILE"
else
    RESPONSE_FILE="$LOG_FILE"
fi

# Count findings
FINDING_COUNT=$(grep -c "FINDING_REPORT:" "$RESPONSE_FILE" 2>/dev/null || echo "0")
echo "Findings reported: $FINDING_COUNT"

# Check if completed
if grep -q "HUNT_COMPLETE" "$RESPONSE_FILE"; then
    echo "Hunt reported HUNT_COMPLETE."
    echo "Move hunt to completed? (y/n)"
    read -r CONFIRM
    if [[ "$CONFIRM" == "y" ]]; then
        mv "$HUNT_FILE" "$HUNTS_DIR/completed/"
        echo "Hunt moved to completed."

        SUMMARY=$(sed -n '/HUNT_COMPLETE/,$ p' "$RESPONSE_FILE" | tail -n +2 | head -20)
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] [manual] Hunt: $HUNT_NAME" >> "$PROGRESS_FILE"
        echo "$SUMMARY" >> "$PROGRESS_FILE"
        echo "---" >> "$PROGRESS_FILE"
    fi
elif grep -q "HUNT_BLOCKED" "$RESPONSE_FILE"; then
    echo "Hunt reported BLOCKED."
    mv "$HUNT_FILE" "$HUNTS_DIR/blocked/"
else
    echo "Hunt did not report completion status."
fi

#!/bin/bash
# run-single-hunt.sh -- Run a specific hunt autonomously (one-shot, no loop)
#
# Usage:
#   ./run-single-hunt.sh 01-recon
#   ./run-single-hunt.sh 02-sql-injection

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
CLAUDE_MODEL="${CLAUDE_MODEL:-}"
AGENT_UNSANDBOXED="${AGENT_UNSANDBOXED:-0}"

mkdir -p "$LOG_DIR" "$REPORTS_DIR"
touch "$PROGRESS_FILE"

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
PROMPT="You are an autonomous security reviewer analyzing an open-source codebase.

## Rules of Engagement
- Work only on repositories the operator is authorized to review.
- Use static source analysis and local build/test commands only.
- Do not contact live third-party services, production infrastructure, or real users.
- Do not run load, fuzzing, exploit, or denial-of-service traffic.
- Do not modify source files under the target repository.
- Keep the investigation within an approximate budget of $MAX_TURNS Claude Code turns.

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
4. Prioritize findings that require REASONING about the system -- not just pattern matching.
   Ask: could a grep find this? If yes, someone else already reported it.
5. For EACH finding, write a separate report file to $REPORTS_DIR/HUNT-<NNN>-<slug>.md
6. Quality over quantity. Unique findings over common ones.
7. Include minimal local reproduction notes only. Do not write weaponized PoCs or live-service instructions.
8. Append reusable observations to $REPORTS_DIR/context/notes.md when they can guide later hunts.

## Completion Protocol
When done, output:
HUNT_COMPLETE

Followed by a summary of findings."

LOG_FILE="$LOG_DIR/${HUNT_NAME}_manual.log"

echo "Launching Claude Code..."
echo "Log: $LOG_FILE"
echo ""

cd "$PROJECT_ROOT"
CLAUDE_ARGS=(--print --output-format text --max-turns "$MAX_TURNS")
if [[ -n "$CLAUDE_MODEL" ]]; then
    CLAUDE_ARGS+=(--model "$CLAUDE_MODEL")
fi
if [[ "$AGENT_UNSANDBOXED" == "1" ]]; then
    CLAUDE_ARGS+=(--dangerously-skip-permissions)
fi
echo "$PROMPT" | claude "${CLAUDE_ARGS[@]}" 2>&1 | tee "$LOG_FILE"

echo ""
echo "=== Hunt execution finished ==="

RESPONSE_FILE="$LOG_FILE"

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

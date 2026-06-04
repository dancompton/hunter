#!/bin/bash
# run-parallel-hunt.sh -- Launch multiple performance reviewer agents in parallel
#
# Each hunter runs in a loop picking up optimization hunts autonomously.
# Coordination is via filesystem locks (mkdir-based).
# Cross-agent memory via progress.txt.
#
# Usage:
#   ./run-parallel-hunt.sh [num_hunters]
#   Default: 5 hunters
#
# Monitor: ./status.sh
# Stop:    kill $(cat ../.hunter-pids)

set -euo pipefail

NUM_HUNTERS="${1:-5}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
HARNESS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
PROJECT_ROOT="$HARNESS_DIR"
TARGET_REPO="$PROJECT_ROOT/target"
LOG_DIR="$HARNESS_DIR/logs"

mkdir -p "$LOG_DIR"

# Verify target repo exists
if [[ ! -d "$TARGET_REPO" ]]; then
    echo "ERROR: Target repository not found at $TARGET_REPO"
    echo ""
    echo "Usage:"
    echo "  1. Clone target repo:  git clone <url> $(dirname "$HARNESS_DIR")/../target"
    echo "  2. Run hunters:        $0 [num_hunters]"
    echo ""
    echo "Or use run-hunt.sh to do both steps at once."
    exit 1
fi

echo "================================================================"
echo "  Performance Hunter -- Launching $NUM_HUNTERS Parallel Agents"
echo "================================================================"
echo "  Target:        $TARGET_REPO"
echo "  Reports:       $PROJECT_ROOT/reports/"
echo "  Mode:          Autonomous agent CLI"
echo "  Engine:        ${ENGINE:-claude}"
echo "  Coordination:  mkdir-based filesystem locks"
echo "  Memory:        progress.txt (cross-agent)"
echo "================================================================"
echo ""
echo "  Hunt phases:"
echo "    Phase 0: Cartography -- Go packages, dependencies, schema, and history"
echo "    Phase 1: Planning -- performance playbook and scoped hunt generation"
echo "    Phase 2: Review -- targeted source analysis and local performance proofs"
echo "    Phase 3: Feedback -- deduplication and queue rebalancing"
echo "    Phase 4: Report -- consolidated findings"
echo "================================================================"
echo ""

PIDS=()

for i in $(seq 1 "$NUM_HUNTERS"); do
    HUNTER_NAME="hunter-$i"
    echo "Starting $HUNTER_NAME..."
    bash "$SCRIPT_DIR/run-hunter.sh" "$HUNTER_NAME" &
    PIDS+=($!)
    echo "  PID: ${PIDS[-1]}"

    # Stagger starts to reduce API contention
    # First hunter gets a head start for recon
    if [[ $i -eq 1 ]]; then
        sleep 10
    else
        sleep 5
    fi
done

echo ""
echo "=== All $NUM_HUNTERS hunters launched ==="
echo "PIDs: ${PIDS[*]}"
echo ""
echo "Monitor:      bash $SCRIPT_DIR/status.sh"
echo "Watch logs:   tail -f $LOG_DIR/hunter-*.log"
echo "View reports: ls -la $PROJECT_ROOT/reports/"
echo "Stop all:     kill ${PIDS[*]}"
echo ""

# Save PIDs for stop script
echo "${PIDS[*]}" > "$HARNESS_DIR/.hunter-pids"

# Supervisor: keep N hunters alive as long as there is work.
# A hunter dying mid-loop (set -e tripping in some post-completion path) is
# observed regularly. Without respawn, parallelism degrades to 1 within an
# iteration. We respawn dead hunters as long as backlog or in_progress is
# non-empty, then exit when there's no more work to do.
HUNTS_DIR="$HARNESS_DIR/hunts"
SUPERVISE_INTERVAL=20

while true; do
    BACKLOG=$(find "$HUNTS_DIR/backlog/" -name "*.md" 2>/dev/null | wc -l)
    INPROG=$(find "$HUNTS_DIR/in_progress/" -name "*.md" 2>/dev/null | wc -l)

    # Count alive hunters
    ALIVE=0
    for pid in "${PIDS[@]}"; do
        kill -0 "$pid" 2>/dev/null && ALIVE=$((ALIVE + 1))
    done

    # Exit condition: no work AND every hunter has exited.
    # (We deliberately do NOT exit the moment work runs out -- a hunter may be
    # mid-completion writing files. Wait for natural shutdown.)
    if [[ "$BACKLOG" -eq 0 ]] && [[ "$INPROG" -eq 0 ]] && [[ "$ALIVE" -eq 0 ]]; then
        break
    fi

    # If there is work remaining, respawn any dead slots.
    if [[ "$BACKLOG" -gt 0 ]] || [[ "$INPROG" -gt 0 ]]; then
        for i in "${!PIDS[@]}"; do
            pid="${PIDS[$i]}"
            if ! kill -0 "$pid" 2>/dev/null; then
                HUNTER_NAME="hunter-$((i + 1))"
                echo "[supervisor] $HUNTER_NAME (PID $pid) is dead -- respawning (backlog=$BACKLOG, in_progress=$INPROG)"
                bash "$SCRIPT_DIR/run-hunter.sh" "$HUNTER_NAME" &
                PIDS[$i]=$!
                echo "[supervisor]   New $HUNTER_NAME PID: ${PIDS[$i]}"
            fi
        done
        echo "${PIDS[*]}" > "$HARNESS_DIR/.hunter-pids"
    fi

    sleep "$SUPERVISE_INTERVAL"
done

echo ""
echo "=== All hunters finished ==="
echo ""

# Show summary
echo "================================================================"
echo "  Hunt Complete -- Results Summary"
echo "================================================================"
REPORT_COUNT=$(find "$PROJECT_ROOT/reports" -name "HUNT-*.md" 2>/dev/null | wc -l)
echo "  Total findings: $REPORT_COUNT"
echo "  Reports dir:    $PROJECT_ROOT/reports/"
echo ""

if [[ $REPORT_COUNT -gt 0 ]]; then
    echo "  Findings:"
    for f in "$PROJECT_ROOT/reports"/HUNT-*.md; do
        [[ -f "$f" ]] || continue
        TITLE=$(sed -n '1s/^# //p' "$f")
        SEVERITY=$( { grep "^## Severity:" "$f" | head -1 | sed 's/## Severity: //'; } 2>/dev/null || true)
        [[ -z "$SEVERITY" ]] && SEVERITY="Unknown"
        echo "    [$SEVERITY] $TITLE"
    done
    echo ""
    echo "  Run consolidation: bash $SCRIPT_DIR/consolidate-reports.sh"
fi
echo "================================================================"

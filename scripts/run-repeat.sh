#!/bin/bash
# run-repeat.sh -- Run the harness continuously, resetting between runs
#
# After each run completes, reseeds generator/coordinator hunts into backlog.
# Recon hunts (00-02) stay completed because the target does not change between runs.
#   Everything else stays in completed or gets cleaned up
#   Logs, locks, progress cleared
#
# Usage: ./run-repeat.sh [num_hunters] [max_runs]
#   Example: ./run-repeat.sh 5 3
#   max_runs: number of runs before stopping (default: infinite)

set -uo pipefail

# Don't let `set -e` kill the driver on transient errors. We want the loop
# to survive individual command failures (e.g., a find on an empty dir).
# Catch exits explicitly so the user can see the cause in repeat.log.
trap 'code=$?; echo "[repeat] driver exiting with status $code at line $LINENO (cmd: $BASH_COMMAND)"' EXIT

NUM_HUNTERS="${1:-5}"
MAX_RUNS="${2:-0}"  # 0 = infinite
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
HARNESS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
HUNTS_DIR="$HARNESS_DIR/hunts"
PROJECT_ROOT="$HARNESS_DIR"
CHECK_INTERVAL=600  # 10 minutes

# The hunts that get reset to backlog each run.
# Recon hunts (00-02) stay completed because the target does not change between runs.
BOOTSTRAP_HUNTS=(
    "03-threat-model-and-hunt-generation.md"
    "04-security-patch-archaeology.md"
    "05-creative-hunt-generation.md"
    "50-mid-pipeline-feedback.md"
    "90-feedback-amplification.md"
    "99-final-report.md"
)

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [repeat] $*"
}

wait_for_completion() {
    log "Monitoring harness (checking every ${CHECK_INTERVAL}s)..."
    while true; do
        sleep "$CHECK_INTERVAL"

        local backlog=$(find "$HUNTS_DIR/backlog/" -name "*.md" 2>/dev/null | wc -l)
        local in_progress=$(find "$HUNTS_DIR/in_progress/" -name "*.md" 2>/dev/null | wc -l)
        local completed=$(find "$HUNTS_DIR/completed/" -name "*.md" 2>/dev/null | wc -l)
        local blocked=$(find "$HUNTS_DIR/blocked/" -name "*.md" 2>/dev/null | wc -l)

        log "Status: backlog=$backlog in_progress=$in_progress completed=$completed blocked=$blocked"

        # Check if any hunters are still alive
        local hunters_alive=0
        if [[ -f "$HARNESS_DIR/.hunter-pids" ]]; then
            for pid in $(cat "$HARNESS_DIR/.hunter-pids"); do
                kill -0 "$pid" 2>/dev/null && hunters_alive=$((hunters_alive + 1))
            done
        fi

        if [[ "$backlog" -eq 0 ]] && [[ "$in_progress" -eq 0 ]]; then
            log "All hunts finished (completed=$completed, blocked=$blocked)"
            return 0
        fi

        if [[ "$hunters_alive" -eq 0 ]] && [[ "$in_progress" -eq 0 ]]; then
            log "All hunters stopped and nothing in progress. Treating as complete."
            return 0
        fi
    done
}

reset_to_generators() {
    log "Resetting backlog to bootstrap state..."

    # Kill any remaining hunter processes
    if [[ -f "$HARNESS_DIR/.hunter-pids" ]]; then
        for pid in $(cat "$HARNESS_DIR/.hunter-pids"); do
            kill "$pid" 2>/dev/null || true
        done
        sleep 2
    fi

    # Move everything from in_progress and blocked to completed
    for f in "$HUNTS_DIR/in_progress/"*.md "$HUNTS_DIR/blocked/"*.md; do
        [[ -f "$f" ]] && mv "$f" "$HUNTS_DIR/completed/"
    done

    # Move bootstrap hunts back to backlog (from wherever they are)
    for hunt in "${BOOTSTRAP_HUNTS[@]}"; do
        for dir in completed blocked in_progress; do
            if [[ -f "$HUNTS_DIR/$dir/$hunt" ]]; then
                mv "$HUNTS_DIR/$dir/$hunt" "$HUNTS_DIR/backlog/"
                break
            fi
        done
    done

    # Adaptive hunts (07+) that already completed STAY in completed. Re-running
    # them just produces rerun-negatives that flood the report corpus. The
    # generator hunts (04/05/06/50/90/99) above are the only ones that cycle back
    # to backlog -- they regenerate fresh adaptive hunts per pass using
    # PRIOR_COVERAGE.md. Stub files are pruned so replacement hunts don't block
    # on dead dependencies.
    for f in "$HUNTS_DIR/completed/"*.md; do
        [[ -f "$f" ]] || continue
        local name=$(basename "$f" .md)
        if grep -q "^# Stub:" "$f" 2>/dev/null; then
            rm -f "$f"  # remove stubs -- real hunts will re-run and satisfy deps
        fi
    done

    # Clear locks, logs, progress, PIDs. Preserve repeat.log -- the driver's
    # stdout is redirected to it; removing it leaves the driver writing to a
    # deleted inode and has caused silent driver death between iterations.
    rm -rf "$HUNTS_DIR/.locks"/*
    mkdir -p "$HUNTS_DIR/.locks"
    find "$HARNESS_DIR/logs" -maxdepth 1 -type f -name "*.log" ! -name "repeat.log" -delete
    : > "$HARNESS_DIR/progress.txt"
    : > "$HARNESS_DIR/.hunter-pids"

    log "Reset complete. Backlog:"
    ls "$HUNTS_DIR/backlog/" | sort | while read f; do log "  $f"; done
}

# === Main ===
if [[ "$MAX_RUNS" -gt 0 ]]; then
    log "=== Starting repeat run: $NUM_HUNTERS hunters, $MAX_RUNS runs ==="
else
    log "=== Starting continuous repeat run with $NUM_HUNTERS hunters ==="
fi

RUN=0
while true; do
    RUN=$((RUN + 1))
    log "=========================================="
    log "  Run $RUN$([ "$MAX_RUNS" -gt 0 ] && echo " of $MAX_RUNS" || true)"
    log "=========================================="

    # Start hunters
    log "Launching $NUM_HUNTERS hunters..."
    bash "$SCRIPT_DIR/run-parallel-hunt.sh" "$NUM_HUNTERS" &
    HARNESS_PID=$!

    # Wait for completion
    wait_for_completion

    # Wait for the harness process to actually exit
    wait "$HARNESS_PID" 2>/dev/null || true

    # Count findings
    finding_count=$(find "$PROJECT_ROOT/reports" -name "HUNT-*.md" 2>/dev/null | wc -l)
    log "Run $RUN complete. Total findings so far: $finding_count"

    # Stop if max runs reached
    if [[ "$MAX_RUNS" -gt 0 ]] && [[ "$RUN" -ge "$MAX_RUNS" ]]; then
        log "Reached max runs ($MAX_RUNS). Stopping."
        break
    fi

    # Reset for next run
    reset_to_generators
    log "Sleeping 10s before next run..."
    sleep 10
done

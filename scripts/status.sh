#!/bin/bash
# status.sh -- Show current status of all hunts, agents, and findings
set -euo pipefail

HARNESS_DIR="$(cd "$(dirname "$0")/.." && pwd)"
HUNTS_DIR="$HARNESS_DIR/hunts"
PROJECT_ROOT="$HARNESS_DIR"
REPORTS_DIR="$PROJECT_ROOT/reports"

echo "================================================================"
echo "  Performance Hunter -- Status Dashboard"
echo "================================================================"
echo ""

# Count hunts in each state
BACKLOG=$(find "$HUNTS_DIR/backlog/" -name "*.md" 2>/dev/null | wc -l)
IN_PROGRESS=$(find "$HUNTS_DIR/in_progress/" -name "*.md" 2>/dev/null | wc -l)
COMPLETED=$(find "$HUNTS_DIR/completed/" -name "*.md" 2>/dev/null | wc -l)
BLOCKED=$(find "$HUNTS_DIR/blocked/" -name "*.md" 2>/dev/null | wc -l)
TOTAL=$((BACKLOG + IN_PROGRESS + COMPLETED + BLOCKED))

echo "Hunt Progress: $COMPLETED/$TOTAL completed"
echo ""
echo "  Backlog:     $BACKLOG"
echo "  In Progress: $IN_PROGRESS"
echo "  Completed:   $COMPLETED"
echo "  Blocked:     $BLOCKED"
echo ""

# Show findings summary
echo "================================================================"
echo "  Findings"
echo "================================================================"
REPORT_COUNT=0
if [[ -d "$REPORTS_DIR" ]]; then
    REPORT_COUNT=$(find "$REPORTS_DIR" -name "HUNT-*.md" 2>/dev/null | wc -l)
fi
echo "  Total findings: $REPORT_COUNT"

if [[ $REPORT_COUNT -gt 0 ]]; then
    # Count by severity
    CRITICAL=$( (grep -l "## Severity: Critical" "$REPORTS_DIR"/HUNT-*.md 2>/dev/null || true) | wc -l )
    HIGH=$( (grep -l "## Severity: High" "$REPORTS_DIR"/HUNT-*.md 2>/dev/null || true) | wc -l )
    MEDIUM=$( (grep -l "## Severity: Medium" "$REPORTS_DIR"/HUNT-*.md 2>/dev/null || true) | wc -l )
    LOW=$( (grep -l "## Severity: Low" "$REPORTS_DIR"/HUNT-*.md 2>/dev/null || true) | wc -l )
    INFO=$( (grep -l "## Severity: Info" "$REPORTS_DIR"/HUNT-*.md 2>/dev/null || true) | wc -l )

    echo ""
    echo "  By Performance Impact:"
    [[ $CRITICAL -gt 0 ]] && echo "    Critical: $CRITICAL  !!!"
    [[ $HIGH -gt 0 ]]     && echo "    High:     $HIGH"
    [[ $MEDIUM -gt 0 ]]   && echo "    Medium:   $MEDIUM"
    [[ $LOW -gt 0 ]]      && echo "    Low:      $LOW"
    [[ $INFO -gt 0 ]]     && echo "    Info:     $INFO"

    echo ""
    echo "  Findings List:"
    for f in "$REPORTS_DIR"/HUNT-*.md; do
        [[ -f "$f" ]] || continue
        TITLE=$(sed -n '1s/^# //p' "$f")
        SEVERITY=$( { grep "^## Severity:" "$f" | head -1 | sed 's/## Severity: //'; } 2>/dev/null || true)
        [[ -z "$SEVERITY" ]] && SEVERITY="Unknown"
        echo "    [$SEVERITY] $TITLE"
    done
fi

# Performance map summary
if [[ -f "$REPORTS_DIR/TARGET_PERFORMANCE_PLAYBOOK.md" ]]; then
    echo ""
    echo "  Performance playbook: COMPLETE (see reports/TARGET_PERFORMANCE_PLAYBOOK.md)"
elif [[ -f "$REPORTS_DIR/codebase_map.txt" ]]; then
    echo ""
    echo "  Performance map: PARTIAL (see reports/codebase_map.txt)"
else
    echo ""
    echo "  Performance map: PENDING"
fi
echo ""

# Show hunt details
if [[ "$COMPLETED" -gt 0 ]]; then
    echo "-- Completed Hunts --"
    for f in "$HUNTS_DIR/completed/"*.md; do
        [[ -f "$f" ]] && echo "  [done] $(basename "$f" .md)"
    done
    echo ""
fi

if [[ "$IN_PROGRESS" -gt 0 ]]; then
    echo "-- In Progress --"
    for f in "$HUNTS_DIR/in_progress/"*.md; do
        [[ -f "$f" ]] || continue
        HUNT_NAME="$(basename "$f" .md)"
        OWNER=""
        if [[ -f "$HUNTS_DIR/.locks/$HUNT_NAME.lock/owner" ]]; then
            OWNER=" ($(cat "$HUNTS_DIR/.locks/$HUNT_NAME.lock/owner"))"
        fi
        echo "  [hunting] $HUNT_NAME$OWNER"
    done
    echo ""
fi

if [[ "$BACKLOG" -gt 0 ]]; then
    echo "-- Backlog --"
    for f in "$HUNTS_DIR/backlog/"*.md; do
        [[ -f "$f" ]] || continue
        HUNT_NAME="$(basename "$f" .md)"
        DEPS=$( { grep "^## Dependencies:" "$f" | sed 's/## Dependencies: //'; } 2>/dev/null || true)
        DEP_STATUS=""
        if [[ "$DEPS" != "None" ]] && [[ -n "$DEPS" ]]; then
            DEP_STATUS=" [waiting: $DEPS]"
        fi
        echo "  [queued] $HUNT_NAME$DEP_STATUS"
    done
    echo ""
fi

if [[ "$BLOCKED" -gt 0 ]]; then
    echo "-- Blocked --"
    for f in "$HUNTS_DIR/blocked/"*.md; do
        [[ -f "$f" ]] && echo "  [blocked] $(basename "$f" .md)"
    done
    echo ""
fi

# Show active hunter PIDs
if [[ -f "$HARNESS_DIR/.hunter-pids" ]]; then
    echo "-- Active Hunters --"
    PIDS=$(cat "$HARNESS_DIR/.hunter-pids")
    RUNNING=0
    STOPPED=0
    for pid in $PIDS; do
        if kill -0 "$pid" 2>/dev/null; then
            echo "  PID $pid -- running"
            RUNNING=$((RUNNING + 1))
        else
            echo "  PID $pid -- stopped"
            STOPPED=$((STOPPED + 1))
        fi
    done
    echo "  ($RUNNING running, $STOPPED stopped)"
fi

echo ""
echo "================================================================"

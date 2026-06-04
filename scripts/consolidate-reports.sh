#!/bin/bash
# consolidate-reports.sh -- Merge, deduplicate, and summarize all findings
#
# Produces a consolidated report at reports/FINAL-REPORT.md
# with performance findings sorted by impact severity and deduplicated.
#
# Usage:
#   ./consolidate-reports.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
HARNESS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
PROJECT_ROOT="$HARNESS_DIR"
REPORTS_DIR="$PROJECT_ROOT/reports"
FINAL_REPORT="$REPORTS_DIR/FINAL-REPORT.md"

if [[ ! -d "$REPORTS_DIR" ]] || [[ $(find "$REPORTS_DIR" -name "HUNT-*.md" 2>/dev/null | wc -l) -eq 0 ]]; then
    echo "No findings to consolidate."
    exit 0
fi

echo "Consolidating reports from $REPORTS_DIR..."
echo ""

# Count findings by performance impact severity
TOTAL=$(find "$REPORTS_DIR" -name "HUNT-*.md" 2>/dev/null | wc -l)
CRITICAL=$( (grep -rl "## Severity: Critical" "$REPORTS_DIR"/HUNT-*.md 2>/dev/null || true) | wc -l )
HIGH=$( (grep -rl "## Severity: High" "$REPORTS_DIR"/HUNT-*.md 2>/dev/null || true) | wc -l )
MEDIUM=$( (grep -rl "## Severity: Medium" "$REPORTS_DIR"/HUNT-*.md 2>/dev/null || true) | wc -l )
LOW=$( (grep -rl "## Severity: Low" "$REPORTS_DIR"/HUNT-*.md 2>/dev/null || true) | wc -l )
INFO=$( (grep -rl "## Severity: Info" "$REPORTS_DIR"/HUNT-*.md 2>/dev/null || true) | wc -l )

# Build the final report
cat > "$FINAL_REPORT" <<HEADER
# Performance Optimization Report -- Consolidated Findings

**Generated:** $(date '+%Y-%m-%d %H:%M:%S')
**Target:** $(basename "$(readlink -f "$PROJECT_ROOT/target" 2>/dev/null || echo "$PROJECT_ROOT/target")")

## Executive Summary

| Performance Impact | Count |
|--------------------|-------|
| Critical | $CRITICAL |
| High     | $HIGH |
| Medium   | $MEDIUM |
| Low      | $LOW |
| Info     | $INFO |
| **Total** | **$TOTAL** |

## Findings Index

HEADER

# Add findings sorted by performance impact severity
for severity in Critical High Medium Low Info; do
    files=$(grep -rl "## Severity: $severity" "$REPORTS_DIR"/HUNT-*.md 2>/dev/null || true)
    if [[ -n "$files" ]]; then
        echo "### $severity" >> "$FINAL_REPORT"
        echo "" >> "$FINAL_REPORT"
        for f in $files; do
            TITLE=$(head -1 "$f" | sed 's/^# //')
            OPT_CLASS=$(grep "^## Optimization Class:" "$f" | head -1 | sed 's/^## Optimization Class: //' | xargs)
            [[ -z "$OPT_CLASS" ]] && OPT_CLASS="Unclassified"
            LOCATION=$(grep "^\- \*\*Files:\*\*" "$f" | head -1 | sed 's/- \*\*Files:\*\* //' | xargs)
            [[ -z "$LOCATION" ]] && LOCATION=$(grep "^\- \*\*File:\*\*" "$f" | head -1 | sed 's/- \*\*File:\*\* //' | xargs)
            BASENAME=$(basename "$f")
            echo "- **$TITLE** ($OPT_CLASS) -- \`$LOCATION\` -- [$BASENAME]($BASENAME)" >> "$FINAL_REPORT"
        done
        echo "" >> "$FINAL_REPORT"
    fi
done

# Append full findings
echo "---" >> "$FINAL_REPORT"
echo "" >> "$FINAL_REPORT"
echo "## Detailed Findings" >> "$FINAL_REPORT"
echo "" >> "$FINAL_REPORT"

for severity in Critical High Medium Low Info; do
    files=$(grep -rl "## Severity: $severity" "$REPORTS_DIR"/HUNT-*.md 2>/dev/null || true)
    for f in $files; do
        echo "" >> "$FINAL_REPORT"
        echo "---" >> "$FINAL_REPORT"
        echo "" >> "$FINAL_REPORT"
        cat "$f" >> "$FINAL_REPORT"
        echo "" >> "$FINAL_REPORT"
    done
done

# Include performance playbook at the end when available
if [[ -f "$REPORTS_DIR/TARGET_PERFORMANCE_PLAYBOOK.md" ]]; then
    echo "" >> "$FINAL_REPORT"
    echo "---" >> "$FINAL_REPORT"
    echo "" >> "$FINAL_REPORT"
    echo "## Appendix: Target Performance Playbook" >> "$FINAL_REPORT"
    echo "" >> "$FINAL_REPORT"
    cat "$REPORTS_DIR/TARGET_PERFORMANCE_PLAYBOOK.md" >> "$FINAL_REPORT"
fi

echo "================================================================"
echo "  Consolidated Report"
echo "================================================================"
echo ""
echo "  Total performance findings: $TOTAL"
echo "    Critical: $CRITICAL"
echo "    High:     $HIGH"
echo "    Medium:   $MEDIUM"
echo "    Low:      $LOW"
echo "    Info:     $INFO"
echo ""
echo "  Report: $FINAL_REPORT"
echo "================================================================"

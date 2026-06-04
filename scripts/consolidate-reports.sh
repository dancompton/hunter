#!/bin/bash
# consolidate-reports.sh -- Merge, deduplicate, and summarize all findings
#
# Produces a consolidated report at reports/FINAL-REPORT.md
# with findings sorted by severity and deduplicated.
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

# Count findings by severity
TOTAL=$(find "$REPORTS_DIR" -name "HUNT-*.md" 2>/dev/null | wc -l)
CRITICAL=$( (grep -rl "## Severity: Critical" "$REPORTS_DIR"/HUNT-*.md 2>/dev/null || true) | wc -l )
HIGH=$( (grep -rl "## Severity: High" "$REPORTS_DIR"/HUNT-*.md 2>/dev/null || true) | wc -l )
MEDIUM=$( (grep -rl "## Severity: Medium" "$REPORTS_DIR"/HUNT-*.md 2>/dev/null || true) | wc -l )
LOW=$( (grep -rl "## Severity: Low" "$REPORTS_DIR"/HUNT-*.md 2>/dev/null || true) | wc -l )
INFO=$( (grep -rl "## Severity: Info" "$REPORTS_DIR"/HUNT-*.md 2>/dev/null || true) | wc -l )

# Build the final report
cat > "$FINAL_REPORT" <<HEADER
# Bug Bounty Report -- Consolidated Findings

**Generated:** $(date '+%Y-%m-%d %H:%M:%S')
**Target:** $(basename "$(readlink -f "$PROJECT_ROOT/target" 2>/dev/null || echo "$PROJECT_ROOT/target")")

## Executive Summary

| Severity | Count |
|----------|-------|
| Critical | $CRITICAL |
| High     | $HIGH |
| Medium   | $MEDIUM |
| Low      | $LOW |
| Info     | $INFO |
| **Total** | **$TOTAL** |

## Findings Index

HEADER

# Add findings sorted by severity
for severity in Critical High Medium Low Info; do
    files=$(grep -rl "## Severity: $severity" "$REPORTS_DIR"/HUNT-*.md 2>/dev/null || true)
    if [[ -n "$files" ]]; then
        echo "### $severity" >> "$FINAL_REPORT"
        echo "" >> "$FINAL_REPORT"
        for f in $files; do
            TITLE=$(head -1 "$f" | sed 's/^# //')
            VULN_CLASS=$(grep "^## Vulnerability Class" "$f" -A 1 | tail -1 | xargs)
            LOCATION=$(grep "^\- \*\*File:\*\*" "$f" | head -1 | sed 's/- \*\*File:\*\* //' | xargs)
            BASENAME=$(basename "$f")
            echo "- **$TITLE** ($VULN_CLASS) -- \`$LOCATION\` -- [$BASENAME]($BASENAME)" >> "$FINAL_REPORT"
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

# Include recon summary at the end
if [[ -f "$REPORTS_DIR/RECON-summary.md" ]]; then
    echo "" >> "$FINAL_REPORT"
    echo "---" >> "$FINAL_REPORT"
    echo "" >> "$FINAL_REPORT"
    echo "## Appendix: Reconnaissance Summary" >> "$FINAL_REPORT"
    echo "" >> "$FINAL_REPORT"
    cat "$REPORTS_DIR/RECON-summary.md" >> "$FINAL_REPORT"
fi

echo "================================================================"
echo "  Consolidated Report"
echo "================================================================"
echo ""
echo "  Total findings: $TOTAL"
echo "    Critical: $CRITICAL"
echo "    High:     $HIGH"
echo "    Medium:   $MEDIUM"
echo "    Low:      $LOW"
echo "    Info:     $INFO"
echo ""
echo "  Report: $FINAL_REPORT"
echo "================================================================"

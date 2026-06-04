#!/bin/bash
# reset.sh -- Normalize hunt state and reseed the adaptive bootstrap backlog
set -euo pipefail

HARNESS_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT_ROOT="$HARNESS_DIR"
HUNTS_DIR="$HARNESS_DIR/hunts"
BOOTSTRAP_SOURCE_DIR="$HUNTS_DIR/bootstrap"
BOOTSTRAP_HUNTS=(
    "00-codebase-and-schema.md"
    "01-go-postgres-static-analysis.md"
    "02-performance-archaeology.md"
    "03-performance-playbook-and-hunt-generation.md"
    "04-performance-patch-archaeology.md"
    "05-optimization-hunt-generation.md"
    "50-mid-pipeline-feedback.md"
    "99-final-report.md"
)

echo "Resetting harness state and reseeding bootstrap hunts..."

mkdir -p "$HUNTS_DIR/backlog" "$HUNTS_DIR/completed" "$HUNTS_DIR/in_progress" "$HUNTS_DIR/blocked" "$BOOTSTRAP_SOURCE_DIR"

# First normalize any queued or in-flight hunts into completed so the backlog can be
# rebuilt deterministically from the bootstrap seed set.
for dir in backlog in_progress blocked; do
    for f in "$HUNTS_DIR/$dir/"*.md; do
        [[ -f "$f" ]] || continue
        mv -n "$f" "$HUNTS_DIR/completed/"
        echo "  Moved $(basename "$f") -> completed"
    done
done

# Seed the adaptive bootstrap queue from the normalized completed state.
for hunt in "${BOOTSTRAP_HUNTS[@]}"; do
    if [[ -f "$HUNTS_DIR/completed/$hunt" ]]; then
        mv "$HUNTS_DIR/completed/$hunt" "$HUNTS_DIR/backlog/"
        echo "  Seeded $hunt -> backlog"
    elif [[ -f "$BOOTSTRAP_SOURCE_DIR/$hunt" ]]; then
        cp "$BOOTSTRAP_SOURCE_DIR/$hunt" "$HUNTS_DIR/backlog/"
        echo "  Restored $hunt from bootstrap backup"
    else
        echo "  Warning: missing bootstrap hunt $hunt"
    fi
done

# Clean locks
rm -rf "$HUNTS_DIR/.locks"
mkdir -p "$HUNTS_DIR/.locks"

# Clear progress log
> "$HARNESS_DIR/progress.txt"
[[ -f "$HARNESS_DIR/.hunter-pids" ]] && : > "$HARNESS_DIR/.hunter-pids"

# Reset shared notes.
NOTES_FILE="$PROJECT_ROOT/reports/context/notes.md"
if [[ -f "$NOTES_FILE" ]]; then
    cat > "$NOTES_FILE" <<'HEADER'
# Review Notes

Agents may append concise, source-backed performance observations that help
later hunts avoid duplicate work.

HEADER
    echo "  Reset shared notes"
fi

# Reset other context files (keep dirs, clear content)
for ctx_file in "$PROJECT_ROOT/reports/context/hypotheses.md" \
                "$PROJECT_ROOT/reports/context/repo-attention.md" \
                "$PROJECT_ROOT/reports/context/recent-changes.md"; do
    [[ -f "$ctx_file" ]] && rm "$ctx_file" && echo "  Cleared $(basename "$ctx_file")"
done

echo "Done. Hunt state reset and bootstrap backlog reseeded."
echo ""
echo "Bootstrap backlog:"
for hunt in "${BOOTSTRAP_HUNTS[@]}"; do
    [[ -f "$HUNTS_DIR/backlog/$hunt" ]] && echo "  - ${hunt%.md}"
done
echo ""
echo "Note: Reports in reports/ are NOT deleted."
echo "To clear reports too: rm -rf $PROJECT_ROOT/reports/*"

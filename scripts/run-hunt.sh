#!/bin/bash
# run-hunt.sh -- Main entry point for performance review
#
# Clones a target repo and launches parallel performance reviewer agents against it.
#
# Usage:
#   ./run-hunt.sh <repo-url> [num_hunters]
#   ./run-hunt.sh https://github.com/org/repo 5
#   ./run-hunt.sh /path/to/local/repo 3
#
# The target is cloned (or symlinked) into project-root/target/

set -euo pipefail

if [[ $# -lt 1 ]]; then
    echo "Usage: $0 <repo-url-or-path> [num_hunters]"
    echo ""
    echo "Examples:"
    echo "  $0 https://github.com/org/vulnerable-app 5"
    echo "  $0 /path/to/local/checkout 3"
    echo "  $0 git@github.com:org/repo.git"
    exit 1
fi

REPO_SOURCE="$1"
NUM_HUNTERS="${2:-5}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
HARNESS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
PROJECT_ROOT="$HARNESS_DIR"
TARGET_DIR="$PROJECT_ROOT/target"
REPORTS_DIR="$PROJECT_ROOT/reports"

echo "================================================================"
echo "  Performance Hunter -- Setup & Launch"
echo "================================================================"
echo "  Source:   $REPO_SOURCE"
echo "  Target:   $TARGET_DIR"
echo "  Reports:  $REPORTS_DIR"
echo "  Hunters:  $NUM_HUNTERS"
echo "================================================================"
echo ""

# Step 1: Prepare target repository
if [[ -d "$TARGET_DIR" ]]; then
    echo "Target directory already exists at $TARGET_DIR"
    echo "Remove it first if you want to re-clone: rm -rf $TARGET_DIR"
    echo "Proceeding with existing target..."
elif [[ -d "$REPO_SOURCE" ]]; then
    # Local path - create symlink
    echo "Linking local repository..."
    ln -s "$(cd "$REPO_SOURCE" && pwd)" "$TARGET_DIR"
    echo "Linked: $TARGET_DIR -> $REPO_SOURCE"
elif [[ "$REPO_SOURCE" == http* ]] || [[ "$REPO_SOURCE" == git@* ]]; then
    # Remote URL - clone
    echo "Cloning repository..."
    git clone --depth 1 "$REPO_SOURCE" "$TARGET_DIR"
    echo "Cloned to: $TARGET_DIR"
else
    echo "ERROR: Cannot determine source type: $REPO_SOURCE"
    echo "Provide a git URL or local directory path."
    exit 1
fi

echo ""

# Step 2: Create reports directory
mkdir -p "$REPORTS_DIR"

# Step 3: Reset hunt state and reseed the adaptive bootstrap queue
echo "Resetting hunt queue..."
bash "$SCRIPT_DIR/reset.sh"
echo ""

# Step 4: Show target info
echo "Target repository info:"
echo "  Path: $TARGET_DIR"
if [[ -d "$TARGET_DIR/.git" ]]; then
    cd "$TARGET_DIR"
    echo "  Branch: $(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo 'N/A')"
    echo "  Commit: $(git rev-parse --short HEAD 2>/dev/null || echo 'N/A')"
    echo "  Files:  $(find . -type f -not -path './.git/*' | wc -l)"
    cd "$PROJECT_ROOT"
fi
echo ""

# Step 5: Launch parallel hunters
echo "Launching $NUM_HUNTERS performance reviewer agents..."
echo ""
exec bash "$SCRIPT_DIR/run-parallel-hunt.sh" "$NUM_HUNTERS"

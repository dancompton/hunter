# Hunt 04: Performance Patch Archaeology

## Priority: P1
## Dependencies: 02-performance-archaeology
## Estimated Turns: 20

## Objective
Review prior performance-related patches for incomplete fixes, adjacent unfixed patterns, or regressions.

## Approach

1. Read `reports/performance_patch_candidates.txt` and recent-change outputs.
2. Inspect the most relevant local patch diffs with `git show`.
3. Check whether optimizations cover equivalent code paths, query variants, batch sizes, cache miss paths, and fallback behavior.
4. Generate up to 5 targeted optimization hunts in `hunts/backlog/` when a source-backed gap is plausible.

## Output

- `reports/performance_patch_analysis.md`
- Optional generated hunts in `hunts/backlog/`

## Completion Protocol
Output `HUNT_COMPLETE` with patches reviewed, gaps or regressions found, and hunts generated.

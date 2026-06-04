# Hunt 04: Security Patch Archaeology

## Priority: P1
## Dependencies: 02-git-archaeology
## Estimated Turns: 20

## Objective
Review prior security-relevant patches for incomplete fixes, adjacent unfixed patterns, or regressions.

## Approach

1. Read `reports/security_patch_candidates.txt` and recent-change outputs.
2. Inspect the most relevant local patch diffs with `git show`.
3. Check whether fixes cover all equivalent code paths and encodings.
4. Generate up to 5 targeted hunts in `hunts/backlog/` when a source-backed gap is plausible.

## Output

- `reports/security_patch_analysis.md`
- Optional generated hunts in `hunts/backlog/`

## Completion Protocol
Output `HUNT_COMPLETE` with patches reviewed, gaps found, and hunts generated.


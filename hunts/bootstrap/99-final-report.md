# Hunt 99: Final Report

## Priority: P3
## Dependencies: ALL
## Estimated Turns: 15

## Objective
Consolidate source-backed performance findings into a clean final report.

## Approach

1. Read `reports/HUNT-*.md`.
2. Deduplicate reports with the same root cause or file scope.
3. Rank by realistic performance impact, confidence, proof quality, and implementation risk.
4. Write `reports/FINAL-REPORT.md` with an executive summary and finding index.
5. Do not add remote-load instructions, containerized toy proofs, large logs, or generated transcripts.

## Output

- `reports/FINAL-REPORT.md`

## Completion Protocol
Output `HUNT_COMPLETE` with findings included, duplicates removed, and residual performance review risk.

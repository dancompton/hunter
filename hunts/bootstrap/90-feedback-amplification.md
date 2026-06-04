# Hunt 90: Feedback Amplification

## Priority: P2
## Dependencies: AT_LEAST_6_ADAPTIVE
## Estimated Turns: 15

## Objective
Use completed findings and negatives to identify missed adjacent source-review questions.

## Approach

1. Read all reports, negatives, `reports/PRIOR_COVERAGE.md`, and `progress.txt`.
2. Find adjacent modules, repeated patterns, or source invariants that remain untested.
3. Generate up to 3 last-mile hunts in `hunts/backlog/` only if they are clearly non-duplicate.
4. Record discarded ideas and why they were not worth pursuing.

## Output

- `reports/feedback_amplification.md`
- Optional generated hunts in `hunts/backlog/`

## Completion Protocol
Output `HUNT_COMPLETE` with near-misses and follow-up hunts.


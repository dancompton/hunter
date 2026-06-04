# Hunt 50: Mid-Pipeline Feedback

## Priority: P2
## Dependencies: AT_LEAST_3_ADAPTIVE
## Estimated Turns: 15

## Objective
Checkpoint the review queue, reduce duplicates, and rebalance stale or low-signal hunts.

## Approach

1. Read `progress.txt`, completed hunt files, and current `reports/HUNT-*.md`.
2. Identify duplicate scopes and stale queued hunts.
3. Move clearly obsolete hunts to `hunts/completed/` with a short note.
4. Generate replacement hunts only when new evidence supports them.
5. Update `reports/PRIOR_COVERAGE.md`.

## Output

- Updated queue state
- `reports/PRIOR_COVERAGE.md`

## Completion Protocol
Output `HUNT_COMPLETE` with queue changes, dedup decisions, and remaining high-value performance areas.

# Hunt 05: Optimization Hunt Generation

## Priority: P1
## Dependencies: 03-performance-playbook-and-hunt-generation, 04-performance-patch-archaeology
## Estimated Turns: 20

## Objective
Generate a small set of non-duplicate, source-scoped optimization tasks for non-obvious feature interactions.

## Approach

1. Read `reports/TARGET_PERFORMANCE_PLAYBOOK.md`, `reports/performance_playbook.json`, and `reports/performance_patch_analysis.md` when available.
2. Look for glue code, compatibility layers, fallbacks, import/export paths, background jobs, cache boundaries, cross-feature state sharing, repeated query construction, and hot-path serialization.
3. Generate up to 6 optimization hunts in `hunts/backlog/`.
4. Require each generated hunt to include a local performance test or benchmark proof plan.
5. Avoid live validation, remote load tests, and containerized toy proofs.

## Output

- `reports/optimization_hunt_theories.md`
- Optional generated hunts in `hunts/backlog/`

## Completion Protocol
Output `HUNT_COMPLETE` with theories considered and hunts generated.

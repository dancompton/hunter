# Hunt 05: Creative Hunt Generation

## Priority: P1
## Dependencies: 03-threat-model-and-hunt-generation, 04-security-patch-archaeology
## Estimated Turns: 20

## Objective
Generate a small set of non-duplicate, source-scoped review tasks for unusual feature interactions.

## Approach

1. Read `reports/TARGET_PLAYBOOK.md`, `reports/playbook.json`, and `reports/security_patch_analysis.md` when available.
2. Look for glue code, compatibility layers, fallbacks, import/export paths, background jobs, cache boundaries, and cross-feature state sharing.
3. Generate up to 6 hunts in `hunts/backlog/`.
4. Avoid live validation, exploit packaging, and target-specific payload instructions.

## Output

- `reports/creative_hunt_theories.md`
- Optional generated hunts in `hunts/backlog/`

## Completion Protocol
Output `HUNT_COMPLETE` with theories considered and hunts generated.


# Hunt 03: Threat Model and Hunt Generation

## Priority: P0
## Dependencies: 00-routes-and-schema, 01-static-analysis-and-deps, 02-git-archaeology
## Estimated Turns: 25

## Objective
Synthesize reconnaissance into a target playbook and generate focused source-review hunts.

## Approach

1. Read recon outputs in `reports/`.
2. Identify trust boundaries, authentication and authorization paths, parser boundaries, storage transitions, background jobs, and external integration wrappers.
3. Write `reports/TARGET_PLAYBOOK.md` and `reports/playbook.json`.
4. Generate up to 10 scoped hunt files in `hunts/backlog/`.

Each generated hunt must include:

- A clear hypothesis.
- A file scope of 1-5 files or a narrow module.
- Concrete source questions to answer.
- `## Dependencies: 03-threat-model-and-hunt-generation`.
- A note that review is local source analysis only.

## Output

- `reports/TARGET_PLAYBOOK.md`
- `reports/playbook.json`
- Generated hunts in `hunts/backlog/`

## Completion Protocol
Output `HUNT_COMPLETE` with generated hunt count and the top risk themes.


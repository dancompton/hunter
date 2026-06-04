# Hunt 03: Performance Playbook and Hunt Generation

## Priority: P0
## Dependencies: 00-codebase-and-schema, 01-go-postgres-static-analysis, 02-performance-archaeology
## Estimated Turns: 25

## Objective
Synthesize reconnaissance into a target performance playbook and generate focused optimization hunts.

## Approach

1. Read recon outputs in `reports/`.
2. Identify likely hot paths, Postgres query paths, high-volume background jobs, cache boundaries, batching opportunities, concurrency chokepoints, serialization-heavy paths, and code that scales with tenant/user/data volume.
3. Write `reports/TARGET_PERFORMANCE_PLAYBOOK.md` and `reports/performance_playbook.json`.
4. Generate up to 10 scoped optimization hunt files in `hunts/backlog/`.

Each generated hunt must include:

- A clear hypothesis.
- A file scope of 1-5 files or a narrow module.
- Concrete source questions to answer about cost, scaling behavior, and correctness constraints.
- A performance proof plan using local benchmarks, `go test -bench`, pprof, query-plan evidence, or a benchmark patch.
- `## Dependencies: 03-performance-playbook-and-hunt-generation`.
- A note that review is local source analysis and local performance testing only.

## Output

- `reports/TARGET_PERFORMANCE_PLAYBOOK.md`
- `reports/performance_playbook.json`
- Generated hunts in `hunts/backlog/`

## Completion Protocol
Output `HUNT_COMPLETE` with generated hunt count and the top optimization themes.

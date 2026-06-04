# Hunt 02: Performance Archaeology

## Priority: P0
## Dependencies: None
## Estimated Turns: 15

## Objective
Use local git history to identify recently changed performance-sensitive code, prior optimization patches, and likely regressions.

## Approach

1. List recent changes under API handlers, database access, storage, caching, queue workers, import/export, reporting, serialization, concurrency, and job-processing paths.
2. Search commit messages for performance, perf, optimize, latency, slow, benchmark, allocation, pprof, index, query, N+1, batch, cache, regression, timeout, memory, goroutine, lock, and deadlock terms.
3. If static-analysis output exists, classify the top hits as recent or old with `git blame`.
4. Note large refactors touching hot paths, data access layers, background jobs, or schema/index changes.

## Output

- `reports/recent_performance_changes.txt`
- `reports/performance_patch_candidates.txt`
- `reports/perf_pattern_blame_age.txt` when applicable
- `reports/refactor_candidates.txt`

## Completion Protocol
Output `HUNT_COMPLETE` with optimization patch candidates, recent hotspots, and regression risks.

# Hunt 01: Go/Postgres Static Analysis

## Priority: P0
## Dependencies: None
## Estimated Turns: 20

## Objective
Map dependency, tooling, and performance-sensitive source patterns without making target-specific optimization claims.

## Approach

1. Summarize Go modules, database libraries, ORM/query builders, caching libraries, queue clients, and serialization packages from lockfiles and manifests.
2. Run local static tooling when available, such as `go test` package discovery, `go vet`, `staticcheck`, Semgrep, or project-provided linters.
3. Grep for high-signal performance patterns: N+1 query loops, `SELECT *`, missing `LIMIT`, unbounded preloads, repeated JSON marshal/unmarshal, regexp compilation in loops, `fmt.Sprintf` SQL construction, `time.After` in loops, goroutine fanout, channel/mutex contention points, reflection-heavy paths, `string`/`[]byte` conversion churn, and large slice/map growth without capacity hints.
4. Identify local benchmark/profiling hooks: existing `Benchmark*` tests, pprof endpoints, query explain helpers, fixtures, and integration-test database setup.
4. Keep output concise and source-linked.

## Output

- `reports/dependencies.txt`
- `reports/perf_static_baseline.txt`
- `reports/performance_patterns.txt`
- `reports/benchmark_inventory.txt`

## Completion Protocol
Output `HUNT_COMPLETE` with dependency count, tooling status, top performance pattern clusters, and benchmark/profiling hooks.

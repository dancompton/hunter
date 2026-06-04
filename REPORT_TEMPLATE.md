# HUNT-<NNN>: <Title>

## Severity: <Critical|High|Medium|Low|Info>

## Optimization Class: <N+1 Query, Missing Index, Allocation Pressure, Lock Contention, Goroutine Leak, I/O Chattiness, Inefficient SQL, Serialization Overhead, Algorithmic Complexity, Cache Inefficiency, etc.>

## Affected Project
- **Repo:** `<org>/<repo or local name>`
- **Version:** `<tag or commit>`
- **Files:** `<path/to/file:line>`

## Summary
<Short description of the issue and root cause.>

## Why This Is Actionable
<Explain why this is expected to affect realistic workloads and why the proposed optimization is safe enough to consider.>

## Source Trace
```text
Hot path/workload:
  -> caller or loop
  -> expensive query/allocation/lock/serialization/algorithm
  -> repeated or amplified cost
```

## Performance Test / Proof
<Targeted local benchmark, `go test -bench` command, `benchstat` summary, pprof observation, or Postgres `EXPLAIN`/query-plan evidence. Prefer target-code performance tests over containerized examples.>

## Expected Improvement
<Expected reduction in latency, allocations, query count, CPU, memory, lock wait, I/O, or database load. Include confidence and measurement caveats.>

## Assumptions
<Required workload shape, data volume, schema/index state, feature flags, or deployment constraints.>

## Recommended Fix
<Concrete remediation guidance and any compatibility, correctness, or migration risks.>

## References
- <Go benchmark, pprof, Postgres, or project documentation reference when useful>

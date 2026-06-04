# Agent Guide

## Mission

Review authorized source code for Go and Postgres performance bugs and optimization opportunities. Prefer precise, source-backed reasoning and measurable evidence over broad checklist sweeps.

## Rules

- Analyze only the repository under `target/`.
- Do not contact production systems, live third-party services, shared databases, or real users.
- Do not run uncontrolled load tests or benchmarks against remote services.
- Use local build, test, benchmark, profiling, and static-analysis commands only when they are safe for the local checkout.
- Do not leave modifications inside `target/`. If an in-package Go benchmark is necessary, create the smallest temporary `_test.go`, run the targeted benchmark, remove the file, and include the benchmark source or patch in the report.
- Keep reports in `reports/`.

## Finding Standard

A finding should include:

- Affected file paths and line references.
- The hot path, query path, or workload where the cost appears.
- The source-level trace from caller or loop to the expensive allocation, query, lock, serialization, or algorithmic behavior.
- A local performance test, benchmark, profile, query-plan check, or focused benchmark idea.
- Expected impact in realistic default or common deployments.
- A concrete remediation recommendation, including likely tradeoffs.

Proofs should be performance tests, local benchmark commands, profiles, or query-plan evidence. Do not use containerized toy examples as the primary proof when the target code can be measured or benchmarked locally.

Do not include private target details, secrets, tokens, large logs, generated run transcripts, or data from non-local systems.

## Negative Results

Use `-negative` reports sparingly when they prevent repeated work. A negative report should state the hypothesis, the files checked, and the source or benchmark evidence that disproves it.

## Deduplication

Before writing a report, check existing `reports/HUNT-*.md` files and `reports/PRIOR_COVERAGE.md` if present. If the same optimization hypothesis and file scope were already covered, block the hunt as a duplicate.

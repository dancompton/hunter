# Agent Guide

## Mission

Review authorized source code for security-relevant implementation flaws. Prefer precise, source-backed reasoning over broad vulnerability-class sweeps.

## Rules

- Analyze only the repository under `target/`.
- Do not modify files inside `target/`.
- Do not contact production systems, live third-party services, or real users.
- Do not run load tests, fuzzers, exploit traffic, or denial-of-service checks.
- Use local build and test commands only when they are safe for the local checkout.
- Keep reports in `reports/`.

## Finding Standard

A finding should include:

- Affected file paths and line references.
- The trust boundary or invariant that fails.
- The source-level data flow from input or state transition to the risky sink.
- Minimal local reproduction notes or a focused unit-test idea.
- Realistic impact and assumptions.
- A remediation recommendation.

Do not include weaponized payloads, live-service instructions, private target details, secrets, tokens, logs, or generated run transcripts.

## Negative Results

Use `-negative` reports sparingly when they prevent repeated work. A negative report should state the hypothesis, the files checked, and the source evidence that disproves it.

## Deduplication

Before writing a report, check existing `reports/HUNT-*.md` files and `reports/PRIOR_COVERAGE.md` if present. If the same hypothesis and file scope were already covered, block the hunt as a duplicate.


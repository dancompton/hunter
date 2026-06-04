# Hunt 01: Static Analysis and Dependencies

## Priority: P0
## Dependencies: None
## Estimated Turns: 20

## Objective
Map dependency and dangerous-sink surface without making target-specific claims.

## Approach

1. Summarize dependencies from lockfiles and manifests.
2. Run Semgrep or equivalent local static tooling when available.
3. Grep for high-signal sinks such as dynamic execution, subprocesses, template bypasses, deserialization, unsafe redirects, raw SQL, filesystem writes, and crypto/signature verification.
4. Keep output concise and source-linked.

## Output

- `reports/dependencies.txt`
- `reports/sast_baseline.json` when tooling is available
- `reports/dangerous_functions.txt`

## Completion Protocol
Output `HUNT_COMPLETE` with dependency count, SAST status, and top sink clusters.


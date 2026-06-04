# Hunt 00: Routes and Structure

## Priority: P0
## Dependencies: None
## Estimated Turns: 10

## Objective
Map externally reachable routes, service entrypoints, schemas, and high-level file layout using tools before manual reading.

## Approach

1. Identify web, RPC, CLI, queue, webhook, import/export, and background-job entrypoints.
2. Record framework route output, OpenAPI/GraphQL schemas, protobuf services, or equivalent declarations.
3. Build a compact file tree that skips vendored dependencies, generated code, caches, and fixtures.
4. Extract database schema or migration summaries when present.

## Output

- `reports/routes.txt`
- `reports/file_tree.txt`
- `reports/db_schema.txt` when available

## Completion Protocol
Output `HUNT_COMPLETE` with endpoint count, schema status, and the highest-risk areas to review next.


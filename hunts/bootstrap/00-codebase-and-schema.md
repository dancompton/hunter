# Hunt 00: Codebase and Schema Map

## Priority: P0
## Dependencies: None
## Estimated Turns: 10

## Objective
Map Go packages, service entrypoints, Postgres schemas, and likely hot paths using tools before manual reading.

## Approach

1. Identify HTTP/RPC/CLI/queue/background-job entrypoints and the packages that own them.
2. Record OpenAPI/GraphQL/protobuf declarations, route registration, worker registration, cron jobs, or equivalent declarations.
3. Build a compact file tree that skips vendored dependencies, generated code, caches, fixtures, and build artifacts.
4. Extract Postgres schema, migrations, query files, ORM models, indexes, and database access layers when present.
5. List likely performance-critical paths: request fanout, batch jobs, imports/exports, reporting queries, high-cardinality loops, cache layers, and serialization-heavy code.

## Output

- `reports/codebase_map.txt`
- `reports/file_tree.txt`
- `reports/db_schema.txt` when available
- `reports/hot_path_candidates.txt`

## Completion Protocol
Output `HUNT_COMPLETE` with package/entrypoint count, schema status, and the highest-value performance areas to review next.

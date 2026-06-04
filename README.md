# Performance Hunter

Performance Hunter is a source-review harness for running multiple autonomous agents against an authorized local or open-source target repository. It is tuned for Go services backed by Postgres, with agents looking for source-backed performance bugs, inefficient queries, excessive allocations, concurrency bottlenecks, and practical optimizations.

It intentionally does not include prior findings, target checkouts, logs, caches, generated run state, or target-specific benchmark output.

## Requirements

- Bash
- Git
- Go toolchain for Go targets
- One supported agent CLI:
  - `claude`
  - `codex`
  - `copilot`
- Optional: Postgres client tooling, `benchstat`, `pprof`, Semgrep, `staticcheck`, and target-specific build tools

## Quick Start

```bash
# Clone or link a target into ./target and launch 3 performance reviewers.
bash scripts/run-hunt.sh https://github.com/org/repo 3

# Check status.
bash scripts/status.sh

# Consolidate reports.
bash scripts/consolidate-reports.sh
```

By default, the scripts do not pass unsandboxed permission-bypass flags to agent CLIs. If you understand the implications and need fully non-interactive operation, set:

```bash
export AGENT_UNSANDBOXED=1
```

Choose the engine and model with environment variables:

```bash
export ENGINE=codex
export CODEX_MODEL=gpt-5

# or
export ENGINE=claude
export CLAUDE_MODEL=sonnet

# or
export ENGINE=copilot
export COPILOT_MODEL=auto
```

Copilot CLI runs in scripted mode with `--no-ask-user` and default tool
permissions of `read,shell,write`. To customize those permissions, set
`COPILOT_ALLOW_TOOLS`. For fully autonomous Copilot autopilot mode with all
permissions, set `AGENT_UNSANDBOXED=1`; you can also set
`COPILOT_AUTOPILOT=1` and `COPILOT_MAX_AUTOPILOT_CONTINUES=<n>` explicitly.

## Layout

```text
scripts/           runner and utility scripts
hunts/bootstrap/   clean seed hunts copied into backlog by reset.sh
hunts/backlog/     generated queue items, ignored by Git
reports/           generated findings and context, ignored by Git
target/            cloned or linked target repository, ignored by Git
```

## Public-Safe Scope

This repository is source-only. It does not contain target-specific reports, old run artifacts, live service validators, benchmark results, or proof packages. Generated artifacts stay ignored so a public publish starts clean.

# HUNT-<NNN>: <Title>

## Severity
<Critical|High|Medium|Low|Info>

## Vulnerability Class
<Trust Boundary Violation, State Machine Bug, Authorization Bug, Parser Confusion, etc.>

## Affected Project
- **Repo:** `<org>/<repo or local name>`
- **Version:** `<tag or commit>`
- **Files:** `<path/to/file:line>`

## Summary
<Short description of the issue and root cause.>

## Why This Is Unique
<Explain why this requires source-level reasoning or target-specific context.>

## Source Trace
```text
Input/state:
  -> function or transition
  -> validation or missing check
  -> sink/invariant violation
```

## Local Reproduction Notes
<Minimal local-only steps, test idea, or pseudocode. Do not include live-service instructions or weaponized payloads.>

## Impact
<What an attacker could gain in realistic default or common deployments.>

## Assumptions
<Required configuration, privilege level, feature flags, or environmental constraints.>

## Recommended Fix
<Concrete remediation guidance.>

## References
- CWE-XXX: <description>


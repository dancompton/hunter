# Hunt 02: Git Archaeology

## Priority: P0
## Dependencies: None
## Estimated Turns: 15

## Objective
Use local git history to identify recently changed security-sensitive code and prior patch areas that deserve review.

## Approach

1. List recent changes under auth, permission, parser, crypto, network, storage, session, import/export, and job-processing paths.
2. Search commit messages for security, validation, bypass, injection, authorization, token, secret, and regression terms.
3. If static-analysis output exists, classify the top hits as recent or old with `git blame`.
4. Note large refactors touching security boundaries.

## Output

- `reports/recent_security_changes.txt`
- `reports/security_patch_candidates.txt`
- `reports/sast_blame_age.txt` when applicable
- `reports/refactor_candidates.txt`

## Completion Protocol
Output `HUNT_COMPLETE` with patch candidates, recent hotspots, and refactor risks.


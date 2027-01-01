# Security policy

Security fixes target the main branch during alpha. There is no supported production release. The development checker launches a local program only when explicitly supplied with `--bin`. Use that option only with a binary you trust.

## Reporting

Use **Security → Report a vulnerability** on the GitHub repository when enabled. If private reporting is unavailable, ask the maintainer for a private contact without including sensitive details. Do not disclose vulnerabilities, private logs, identifiers or tokens in public issues.

Include the affected version or revision, operating system, impact and a minimal synthetic reproducer. Maintainers should confirm receipt privately, reproduce, agree on disclosure timing, ship a fix with a regression test and publish affected versions. Remove or rotate exposed credentials immediately.

## Handling logs

Keep captures outside the repository. The gitignore file cannot guarantee privacy. Inspect every proposed example and build artifact. Never attach hardware recordings to public CI jobs or issue reports.

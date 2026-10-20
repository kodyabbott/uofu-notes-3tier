# Shared agent guidance

This repository implements the University of Utah three-tier Notes challenge.
The original specification is in README through "What to submit". The deadline
is October 29, 2026, 11:59 PM (treated as Mountain time); code is frozen afterward.

## Boundaries

- `NOTES.md` and the architecture diagram are the candidate's work without AI
  assistance under the assignment. This repository also reserves `evidence/` for
  Kody. Never create, draft, outline, edit, or polish those files or `diagram/`.
- `app/`, including its schema, is frozen. `runbook/` is inherited reference only.
  Preserve the original challenge text in README.
- Keep EC2 MariaDB and the required target architecture. Do not substitute services
  or change the assignment to suit an implementation.
- After the first apply, resource restructuring must preserve working resources.
  Use `moved` blocks where addresses change and inspect the resulting plan.
- One logical change per commit, with a reason; do not squash or rewrite history.
  When coordinating agents, establish one editor and record explicit agreement on
  each reviewed change. A queued message is not acknowledgment or approval.
- Never commit credentials, private keys, state, saved plans, local variable files,
  or raw session logs. Do not expose runtime database credentials in output.
- Deployment, replacement, load tests, secret rotation, and destruction require
  authorization for those operations; a docs or review request does not grant it.
  Honor existing instructions to leave a stack running for screenshots. Otherwise
  coordinate end-of-session cleanup with the owner; the running stack incurs costs.

## Working references

Read [CONTRIBUTING.md](CONTRIBUTING.md) for validation and commit/PR workflow,
[docs/architecture.md](docs/architecture.md) for implementation facts, and
[docs/operations.md](docs/operations.md) before operational work. Select your own
authorized profile and local key. Do not assume a personal machine path or account.

Run `terraform fmt -recursive -check`, initialize/validate both root and bootstrap
without the deployment backend as shown in CONTRIBUTING, and run
`tests/app-bootstrap-failure.sh` and `tests/db-datadir-volume.sh` for relevant
implementation changes. For docs,
check facts and links; for skills, check frontmatter and discovery. When user data
changes, render it and verify the launch-template payload stays under 16 KiB.
Report checks actually run and their limits, not inferred runtime success.

## Delivery and review

PRs get static checks only. The AWS job runs only on `main`; pushes plan, and
apply/destroy are manual. OIDC trust uses this repository's ID-qualified subject:
`repo:kodyabbott@646178/uofu-notes-3tier@1426283563:ref:refs/heads/main`.
Do not add `environment:` to the job without reviewing/updating the changed token
subject and trust together. The deploy role is powerful, not least privilege.

For material Terraform, state, IAM, or pipeline changes, use the repository's
`notes-adversarial-plan` and `notes-adversarial-review` workflows as appropriate.
Their canonical files are under `.claude/skills/`, with Codex discovery links in
`.agents/skills/`. Scope reviews to an explicit diff/plan and keep planning/review
read-only. Human review and operation authorization remain separate from agent
agreement. Do not require additional agents for routine documentation changes.

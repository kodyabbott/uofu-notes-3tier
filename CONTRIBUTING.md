# Contributing

Read the assignment in [README](README.md), the [implementation reference](docs/architecture.md),
and [operations](docs/operations.md). `runbook/` contains inherited reference material,
not the maintained deployment procedure. Use your own authorized AWS profile and
SSH key; never copy another contributor's credentials or local Terraform directory.

## Change workflow

- Keep one logical change per commit and explain why in its message. Do not squash
  the deliberately separated history. The root commit is the original candidate ZIP;
  later history was reconstructed into logical changes, not original chronology.
- Keep `app/` and the original assignment text unchanged. Agents must not create,
  draft, outline, edit, or polish `NOTES.md`, `diagram/`, or `evidence/`.
- For infrastructure, IAM, state, or delivery changes, agree on the scope and
  review the actual diff and plan. Resource moves need `moved` blocks and a plan
  proving working resources will not be destroyed/recreated by the restructuring.
- Explain behavior, verification, and remaining limitations in the PR. Seek human
  review before merging infrastructure changes. Agent review supplements that review;
  this document does not imply GitHub branch protection or required reviewers exist.
- Never commit state, saved plans, private keys, local variable files, credentials,
  or unredacted session logs. Review staged files explicitly before committing.

## Validation

Use Terraform compatible with `versions.tf`; CI currently pins 1.16.6. From the
repository root, the following checks need provider downloads but no AWS credentials.
Separate temporary data directories avoid using an initialized deployment backend.

```bash
terraform fmt -recursive -check
for module in . bootstrap; do
  (
    export TF_DATA_DIR="$(mktemp -d)"
    trap 'rm -rf "$TF_DATA_DIR"' EXIT
    terraform -chdir="$module" init -backend=false -lockfile=readonly
    terraform -chdir="$module" validate
  ) || exit 1
done
tests/app-bootstrap-failure.sh
tests/db-datadir-volume.sh
git diff --check
```

For a series changing Terraform or bootstrap behavior, validate each commit in a
detached worktree initialized with these commands; do not copy `.terraform/` or
state into it. Documentation-only changes need factual/link checks; skills also
need valid frontmatter and working discovery paths. Static validation does not
prove deployment, data preservation, or scaling. Live checks require coordination
with the environment owner. PR CI has no AWS credentials; pushes to `main` plan,
and apply/destroy require a manual dispatch as described in [operations](docs/operations.md).

## Agent workflows

[AGENTS.md](AGENTS.md) contains shared rules; Claude imports it through `CLAUDE.md`.
Keep personal Claude settings in ignored `CLAUDE.local.md`, without credentials.
The canonical skills live in `.claude/skills/`; `.agents/skills/` has relative
symlinks to the same directories for Codex. Windows checkouts with `core.symlinks=false`
materialize those links as text files; use a symlink-capable checkout or explicitly
read the canonical `SKILL.md` when discovery is unavailable.
Use `/notes-adversarial-plan` or `/notes-adversarial-review` in Claude, and
`$notes-adversarial-plan` or `$notes-adversarial-review` in Codex. Neither workflow
deploys, commits, or publishes. Use them for material changes or when requested;
routine wording fixes do not require a multi-agent review.

Discovery references: [Claude skills](https://code.claude.com/docs/en/skills),
[Codex skills](https://developers.openai.com/codex/skills), and
[shared instructions](https://code.claude.com/docs/en/memory#import-additional-files).

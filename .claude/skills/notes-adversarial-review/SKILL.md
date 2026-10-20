---
name: notes-adversarial-review
description: Review an explicit diff or Terraform plan in the Notes repository for correctness, security, data durability, and operational regressions, with evidence and rebuttal. Use for material infrastructure or delivery changes, or when an adversarial review is requested.
---

# Notes adversarial review

This workflow is read-only. Read `AGENTS.md` and the relevant source and tests.
Do not edit, commit, push, apply, destroy, or draft, outline, or modify
`NOTES.md`, `diagram/`, or `evidence/`.

## Fix the review scope

Record the exact base/head SHAs or the supplied patch identity and the relevant
working-tree state. Use the caller's requested range; do not assume `main...HEAD`
captures committed work when already on `main`. For a clean working tree, require
an explicit range or establish the intended recent commits from context. If the
scope is empty, say so rather than claiming the implementation passed review.
For mutable files, retain hashes or a patch snapshot and flag changes during review.

Inspect the complete diff and affected runtime paths. Read an available Terraform
plan with its commit/input provenance; do not request secret values or expose a
raw plan in public output. If no plan or live evidence is available, state the
coverage limit. Review each logical commit when the caller requests per-change
agreement, as well as the resulting combined behavior.

## Find and test objections

Investigate requirement mismatches, unintended replacements, EBS data loss,
bootstrap ordering/retries, health and scaling behavior, IAM/SSM scope, OIDC trust,
PR credential isolation, and pipeline failure propagation where affected.
Check both success and partial-failure paths. Differentiate an existing limitation
from a regression. Do not invent work to correct unrelated accepted constraints.

Use the reproducible checks in `CONTRIBUTING.md` when they address the change.
Never run load tests or mutate cloud resources to prove a finding without the
required authorization. A successful static check does not prove live recovery.

For each candidate finding, try to disprove it using source, tests, and applicable
primary documentation. If another reviewer/implementer is available and authorized,
request a concrete rebuttal and independently check it. Otherwise identify the
review as self-review. No particular tool, provider, or agent count is required.
Agreement is evidence of review, not evidence that runtime behavior succeeded.

## Report and stop

Report actionable findings with severity, file/line or resource, a realistic
trigger and impact, evidence, and suggested correction. Mark findings confirmed,
rejected with evidence, or unresolved. Avoid style-only objections unless they
violate a concrete project requirement.

Include the reviewed identity, checks and results, untested behavior, and an
overall verdict. For per-change reviews, return agree, conditional, or disagree
for every requested change, with reasons; unresolved material findings are not
approval. Re-review changed artifacts rather than carrying approval forward to a
different diff. Stop after adjudicating material findings; do not claim exhaustive
security assurance or authorize a merge/deployment through the review verdict.

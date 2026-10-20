---
name: notes-adversarial-plan
description: Plan and challenge material Terraform, state, IAM, networking, bootstrap, or deployment changes in the Notes repository before implementation. Use when a plan is requested or a change needs explicit migration, failure, or verification analysis.
---

# Notes adversarial planning

Produce a reviewable implementation plan, not code or deployment actions.
Read the repository's `AGENTS.md`, relevant assignment requirements, and the
affected source. Do not draft, outline, or modify `NOTES.md`, `diagram/`, or
`evidence/`.

## Establish the change

Record the requested outcome, current commit, relevant working-tree changes,
affected resources/files, and acceptance criteria. Distinguish the assignment's
requirements from optional improvements. Check uncertainty against source and
current primary documentation; cite material references. Ask only questions
that prevent a sound plan, and continue independent analysis where possible.

Map the proposal to actual resource addresses and current behavior. Identify
whether a live plan or inventory is needed; mark unavailable evidence explicitly.
Do not read secrets or run cloud operations merely because this skill was invoked.

## Challenge the plan

Make a deliberate counter-review of the proposed approach. Use a separate
reviewer when one is available and authorized; otherwise perform a clearly
labeled self-review. Do not claim independent agreement from a self-review.
No fixed agent count, model, or orchestration tool is required.

Focus on applicable failure modes:

- Does the proposal satisfy the original target architecture and SSH/replacement
  acceptance criteria, while preserving frozen application and human-only files?
- Could address, AMI, user-data, subnet, or attachment changes replace working
  resources? Which `moved` blocks or staged migrations are required?
- Could the database data volume be destroyed, reformatted, detached unsafely, or
  confused with the root disk? How is note persistence verified?
- Will new app instances bootstrap with available routes, egress, IAM, and SSM,
  and how do partial failures interact with health checks and instance refresh?
- Could PR credentials, OIDC subjects, IAM grants, secret handling, or pipeline
  error handling expand access or hide a failed operation?
- What outage, rollback, backup/restore, concurrency, or ongoing-cost effects
  follow? A Git revert is not a database restore.

Record each substantive challenge and its disposition: revise, reject with
evidence, or leave open with a decision needed. Stop when material objections
are resolved or the remaining blockers are clearly stated; do not iterate merely
to obtain unanimous approval.

## Deliver the plan

Return the proposed scope, a separate logical commit sequence, meaningful checks,
operational verification/recovery needs, and unresolved questions. Mark the
result ready for review or blocked on named evidence/decisions. Distinguish
planned checks from completed ones. The plan does not authorize edits, commits,
pushes, deployment, destructive operations, or writing the candidate's explanation.

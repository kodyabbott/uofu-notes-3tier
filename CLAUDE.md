# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Take-home for the University of Utah Health Cloud Platform Engineer III interview: a three-tier PHP "Notes" app on AWS, built in Terraform. The challenge spec is the top of `README.md` (sections Scenario through What to submit); everything below "Deploying" is ours. Deadline: October 29, 2026, 11:59 PM, treated as Mountain time. Code is frozen after that.

## Hard rules from the challenge

- `NOTES.md`, the architecture diagram (`diagram/`) and the screenshots in `evidence/` are Kody's own work with no AI assistance. Never create, draft, outline, edit or "polish" them. If asked, decline and point at README section "Write NOTES.md and the diagram yourself".
- `app/` is frozen. Do not change any file under it, including `app/db/schema.sql`. Runbook text in `runbook/` is reference only.
- After the first real `terraform apply`, do not rename or move resources without `moved` blocks; recreating working resources is penalised (README Part 4).
- Every logical change is its own commit with a message that says why. History was rebuilt that way deliberately (root commit is the untouched candidate pack); do not squash.
- `terraform.tfvars` is git-ignored and holds Kody's /32, key path and AMI pin. Never commit it or any state, plan file or private key.
- The environment costs about $3/day while up. Destroy at the end of a working session unless Kody says to leave it running for screenshots.

## Commands

AWS access is an SSO profile; export it before any Terraform or AWS CLI call:

```bash
export AWS_PROFILE=AWSAdministratorAccess-354458181052
```

```bash
terraform fmt -recursive -check          # formatting (CI will enforce)
terraform init -backend-config=backend.hcl   # S3 backend; bucket and OIDC deploy role come from bootstrap/ (already applied)
terraform validate
tests/app-bootstrap-failure.sh           # the only test: app bootstrap failure path with stubbed commands
terraform plan -input=false              # expect "62 to add" from a clean account
terraform apply
terraform apply -replace=aws_instance.db # the "replace the database without losing notes" demo
terraform destroy
trivy config --severity HIGH,CRITICAL,MEDIUM .   # known, accepted findings: internal ALB is HTTP, no VPC flow logs, 0.0.0.0/0 on web ingress and 80/443 egress
```

Validate every commit in a throwaway worktree (copy `.terraform/` in first so providers resolve):

```bash
W=$(mktemp -d); git worktree add -q "$W" <sha>; cp -R .terraform "$W"/; (cd "$W" && terraform validate); git worktree remove --force "$W"
```

To eyeball rendered user data, call `templatefile()` on the files in `templates/` from a scratch Terraform config and decode the base64 `write_files` entries; keep the rendered app cloud-config under 16 KB (currently about 10.6 KB).

## Architecture

Flat root module, one file per concern: `network.tf` (VPC, 4 subnets, IGW, NAT, routes), `security.tf` (one SG per tier, every rule a separate `aws_vpc_security_group_*_rule` with a description), `iam.tf`, `secrets.tf`, `keypair.tf`, `bastion.tf`, `web.tf`, `app.tf` (internal ALB + launch template + ASG + target tracking policy), `db.tf`, `data.tf` (AZ lookup, AMI lookup, shared locals), `locals.tf` (common tags), `outputs.tf`.

Traffic path: internet -> web EIP (Nginx, public subnet) -> internal ALB (app subnets, two AZs) -> Apache/PHP ASG (2 to 4, scales at 50% CPU) -> MariaDB at a fixed private IP in the data subnet. Bastion in the public subnet is the only SSH entry; SSH to other tiers is allowed only from the bastion SG.

Every server configures itself at first boot. `templates/*.yaml.tftpl` are cloud-config documents whose `write_files` carry base64 payloads (the unchanged `app/*.php`, `schema.sql`, the Nginx config and a bootstrap script); `runcmd` runs the script. The `*-bootstrap.sh.tftpl` scripts own all package installs, each behind a bounded `retry`, because cloud-init's own package stage runs before the NAT route or egress rules may exist and is not retried. Instances and the ASG carry explicit `depends_on` for the routes, route associations, egress rules and role policies for the same reason.

Non-obvious decisions, each already argued for in comments where it lives:

- Database password: `ephemeral "random_password"` written to an SSM SecureString through `value_wo`, so it is never in state or the repo. App and DB servers read it at boot via instance roles scoped to that one parameter. At runtime it exists in SSM, `/etc/notes/config.ini` (root:www-data 640) and MariaDB. Rotation is manual (bump `value_wo_version`, replace DB, refresh ASG).
- DB durability: notes live on a separate encrypted EBS volume. The DB bootstrap waits for the volume, formats it only if it has no filesystem, mounts it at `/var/lib/mysql` before installing MariaDB (the Debian postinst skips initialisation when data exists), and adds a `RequiresMountsFor` drop-in so MariaDB cannot start on the root disk. The instance has a fixed `private_ip` so app config survives replacement. `aws_volume_attachment` stops the instance before detaching.
- ASG uses EC2 health, not ELB health, so a DB outage does not make the group terminate every app server; the target group still gates traffic on `/health.php`. A failed app bootstrap runs `shutdown -h +10`, which fails the EC2 status check and gets the server replaced without any IAM grant. The ASG tracks `aws_launch_template.app.latest_version` so template changes trigger the configured rolling instance refresh.
- Web tier: `associate_public_ip_address = true` gives cloud-init a route out before the EIP association exists (the instance cannot depend on its own association). Nginx uses `resolver 169.254.169.253` with a variable `proxy_pass` so ALB IP changes are picked up.
- AMI: `var.ami_id` null means "Canonical's current 26.04 image from the SSM public parameter"; Kody pins the deployed image in `terraform.tfvars` so a new Canonical build does not replace servers on a routine apply.
- Internal ALB is plain HTTP (no certificate for an internal name); accepted and to be disclosed in Kody's security review.

## Deploy pipeline

`.github/workflows/terraform.yml`: `check` job (fmt, validate for root and bootstrap, the test) on every PR and push to `main`; `terraform` job (OIDC assume of `notes-github-deploy`, init with `backend.hcl`, plan) only on pushes to `main` and manual dispatches from `main`. Apply and destroy run only from a manual `workflow_dispatch` with that action chosen. Pull requests never get AWS credentials: a PR can rewrite the workflow it runs. The deploy role trusts only `refs/heads/main` of this repo, with GitHub's id-qualified subject (`repo:kodyabbott@646178/uofu-notes-3tier@1426283563:ref:refs/heads/main`); do not add `environment:` to the job, since that changes the subject claim. The role's IAM rights are bounded by name to the two runtime roles, not a least-privilege boundary. Repo secrets: `AWS_DEPLOY_ROLE_ARN`, `ADMIN_CIDR`. Repo variables: `SSH_PUBLIC_KEY`, `AMI_ID`.

## Context

- Private GitHub repo `kodyabbott/uofu-notes-3tier`. Nine reviewer collaborators are invited only at submission time.
- `~/.ssh/uofu-notes` is the challenge SSH key. `ssh -J` does not forward `-i`; run `ssh-add ~/.ssh/uofu-notes` before the bastion demo.
- A Codex session audited the full history on 2026-10-19; its backups are under `~/Documents/Codex/2026-10-19/lo/outputs/`.

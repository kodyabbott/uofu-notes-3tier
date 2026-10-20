# Terraform Practical: Three-Tier Notes Application

## Scenario

A small PHP application ("Notes") has been running on hand-built servers. The admin who built them has left, and the only record is a set of notes in `runbook/`. Your job is to take over the Terraform that was started, make it work, finish it, and make the whole environment reproducible: destroying it and applying again must give a working application with no manual steps.

## What you have been given

| Path | What it is |
|---|---|
| `main.tf` | The previous admin's Terraform. It does not apply cleanly, has security problems, and is incomplete. |
| `app/` | The application files (PHP) and the database schema. Do not change the application logic. |
| `runbook/` | The previous admin's notes on how each kind of server was set up by hand. |
| `loadtest/run.sh` | A small script to generate CPU load for testing. |

## Target architecture

Region `us-east-1`. Use Ubuntu Server 26.04 LTS and a `t3.micro` (or similar) instance size.

**Network**
- One VPC with three tiers: web, app and data.
- The web tier is a public subnet. The app tier is two private subnets in **two different Availability Zones**. The data tier is a private subnet.
- Servers in private subnets can reach the internet outbound, and cannot be reached from it.

**Web tier**
- One Nginx server in the public subnet with a stable public address.
- It is the public entry point for the application and forwards requests to the app tier.

**App tier**
- Apache + PHP servers behind an internal load balancer, spread across the two AZs.
- The tier scales out when average CPU utilization reaches **50%**. Minimum 2 servers, maximum 4.
- Any server the autoscaler launches must be serving the application, and passing health checks, **without anyone logging in**.

**Data tier**
- One MariaDB server.
- The notes must survive the database server being replaced.

**Access and security**
- A bastion server in the public subnet is used for administrative access to the other servers.
- App and database servers have no public IP addresses.
- Every security group in the existing Terraform currently allows all traffic from everywhere. Restrict them in the way you judge right for this architecture, and explain each rule you keep.
- No credentials in the repository. Explain how you handle the database password and where it ends up.

## Tasks

**Part 1: Make it work.** Get `terraform apply` to succeed from a clean state, and fix everything wrong with the existing configuration, including problems that do not stop it from applying. For each change, record in `NOTES.md` what was wrong, how you found it, and what you changed.

**Part 2: Finish it.** Build the missing pieces so the target architecture above is met, and the application works end to end.

**Part 3: Prove it.**
- Open the application through the web server's public address and add a note.
- SSH from your machine through the bastion to an app server and to the database server.
- Run `loadtest/run.sh` against the application, and show the group scaling out and the new server serving traffic.
- Show the database server being replaced without losing the notes.

**Part 4: Production standard.** Your final repository will be reviewed as if it were going into a production codebase that a team will maintain and that will be audited for security. Deliver it to that standard. Anything you restructure after your first apply must not destroy and recreate working resources.

**Part 5: Clean up.** Run `terraform destroy` and show a clean account.

## Ground rules

- Use your own AWS account. You have admin access.
- You may use any documentation and tools you like for the Terraform and everything else in the repository, **except `NOTES.md` and the architecture diagram** (see below).
- You may be asked questions about your design decisions.
- Quality counts as much as function. The same infrastructure written well and written badly will not score the same.
- Cost: the NAT gateway, load balancer and instances cost roughly $0.12 an hour while running, which is about $3 a day. Destroy the environment at the end of each working session.

## What to submit

The deadline and how to submit are in the email that came with this assignment. Your submission must contain:

1. Your Terraform and any supporting files, **without** `terraform.tfstate`, `*.pem` or any credentials, in the current files or in the commit history.
2. `NOTES.md`, containing:
   - **Fix log:** for each Part 1 change, what was wrong, how you found it, and what you changed.
   - **Design decisions:** the main decisions you made, the reasoning behind each, and the alternatives you considered and rejected. Include your security group rules and how you handle the database password.
   - **Security review:** what is still imperfect in your final design, and what you would do next.
3. **An architecture diagram** of what you built, made in draw.io or a similar tool. Commit both the source file (for example `.drawio`) and an exported PNG, and link the PNG from `NOTES.md`.
4. **Screenshots for Part 3**, in an `evidence/` folder: the application with the serving instance visible, the SSH hops, the autoscaling activity and CloudWatch alarm during the load test, the target group with the new server healthy, the database replacement, and the final destroy.

### Write `NOTES.md` and the diagram yourself

`NOTES.md` and the architecture diagram must be your own work, **without AI assistance**. Plain writing is fine, and we care about your reasoning, not polish. We want to understand what you built and why, in your own words, including anything an AI assistant produced for you elsewhere in the repository.

## Deploying

For team maintenance, start with [CONTRIBUTING.md](CONTRIBUTING.md), the
[implementation reference](docs/architecture.md), and [operations](docs/operations.md).
Agent guidance is in [AGENTS.md](AGENTS.md); pipeline setup is in
[bootstrap/README.md](bootstrap/README.md). The original challenge text above is unchanged.

Prerequisites: Terraform 1.11 or newer, AWS credentials for an admin role in the target account, and an SSH key pair on your machine.

```bash
cp terraform.tfvars.example terraform.tfvars   # set your public key path and your IP as a /32
terraform init -backend-config=backend.hcl     # state lives in S3; see bootstrap/ and backend.hcl
terraform apply
```

### From GitHub Actions

`.github/workflows/terraform.yml` runs format, validate and the bootstrap test on every pull request and push to `main`. Pushes to `main` also run a plan. Nothing is applied automatically: run the workflow by hand from `main` (Actions, "terraform", Run workflow) with `apply` or `destroy`. The AWS job authenticates with OIDC through the role that `bootstrap/` creates, which trusts only this repository's `main` branch; the repository secrets and variables it needs are listed in `bootstrap/README.md`.

By default the newest Canonical Ubuntu 26.04 image is used. After your first apply, set `ami_id` in `terraform.tfvars` (and the repository variable `AMI_ID` for CI) to the image you deployed so a later Canonical build does not replace servers on a routine apply.

`terraform output` prints the application URL, the bastion address, and an SSH command for the database server. App servers are listed under the Auto Scaling group named in the `app_autoscaling_group` output.

Each server configures itself from cloud-init on first boot (see `templates/`). The database password is created once as an SSM SecureString parameter and read by the app and database servers through their instance roles. It is never written to state or to the repository.

```bash
terraform destroy
```

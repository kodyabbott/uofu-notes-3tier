# Operations

Run commands from the repository root unless stated otherwise. These procedures
describe the current configuration; they do not authorize an agent to deploy,
replace, rotate, load-test, or destroy resources. Coordinate with the environment
owner, including any request to leave the stack running for screenshots.

## Access and state

Use Terraform compatible with [versions.tf](../versions.tf) (CI pins 1.16.6),
AWS CLI, and an SSH client. Select your own authorized AWS profile; no contributor
needs another person's profile name or private key. Confirm the account before
any state or infrastructure operation:

```bash
export AWS_PROFILE=your-authorized-profile
export AWS_REGION=us-east-1
aws sts get-caller-identity
```

For the existing environment, obtain the approved backend configuration and
access from its owner. [backend.hcl](../backend.hcl) targets the existing account;
do not initialize it expecting a new personal environment. A separate account
requires its own bootstrap resources and backend configuration. Follow
[bootstrap/README.md](../bootstrap/README.md), checking repository identity inputs
and whether an OIDC provider already exists before creation/import. Bootstrap
state stays local and must be stored securely outside Git; do not casually rerun
bootstrap from a directory that has lost that state.

Create local `terraform.tfvars` from the example only if it does not already
exist. Set your public-key path and permitted administrator CIDR. Pin the deployed
AMI in `ami_id`; keep the CI `AMI_ID` variable consistent. An unpinned AMI follows
Canonical's current image and can cause replacements on a later plan.

```bash
terraform init -backend-config=backend.hcl
terraform validate
terraform plan -out=change.tfplan
```

Review the entire plan, especially replacements and deletions, before an
authorized `terraform apply change.tfplan`. Store plan files locally, treat them
as sensitive, and remove them when finished. Do not commit state, plans, private
keys, or local variable files. Do not copy another operator's `.terraform/`
directory; initialize your own. Coordinate local operations with Actions because
the workflow concurrency group only serializes GitHub runs; backend locking does
not replace operator coordination.

## GitHub Actions

The existing workflow performs static checks on PRs and plans on pushes to `main`.
PRs do not receive AWS credentials. A manual run on `main` with `apply` or
`destroy` plans and then applies that saved plan in the same run: there is no
intermediate human approval step configured. Inspect a preceding plan and the
exact commit, inputs, and target account before dispatching. Confirm completion
in the run logs; dispatch acceptance is not deployment success.

Configuration names and bootstrap setup are in [bootstrap/README.md](../bootstrap/README.md).
Changes to a GitHub environment or OIDC subject require a corresponding trust
review; adding `environment:` changes the token subject. The checked-in trust is
specific to this repository, not a generic setting for a fork.

## Health and access checks

Read `terraform output` for the current addresses and ASG name. Fetch `app_url`
and `/health.php`; check ALB target health and ASG instance health independently.
For SSH, load your authorized private key locally with `ssh-add` and use the
`ssh_db_via_bastion` output. Obtain an app instance's private IP from the ASG/EC2
inventory and use the same bastion hop. An `-i` option for the final SSH target
does not by itself configure the jump host's identity; use your SSH agent or
explicit per-host SSH configuration. Never place private keys on the bastion.

| Symptom | Inspect before changing anything |
| --- | --- |
| Nginx 502/504 | Nginx logs, ALB DNS resolution, target health, web-to-ALB access |
| Unhealthy app target | `/var/log/cloud-init-output.log`, Apache status/logs, DB reachability and service health |
| Repeated app replacement | Bootstrap error and scheduled shutdown, package/SSM failures, NAT route and IAM permissions |
| Database unavailable | `SELECT @@datadir` and `findmnt -T /var/lib/mariadb`, EBS attachment, `systemctl status mariadb`, `journalctl -u mariadb` |
| SSH timeout | Current administrator address/CIDR, bastion IP, security groups, local key selection |
| OIDC assume-role failure | Branch, repository identity, configured role, token subject, and trust policy |

Logs can contain sensitive values; redact before sharing. Do not rerun the DB
bootstrap or format a device as a troubleshooting shortcut. Compare the actual
volume, mount, and filesystem to Terraform's expected volume first.

## Database replacement and recovery

The first replacement exercise on October 20, 2026 failed its persistence check.
The old bootstrap mounted EBS at `/var/lib/mysql`, but the installed MariaDB
package used `/var/lib/mariadb` on the root disk. The single automated test note
was lost when that root disk was deleted. The data-volume snapshot contained only
the unused filesystem and could not recover the note. The corrected bootstrap
uses the native path and checks MariaDB's actual backing device. Health checks
and the presence of a mounted volume alone do not prove persistence.

During the fix rollout that day, two subsequently written user notes were carried
over by a notes-only logical dump, imported onto the corrected EBS-backed database,
and verified against their original row hashes. This was a verified logical
restore, not survival across that replacement or recovery of the lost first note.

The subsequent replacement test that day passed: the same EBS volume and
filesystem UUID backed MariaDB after replacement, and all three pre-existing rows
(the two carried-over notes and one labeled test note) matched their before/after
SHA-256 fingerprints over id, body, writer instance, and creation time. No import
was performed during that replacement. A new application write succeeded afterward;
both ALB targets and the public health endpoint were healthy.

The inherited runbook's `/var/lib/mysql` path is stale for this Ubuntu 26.04
package. Recheck the actual data directory after AMI or package changes. EBS
snapshot restore and password rotation have not been demonstrated end to end.

Replacement is an outage operation. Before an authorized demonstration, record a
known note (including its row fields or hash), instance ID, and data-volume ID.
On the DB host, verify the running server's actual storage before stopping it:

```bash
DB_DATADIR="$(sudo mariadb --batch --skip-column-names -e 'SELECT @@datadir')"
findmnt --noheadings --output SOURCE,UUID,TARGET --target "$DB_DATADIR"
lsblk -d -o NAME,SERIAL
```

Match the source device's serial to the retained EBS volume ID: the NVMe serial
is the volume ID without its hyphen (`vol0123...` for `vol-0123...`). Stop the
procedure if it points to the root disk, or if the query, mount, or identity check fails.
A snapshot must cover the volume that actually contains the data. Pin the current
AMI and review:

```bash
terraform plan -replace=aws_instance.db -out=db-replace.tfplan
```

The database instance and its attachment may change; `aws_ebs_volume.db_data`
must remain. Stop if the plan deletes/replaces that volume or unrelated working
resources. Before applying, cleanly stop the DB instance and wait for it to reach
`stopped`; create a snapshot of the verified data volume and wait for `completed`.
Keep the backup until independent post-replacement verification passes. Apply the
reviewed plan only within the authorized maintenance scope.

Afterward verify the new SSH host key before reconnecting to the reused private
IP. Confirm cloud-init completed, MariaDB is running, and `SELECT @@datadir` maps
to the same EBS volume and filesystem UUID at `/var/lib/mariadb`. Compare the
recorded rows or hashes, verify a new application write, and confirm ALB targets
and the public health endpoint recover. Terraform apply success alone is not
proof that the database recovered or retained its data.
Kody creates any required submission screenshots independently.

If replacement fails, preserve the data volume and inspect attachment/mount and
startup logs. Reverting code does not restore deleted data. There is no automated
database backup or repeatable restore workflow in this repository; the one-off
logical restore above does not validate EBS snapshot recovery. Before maintenance
where data matters, arrange and verify an application-consistent backup and a
restore procedure with the owner. An arbitrary live EBS snapshot should not be
treated as a demonstrated database recovery mechanism.

## Password rotation

Rotation is manual and can interrupt service. [secrets.tf](../secrets.tf) uses
`value_wo_version` to trigger a new SSM value. Merely changing that value does not
update running app servers or MariaDB. In an authorized maintenance window,
review/apply the version increment, replace the DB instance while retaining its
data volume, then perform an ASG instance refresh so every app server reads the
new parameter. Confirm DB bootstrap completion, successful refresh, target
health, and note access. Do not print the password. A failed partial rotation
requires coordinated recovery of both consumers; a Git revert alone cannot
recover the previous ephemeral password.

## Cleanup and ownership transfer

After authorization, review a destroy plan before applying it. Root-module
destroy removes the DB data volume and notes as well as the application stack.
It does not remove the separately managed bootstrap resources. Verify root state
and AWS inventory; successful root destroy alone does not prove an empty account.

Retiring bootstrap needs separate administrator coordination after all dependent
Terraform activity has stopped: preserve required state securely, account for
S3 object versions, and confirm whether the OIDC provider is shared. Do not delete
a shared provider or purge state as routine cleanup. Hand off the bootstrap state,
backend identity, account access, and GitHub configuration to the next maintainer
through approved private channels, never through committed credentials.

# Implementation reference

This is a factual reference for maintainers of the Terraform configuration. It
does not replace the candidate-authored `NOTES.md` or architecture diagram.
The assignment remains the specification in [README](../README.md).

## Components and connections

The default deployment is in `us-east-1`, using Ubuntu 26.04 and `t3.micro`
instances. Configuration lives in the root module; `bootstrap/` separately owns
the state bucket and GitHub deployment identity.

| Component | Location and behavior | Source |
| --- | --- | --- |
| Network | One public subnet, two private app subnets in different AZs, one private data subnet; one NAT gateway in the public subnet supplies private outbound access | [network.tf](../network.tf) |
| Web | One Nginx EC2 instance with an Elastic IP; public HTTP entry point | [web.tf](../web.tf), [Nginx template](../templates/nginx-notes.conf.tftpl) |
| Load balancer | Internal ALB in both app subnets; HTTP listener and `/health.php` target checks | [app.tf](../app.tf) |
| Application | Apache/PHP EC2 Auto Scaling group; defaults of 2–4 instances and a 50% average CPU target | [app.tf](../app.tf), [variables.tf](../variables.tf) |
| Database | One MariaDB EC2 instance in the data subnet, fixed private IP, separate encrypted gp3 data volume | [db.tf](../db.tf) |
| Administration | Public bastion; SSH to the other servers through it | [bastion.tf](../bastion.tf) |

Request traffic passes from Nginx to the internal ALB, then to Apache/PHP, which
connects to MariaDB. Nginx resolves the ALB hostname through the VPC resolver so
it can follow changing ALB addresses. The application files are copied unchanged
from `app/` into instance user data.

The database remains on EC2. The assignment requires an SSH hop to the database
server and a server-replacement demonstration. This reference does not propose
substituting RDS or changing the target architecture.

## Access and credentials

[security.tf](../security.tf) is authoritative for network access:

| Destination | Allowed inbound connection |
| --- | --- |
| Bastion | TCP 22 from `admin_cidr` |
| Web | TCP 80 from the internet; TCP 22 from the bastion security group |
| ALB | TCP 80 from the web security group |
| App | TCP 80 from the ALB security group; TCP 22 from the bastion security group |
| Database | TCP 3306 from the app security group; TCP 22 from the bastion security group |

Instance egress includes internet HTTP/HTTPS for installation and AWS API access;
the bastion also permits SSH to the VPC. The ALB permits HTTP to the app security
group. App and database instances have no public IPs. EC2 metadata requires IMDSv2,
and root/data EBS volumes are encrypted.

[secrets.tf](../secrets.tf) generates an ephemeral password and supplies it to an
SSM SecureString through a write-only argument. The password is not persisted in
Terraform state. [iam.tf](../iam.tf) grants app and DB instance roles access to
that parameter. The app stores its runtime copy in `/etc/notes/config.ini`
(`root:www-data`, mode `0640`); MariaDB stores the database account credential.
Do not print the parameter or configuration file into shared logs.

## Bootstrap, replacement, and health

Cloud-init writes files and runs the scripts in [templates/](../templates/).
Package installation and SSM reads have bounded retries. Terraform explicitly
orders startup after the relevant routing, egress, and IAM dependencies.

The database script waits for its EBS data volume, formats it only when no
filesystem is detected, and mounts it at `/var/lib/mariadb` before installing
MariaDB. This is the installed Ubuntu 26.04 MariaDB 11.8 package's native data
directory; the inherited runbook's `/var/lib/mysql` path is legacy. After starting
MariaDB, bootstrap queries `@@datadir` and verifies that its backing device is the
expected EBS volume. A mismatch or failed check stops MariaDB and fails bootstrap
before granting application access. A systemd mount dependency prevents later
MariaDB starts without that mount. Instance replacement retains the separately
managed volume and fixed private IP; attachment removal stops the old instance
before detaching. A full Terraform destroy deletes the data volume. There is no configured backup policy.

The ALB checks application/database health before routing. The ASG uses EC2 health,
so an unhealthy ALB target alone does not trigger instance replacement. An app
bootstrap error schedules shutdown after ten minutes, allowing EC2 health handling
to replace the stopped instance. Launch-template version changes trigger a rolling
refresh with a configured minimum healthy percentage of 50%.

## State and delivery

The root module uses S3 state with encryption, bucket versioning, and native S3
locking via [backend.hcl](../backend.hcl). Bootstrap state is separate, local, and
ignored by Git. Operators must arrange its custody and backup.

The [workflow](../.github/workflows/terraform.yml) runs formatting, validation of
both modules, the app bootstrap failure test, and the DB data-volume guard test
on PRs and pushes to `main`.
Only `main` can run the AWS job. Pushes plan; manual dispatch can plan, apply, or
destroy. OIDC trust is restricted to this repository's ID-qualified `main` subject.
The deployment role has broad infrastructure permissions; resource-name limits
on its runtime IAM writes do not make it a least-privilege role.

## Current limitations

HTTP is used at the public entry point and between web/app tiers; HTTPS is not
configured. The web server, database, and NAT gateway are single-instance or
single-AZ dependencies. App placement in two AZs does not make the whole service
highly available. There is no configured database replication, automated backup,
or VPC flow logging. Password rotation requires coordinated operator work.
The CPU load exercise does not establish a supported concurrent-user count.

Use [operations](operations.md) for procedures and [contributing](../CONTRIBUTING.md)
for change review. Proposed improvements are in the [roadmap](roadmap.md). Changes to these behaviors require implementation and evidence;
documentation alone does not establish that a live deployment has passed a test.

# Notes — discussion points

## Main fixes

- Config review found both app subnets in one AZ, NAT in a private subnet, missing private route associations, and no stable web address. Split the app across two AZs, moved NAT public, fixed routes, and added a web EIP. Also replaced placeholder AMIs and corrected the bastion's security-group argument.
- Review found allow-all security groups and Terraform generating/storing the SSH private key. Terraform now imports only the operator's public key. Replaced allow-everything rules with specific connections between the layers.
- Added the internal ALB, 2–4 instance ASG, 50% CPU target, and cloud-init for all server roles. App/schema unchanged.
- Servers could start before routes and permissions were ready. Terraform `depends_on` orders startup after routes, security rules, and IAM policies. Retries handle propagation delays and temporary package failures.
- The first DB replacement lost one test note because the data was on the root disk. `SELECT @@datadir` showed `/var/lib/mariadb`, while the disk was mounted at the runbook's `/var/lib/mysql`. Fixed the mount and added a check that MariaDB is using the intended EBS volume before allowing app access. The lost note was not recovered. Two later user notes were migrated during the fix; a subsequent replacement preserved all three existing rows without import.

## Decisions

- Public Nginx > internal ALB > Apache/PHP > EC2 MariaDB. Kept the required architecture. A public ALB/RDS would change the assignment. Used one NAT to save cost.
- The data disk stays when the DB server is replaced. The replacement DB reuses the same EBS volume. Encryption protects stored data. A fixed private IP avoids app reconfiguration.
- ALB checks app + DB readiness. ASG uses EC2 health to avoid replacing every app server during a shared DB outage. Failed bootstrap schedules shutdown for replacement.
- HTTP goes from Nginx to ALB to app. Only app can reach DB on 3306. SSH enters through the bastion from `admin_cidr`, then reaches web/app/DB. [Exact rules](security.tf).
- The generated password goes to SSM SecureString through a write-only Terraform field. No password in state or user data. App/DB roles can read that parameter. Runtime copies include plaintext `/etc/notes/config.ini` (`0640`) and MariaDB authentication data.

## What was demonstrated

- Public reads/writes and SSH through the bastion.
- CPU load scaled **2 → 4**; new servers became healthy and served traffic.
- Corrected DB replacement retained rows on the same disk, with matching hashes.
- Clean redeployment created 62 resources and served reads/writes through both app servers without manual repair. [Screenshots and context](evidence/README.md); [redeploy evidence](evidence/redeploy-02-github-actions-apply-success.png).

## Still important / unfinished

- No authentication or TLS. The load endpoint is public. Add access controls/TLS, restrict load testing, tighten deployment IAM, and require approval of the exact apply plan. Add centralized logs and alerts.
- Nginx, NAT, and DB remain single points of failure.
- The separate data disk provides persistence across server replacement, not failover or backup. No scheduled backups. Full `terraform destroy` deletes the data disk.
- Later Apache failure alone does not trigger ASG replacement.
- Servers still allow outbound 80/443 for packages/APIs, and bastion SSH egress covers the whole VPC. These rules need narrowing.
- Password rotation needs coordinated DB/app updates, can interrupt access, and hasn't been fully tested.

## Diagram 
![request flow](diagram/uofu-notes-aws-architecture-01-request-flow.png)
![access & operations](diagram/uofu-notes-aws-architecture-02-access-and-operations.png)
[source](diagram/uofu-notes-aws-architecture-source.json)

More detail: [architecture](docs/architecture.md), [next steps](docs/roadmap.md).

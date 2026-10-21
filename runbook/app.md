# App server

Inherited runbook, updated October 20, 2026 against the current bootstrap.
The original manual instructions remain in Git at `30cfea2`. Use
[operations](../docs/operations.md) for deployment and maintenance; this page
explains the automated Ubuntu 26.04 setup.

## Startup and credentials

[Cloud-init](../templates/app.yaml.tftpl) writes the unchanged PHP application
files into `/var/www/html/`. The [app bootstrap](../templates/app-bootstrap.sh.tftpl):

1. Installs Apache, PHP, and the MySQL extension with bounded retries.
2. Retrieves the database password from SSM SecureString through the app instance
   role, retrying temporary failures. It uses the same parameter as DB bootstrap.
3. Creates `/etc/notes` as `root:www-data`, mode `0750`, and sets `umask 027`
   **before writing** `config.ini`. The resulting file is `root:www-data`, mode
   `0640`, outside the document root. It contains the DB private IP, database
   `notes`, user `notes_app`, and the retrieved password.
4. Removes Apache's default `index.html` so the PHP home page is served, then
   enables, starts, and reloads Apache.

The inherited manual example suppressed `tee` output, but wrote the secret before
tightening permissions. Follow the bootstrap's permission setup and SSM retrieval
instead of pasting a password into a shell command. Do not print `config.ini`,
enable shell tracing around secret retrieval, or share unredacted bootstrap logs.
File permissions do not hide the password from a compromised app process.

[Terraform](../app.tf) orders startup after private routing, egress rules, and
the SSM role policy using `depends_on`. Current package and parameter retrieval
use NAT; the SSM interface endpoint is proposed in [SEC-8](../docs/roadmap.md#security).
Changing the parameter alone does not update running servers; follow
[password rotation](../docs/operations.md#password-rotation).

## Health and access

- Apache listens on port 80. Its security group accepts HTTP from the internal
  ALB and SSH from the bastion; the server has no public IP.
- `/health.php` returns 200 when DB connection and `SELECT 1` succeed, and 503
  when the check fails. This does not prove note writes or disk persistence.
- The ALB gates traffic on that check. The ASG uses EC2 health, so a shared DB
  outage does not replace every app server. A bootstrap error schedules shutdown
  after ten minutes for replacement; a later Apache failure alone does not.
- `/load.php?ms=500` generates about half a second of CPU work per request. Use
  it only for an authorized load test; it remains publicly reachable through Nginx.
- The home page displays the serving instance ID when instance metadata is available.

Read-only checks on an app host reached through the bastion:

```bash
sudo systemctl is-active apache2
sudo stat -c '%U:%G %a %n' /etc/notes /etc/notes/config.ini
curl --fail --show-error --silent http://127.0.0.1/health.php
```

These inspect status, permissions, and health without displaying the password.
Also check ALB target health and the public route as described in operations.

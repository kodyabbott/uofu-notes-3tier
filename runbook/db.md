# Database server

Inherited runbook, corrected October 20, 2026 against the deployed-version
bootstrap and recorded replacement test. The original manual instructions remain
in Git at `30cfea2`. Use [operations](../docs/operations.md) for deployment,
replacement, and recovery; this page explains the current setup.

## Storage correction

The original statement that all data lives in `/var/lib/mysql` was incorrect for
the installed Ubuntu 26.04 MariaDB 11.8 package. `SELECT @@datadir;` returned
`/var/lib/mariadb/`. Mounting the persistent disk at the old path left the actual
database on the root disk; the first replacement lost one test note.

The [DB bootstrap](../templates/db-bootstrap.sh.tftpl) now:

1. Waits for the specific EBS data volume, formats it only if no filesystem
   exists, and mounts it at `/var/lib/mariadb` **before installing MariaDB**.
2. Requires that mount for MariaDB service startup.
3. Queries the running server's `@@datadir` and checks that its backing device is
   the intended EBS volume. A failed check stops MariaDB and fails bootstrap
   before granting application access.

Separating the data disk's lifecycle from the server preserves the notes:
[Terraform](../db.tf) retains and reattaches that volume during DB instance
replacement. Encryption protects stored data. A full Terraform destroy deletes
the volume; this design is not a backup or automatic failover.

For read-only inspection on the DB host:

```bash
sudo mariadb --batch --skip-column-names -e 'SELECT @@datadir;'
db_datadir="$(sudo mariadb --batch --skip-column-names -e 'SELECT @@datadir;')" &&
  test -n "$db_datadir" &&
  findmnt --target "$db_datadir" --output TARGET,SOURCE,FSTYPE
```

Compare the returned device with the expected data-volume identity, as the
bootstrap does; seeing a mount alone is insufficient. These inspection commands
do not migrate existing data. An existing database needs a verified backup and
a planned migration before changing mounts.

## Listener and credentials

The bootstrap writes this to `/etc/mysql/mariadb.conf.d/99-bind.cnf`:

```ini
[mysqld]
bind-address=0.0.0.0
```

This listens on **all IPv4 interfaces**, including the private interface. It
does not set the data directory. The DB has no public IP; its security group
allows port 3306 only from the app security group, and SSH only from the bastion.

The current deployment generates the password into SSM SecureString. App and DB
bootstrap retrieve the same parameter through their instance roles; do not
choose a separate manual password. The app's runtime copy is
`/etc/notes/config.ini` (`root:www-data`, mode `0640`). Avoid printing secrets.

Bootstrap creates the `notes` database, creates or updates `'notes_app'@'%'`,
grants only `SELECT` and `INSERT` on `notes.*`, and imports the unchanged
[schema](../app/db/schema.sql). The `%` host grant and all-interface listener
remain hardening items in [SEC-6](../docs/roadmap.md#security).

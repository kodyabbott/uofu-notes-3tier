# Database server

Notes from the previous admin. Ubuntu Server 26.04 LTS. Run as a sudo-capable user (the default `ubuntu` user).

```bash
sudo apt-get update
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y mariadb-server
sudo systemctl enable --now mariadb

# Listen on the private interface, not only localhost
# (overrides bind-address = 127.0.0.1 in 50-server.cnf)
printf '[mysqld]\nbind-address=0.0.0.0\n' | sudo tee /etc/mysql/mariadb.conf.d/99-bind.cnf
sudo systemctl restart mariadb

# Create the database and the application user
sudo mysql <<'SQL'
CREATE DATABASE IF NOT EXISTS notes;
CREATE USER IF NOT EXISTS 'notes_app'@'%' IDENTIFIED BY '<choose a password>';
GRANT SELECT, INSERT ON notes.* TO 'notes_app'@'%';
FLUSH PRIVILEGES;
SQL

# Create the table (the file is app/db/schema.sql)
sudo mysql notes < schema.sql
```

Notes
- All data lives in `/var/lib/mysql`.
- The password you choose must match the one in the app servers' `/etc/notes/config.ini`.
- Port 3306 only needs to be reachable by the app servers.

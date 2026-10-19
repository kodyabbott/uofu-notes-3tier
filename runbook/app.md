# App server

Notes from the previous admin. Ubuntu Server 26.04 LTS. Run as a sudo-capable user (the default `ubuntu` user).

```bash
sudo apt-get update
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y apache2 libapache2-mod-php php-mysql
sudo systemctl enable --now apache2

# Remove the stock Apache page, otherwise it is served instead of index.php
sudo rm -f /var/www/html/index.html

# Copy the application files (everything in app/ except the db/ folder)
sudo cp index.php health.php db.php load.php /var/www/html/

# Application config
sudo mkdir -p /etc/notes
sudo tee /etc/notes/config.ini >/dev/null <<'EOF'
[db]
host=<private IP or DNS name of the database server>
name=notes
user=notes_app
password=<the password set on the database server>
EOF
sudo chown root:www-data /etc/notes/config.ini
sudo chmod 640 /etc/notes/config.ini
```

Notes
- Apache listens on port 80.
- `/health.php` returns 200 only when the database is reachable, and 503 otherwise.
- `/load.php?ms=500` burns CPU for half a second. Used to test scaling.
- The home page shows which instance served the request.

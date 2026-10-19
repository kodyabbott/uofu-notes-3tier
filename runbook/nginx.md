# Web server (Nginx)

Notes from the previous admin. Ubuntu Server 26.04 LTS. Run as a sudo-capable user (the default `ubuntu` user).

```bash
sudo apt-get update
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y nginx

# Turn off the stock default site so only the proxy answers on port 80
# (it also claims default_server, which would make nginx -t fail).
sudo rm -f /etc/nginx/sites-enabled/default

sudo tee /etc/nginx/conf.d/notes.conf >/dev/null <<'EOF'
server {
    listen 80 default_server;

    location / {
        proxy_pass http://<DNS name of the internal load balancer>;
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-For $remote_addr;
    }
}
EOF

sudo nginx -t
sudo systemctl enable nginx
sudo systemctl reload nginx
```

Notes
- This server only forwards traffic. It holds no application code.
- Anyone on the internet needs to reach it on port 80.

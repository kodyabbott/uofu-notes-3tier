# Web server (Nginx)

Inherited runbook, updated October 20, 2026 against the current bootstrap.
The original manual instructions remain in Git at `30cfea2`. Use
[operations](../docs/operations.md) for deployment and maintenance; this page
explains the automated Ubuntu 26.04 setup.

## Proxy configuration

Nginx is the public HTTP entry point, with a stable Elastic IP. It forwards to
the internal ALB, which distributes requests to Apache/PHP app servers. Nginx
holds no application code or database credentials. SSH is allowed only from the
bastion; public HTTPS is not configured.

The inherited `proxy_pass` example did not refresh the ALB's DNS addresses while
running. The [current template](../templates/nginx-notes.conf.tftpl) uses the VPC
resolver and a variable-based upstream so it can follow address changes, with a
ten-second DNS cache lifetime:

```nginx
server {
    listen 80 default_server;

    resolver 169.254.169.253 valid=10s ipv6=off;
    set $app_upstream "http://${alb_dns_name}";

    location / {
        proxy_pass $app_upstream;
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-For $remote_addr;
    }
}
```

`${alb_dns_name}` is a Terraform template placeholder filled from the actual ALB;
it is not a shell or Nginx variable. `$app_upstream`, `$host`, and `$remote_addr`
remain literal Nginx variables in the generated file. Terraform renders this
configuration; do not paste the unrendered example into a live server.
See [Nginx's variable-based proxy resolution](https://nginx.org/en/docs/http/ngx_http_proxy_module.html#proxy_pass).

## Startup and checks

[Terraform](../web.tf) supplies the rendered configuration through
[cloud-init](../templates/web.yaml.tftpl). The
[web bootstrap](../templates/web-bootstrap.sh.tftpl) installs Nginx with retries,
removes its default site, installs `/etc/nginx/conf.d/notes.conf`, validates it
with `nginx -t`, then enables, starts, and reloads Nginx. Terraform `depends_on`
orders instance startup after the public route and required egress rules.

Read-only checks on the web host reached through the bastion:

```bash
sudo nginx -t
sudo systemctl is-active nginx
curl --fail --show-error --silent http://127.0.0.1/health.php
```

The local request passes through Nginx and the ALB to an app server and its DB
health check. Also check the public `app_url` from outside the VPC. For 502/504
responses, inspect ALB DNS resolution, target health, Nginx logs, and the
web-to-ALB security rules before changing configuration.

This remains a single web server: healthy app targets cannot compensate for its
failure. HTTPS and web-tier availability improvements are in the
[roadmap](../docs/roadmap.md).

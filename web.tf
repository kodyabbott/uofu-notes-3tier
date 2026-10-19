locals {
  web_user_data = templatefile("${path.module}/templates/web.yaml.tftpl", {
    nginx_conf_b64 = base64encode(templatefile("${path.module}/templates/nginx-notes.conf.tftpl", {
      alb_dns_name = aws_lb.app.dns_name
    }))
  })
}

resource "aws_instance" "web" {
  ami                    = local.ami_id
  instance_type          = var.instance_type
  key_name               = aws_key_pair.admin.key_name
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.web.id]

  # Auto-assigned IP gives cloud-init a route out before the EIP attaches.
  associate_public_ip_address = true

  user_data                   = local.web_user_data
  user_data_replace_on_change = true

  metadata_options {
    http_tokens = "required"
  }

  root_block_device {
    volume_type = "gp3"
    encrypted   = true
  }

  tags = { Name = "${var.project}-web" }

  # First boot installs packages, so the route to the internet must exist.
  depends_on = [aws_route.public_internet, aws_route_table_association.public]
}

# A stable public address that survives the instance being replaced.
resource "aws_eip" "web" {
  domain = "vpc"

  tags = { Name = "${var.project}-web" }

  depends_on = [aws_internet_gateway.main]
}

resource "aws_eip_association" "web" {
  instance_id   = aws_instance.web.id
  allocation_id = aws_eip.web.id
}

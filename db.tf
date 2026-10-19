locals {
  db_user_data = templatefile("${path.module}/templates/db.yaml.tftpl", {
    schema_b64 = filebase64("${path.module}/app/db/schema.sql")
    bootstrap_b64 = base64encode(templatefile("${path.module}/templates/db-bootstrap.sh.tftpl", {
      region                = var.region
      db_password_parameter = aws_ssm_parameter.db_password.name
      volume_id_nodash      = replace(aws_ebs_volume.db_data.id, "-", "")
    }))
  })
}

# The notes live on this volume, not on the instance, so the server can be
# replaced without losing them.
resource "aws_ebs_volume" "db_data" {
  availability_zone = local.az_a
  size              = var.db_volume_size
  type              = "gp3"
  encrypted         = true

  tags = { Name = "${var.project}-db-data" }
}

resource "aws_instance" "db" {
  ami                    = local.ami_id
  instance_type          = var.instance_type
  key_name               = aws_key_pair.admin.key_name
  subnet_id              = aws_subnet.data.id
  private_ip             = local.db_private_ip
  vpc_security_group_ids = [aws_security_group.db.id]
  iam_instance_profile   = aws_iam_instance_profile.db.name

  user_data                   = local.db_user_data
  user_data_replace_on_change = true

  metadata_options {
    http_tokens = "required"
  }

  root_block_device {
    volume_type = "gp3"
    encrypted   = true
  }

  tags = { Name = "${var.project}-db" }

  # First boot installs packages and reads SSM, so the NAT route, the egress
  # rules and the role policy must all exist; none is implied by references.
  depends_on = [
    aws_route.private_internet,
    aws_route_table_association.data,
    aws_vpc_security_group_egress_rule.db_http_out,
    aws_vpc_security_group_egress_rule.db_https_out,
    aws_iam_role_policy.db_read_db_password,
  ]
}

resource "aws_volume_attachment" "db_data" {
  device_name = "/dev/sdf"
  volume_id   = aws_ebs_volume.db_data.id
  instance_id = aws_instance.db.id

  # Clean unmount before the volume moves to a replacement instance.
  stop_instance_before_detaching = true
}

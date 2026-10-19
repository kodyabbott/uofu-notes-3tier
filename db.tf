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


  metadata_options {
    http_tokens = "required"
  }

  root_block_device {
    volume_type = "gp3"
    encrypted   = true
  }

  tags = { Name = "${var.project}-db" }
}

resource "aws_volume_attachment" "db_data" {
  device_name = "/dev/sdf"
  volume_id   = aws_ebs_volume.db_data.id
  instance_id = aws_instance.db.id

  # Clean unmount before the volume moves to a replacement instance.
  stop_instance_before_detaching = true
}

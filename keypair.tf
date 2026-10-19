# Only the public half of the key is known to Terraform.
resource "aws_key_pair" "admin" {
  key_name   = "${var.project}-admin"
  public_key = file(pathexpand(var.ssh_public_key_path))

  tags = { Name = "${var.project}-admin" }
}

# The database password is generated as an ephemeral value and written to a
# SecureString parameter through a write-only argument, so it is never stored
# in Terraform state or in any file. Servers fetch it at boot using their
# instance role. Bump db_password_version to rotate it.

ephemeral "random_password" "db" {
  length  = 32
  special = false
}

resource "aws_ssm_parameter" "db_password" {
  name             = "/${var.project}/db/password"
  description      = "MariaDB password for the notes_app user"
  type             = "SecureString"
  value_wo         = ephemeral.random_password.db.result
  value_wo_version = 1

  tags = { Name = "${var.project}-db-password" }
}

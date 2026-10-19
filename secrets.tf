# The database password is generated as an ephemeral value and written to a
# SecureString parameter through a write-only argument, so it is never stored
# in Terraform state or in the repository. At runtime it exists in three
# places: this parameter, /etc/notes/config.ini on each app server (root:www-data,
# mode 640) and the notes_app account inside MariaDB.
#
# Rotation is not automatic. To rotate: raise value_wo_version, apply, then
# replace the database instance and refresh the app group so both sides read
# the new value at boot.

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

data "aws_caller_identity" "current" {}

data "aws_availability_zones" "available" {
  state = "available"
}

# Canonical publishes the current Ubuntu AMI id for each release and region.
# Only consulted when var.ami_id is not set.
data "aws_ssm_parameter" "ubuntu_ami" {
  count = var.ami_id == null ? 1 : 0

  name = "/aws/service/canonical/ubuntu/server/26.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

locals {
  az_a   = data.aws_availability_zones.available.names[0]
  az_b   = data.aws_availability_zones.available.names[1]
  ami_id = coalesce(var.ami_id, one(data.aws_ssm_parameter.ubuntu_ami[*].insecure_value))

  app_subnets = {
    a = { cidr = var.app_subnet_cidrs[0], az = local.az_a }
    b = { cidr = var.app_subnet_cidrs[1], az = local.az_b }
  }

  # Named here so the IAM policy can reference the group without a cycle.
  app_asg_name = "${var.project}-app"

  # Fixed address so app servers keep working when the DB instance is replaced.
  db_private_ip = cidrhost(var.data_subnet_cidr, 10)
}

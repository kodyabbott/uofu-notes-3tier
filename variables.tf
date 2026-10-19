variable "project" {
  description = "Short name used to tag and name every resource."
  type        = string
  default     = "notes"
}

variable "region" {
  description = "AWS region to deploy into."
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR for the public (web) subnet. Lives in the first AZ."
  type        = string
  default     = "10.0.0.0/24"
}

variable "app_subnet_cidrs" {
  description = "CIDRs for the two private app subnets. Each is placed in a different AZ, in order."
  type        = list(string)
  default     = ["10.0.10.0/24", "10.0.11.0/24"]

  validation {
    condition     = length(var.app_subnet_cidrs) == 2
    error_message = "Exactly two app subnet CIDRs are required, one per AZ."
  }
}

variable "data_subnet_cidr" {
  description = "CIDR for the private data subnet. Lives in the first AZ, same as the EBS data volume."
  type        = string
  default     = "10.0.20.0/24"
}

variable "ami_id" {
  description = "Ubuntu 26.04 AMI to use. Leave null to look up Canonical's current image; set it to pin a known image so routine applies do not replace servers."
  type        = string
  default     = null
}

variable "instance_type" {
  description = "Instance type for every server."
  type        = string
  default     = "t3.micro"
}

variable "ssh_public_key_path" {
  description = "Path to the SSH public key installed on every server. The private key never touches Terraform."
  type        = string
}

variable "admin_cidr" {
  description = "CIDR allowed to SSH to the bastion, normally your own public IP as a /32."
  type        = string

  validation {
    condition     = can(cidrhost(var.admin_cidr, 0)) && var.admin_cidr != "0.0.0.0/0"
    error_message = "admin_cidr must be a valid CIDR and must not be 0.0.0.0/0."
  }
}

variable "app_min_size" {
  description = "Minimum number of app servers."
  type        = number
  default     = 2
}

variable "app_max_size" {
  description = "Maximum number of app servers."
  type        = number
  default     = 4
}

variable "app_cpu_target" {
  description = "Average CPU percentage at which the app tier scales out."
  type        = number
  default     = 50
}

variable "db_volume_size" {
  description = "Size in GiB of the persistent EBS volume that holds /var/lib/mysql."
  type        = number
  default     = 10
}

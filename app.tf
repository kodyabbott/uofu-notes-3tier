locals {
  # The application files are shipped unchanged from app/ inside user data.
  app_files = {
    for name in fileset("${path.module}/app", "*.php") :
    name => filebase64("${path.module}/app/${name}")
  }

  app_user_data = templatefile("${path.module}/templates/app.yaml.tftpl", {
    app_files = local.app_files
    bootstrap_b64 = base64encode(templatefile("${path.module}/templates/app-bootstrap.sh.tftpl", {
      region                = var.region
      db_password_parameter = aws_ssm_parameter.db_password.name
      db_host               = local.db_private_ip
    }))
  })
}

########################################
# Internal load balancer
########################################

resource "aws_lb" "app" {
  name               = "${var.project}-app"
  internal           = true
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = [for s in aws_subnet.app : s.id]

  drop_invalid_header_fields = true

  tags = { Name = "${var.project}-app" }
}

resource "aws_lb_target_group" "app" {
  name                 = "${var.project}-app"
  port                 = 80
  protocol             = "HTTP"
  vpc_id               = aws_vpc.main.id
  deregistration_delay = 30

  health_check {
    path                = "/health.php"
    matcher             = "200"
    interval            = 15
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }

  tags = { Name = "${var.project}-app" }
}

resource "aws_lb_listener" "app" {
  load_balancer_arn = aws_lb.app.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }

  tags = { Name = "${var.project}-app" }
}

########################################
# Auto Scaling group
########################################

resource "aws_launch_template" "app" {
  name_prefix            = "${var.project}-app-"
  image_id               = local.ami_id
  instance_type          = var.instance_type
  key_name               = aws_key_pair.admin.key_name
  vpc_security_group_ids = [aws_security_group.app.id]
  user_data              = base64encode(local.app_user_data)
  update_default_version = true

  iam_instance_profile {
    name = aws_iam_instance_profile.app.name
  }

  # One-minute CPU metrics so the scaling alarm reacts quickly.
  monitoring {
    enabled = true
  }

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  block_device_mappings {
    device_name = "/dev/sda1"

    ebs {
      volume_type = "gp3"
      encrypted   = true
    }
  }

  tag_specifications {
    resource_type = "instance"
    tags          = merge(local.common_tags, { Name = "${var.project}-app" })
  }

  tag_specifications {
    resource_type = "volume"
    tags          = merge(local.common_tags, { Name = "${var.project}-app" })
  }

  tags = { Name = "${var.project}-app" }
}

resource "aws_autoscaling_group" "app" {
  name                = "${var.project}-app"
  min_size            = var.app_min_size
  max_size            = var.app_max_size
  desired_capacity    = var.app_min_size
  vpc_zone_identifier = [for s in aws_subnet.app : s.id]
  target_group_arns   = [aws_lb_target_group.app.arn]

  # EC2 health only: the target group still gates traffic on /health.php, but
  # a database outage must not make the group terminate every app server.
  health_check_type         = "EC2"
  health_check_grace_period = 300

  launch_template {
    id = aws_launch_template.app.id
    # A concrete version, not "$Latest", so a template change alters this
    # resource and starts the instance refresh below.
    version = aws_launch_template.app.latest_version
  }

  instance_refresh {
    strategy = "Rolling"

    preferences {
      min_healthy_percentage = 50
    }
  }

  tag {
    key                 = "Name"
    value               = "${var.project}-app"
    propagate_at_launch = true
  }

  lifecycle {
    # The scaling policy owns the live size.
    ignore_changes = [desired_capacity]
  }

  # First boot installs packages and reads SSM, so the NAT route, the egress
  # rules and the role policy must all exist; none is implied by references.
  depends_on = [
    aws_route.private_internet,
    aws_route_table_association.app,
    aws_vpc_security_group_egress_rule.app_http_out,
    aws_vpc_security_group_egress_rule.app_https_out,
    aws_iam_role_policy.app_read_db_password,
  ]
}

resource "aws_autoscaling_policy" "app_cpu" {
  name                      = "${var.project}-app-cpu"
  autoscaling_group_name    = aws_autoscaling_group.app.name
  policy_type               = "TargetTrackingScaling"
  estimated_instance_warmup = 120

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
    target_value = var.app_cpu_target
  }
}

output "app_url" {
  description = "Public address of the application."
  value       = "http://${aws_eip.web.public_ip}/"
}

output "web_public_ip" {
  description = "Elastic IP of the Nginx server."
  value       = aws_eip.web.public_ip
}

output "bastion_public_ip" {
  description = "Public IP of the bastion."
  value       = aws_instance.bastion.public_ip
}

output "internal_alb_dns_name" {
  description = "DNS name of the internal load balancer in front of the app tier."
  value       = aws_lb.app.dns_name
}

output "db_private_ip" {
  description = "Fixed private IP of the MariaDB server."
  value       = aws_instance.db.private_ip
}

output "ssh_db_via_bastion" {
  description = "SSH to the database server through the bastion."
  value       = "ssh -J ubuntu@${aws_instance.bastion.public_ip} ubuntu@${aws_instance.db.private_ip}"
}

output "app_autoscaling_group" {
  description = "Name of the app tier Auto Scaling group; list its instances to pick an SSH target."
  value       = aws_autoscaling_group.app.name
}

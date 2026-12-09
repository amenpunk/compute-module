output "public_ip" {
  value       = "http://${aws_instance.web_public.public_ip}"
  description = "Public IP address of the EC2 instance"
}

output "public_dns" {
  value       = "http://${aws_instance.web_public.public_dns}"
  description = "Public DNS of the EC2 instance"
}

output "private_ip" {
  value       = aws_instance.private_ec2.private_ip
  description = "Private IP address of the EC2 instance"
}

output "web_public_raw_ip" {
  value       = aws_instance.web_public.public_ip
  description = "Raw public IPv4 of web_public for SCP/SSH"
}

output "db_secret_arn" {
  value       = aws_secretsmanager_secret.db_credentials.arn
  description = "ARN of the database credentials secret in Secrets Manager"
}

output "db_password" {
  value       = random_password.db_password.result
  description = "Generated database password (sensitive)"
  sensitive   = true
}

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

# EC2 Instance outputs
output "instance_id" {
  description = "ID of the EC2 instance"
  value       = aws_instance.jfrog_instance.id
}

output "instance_public_ip" {
  description = "Public IP address of the EC2 instance"
  value       = aws_eip.jfrog_eip.public_ip
}

output "instance_private_ip" {
  description = "Private IP address of the EC2 instance"
  value       = aws_instance.jfrog_instance.private_ip
}

output "instance_public_dns" {
  description = "Public DNS name of the EC2 instance"
  value       = aws_instance.jfrog_instance.public_dns
}

# JFrog Artifactory URLs
output "jfrog_url" {
  description = "JFrog Artifactory web interface URL"
  value       = "http://${aws_eip.jfrog_eip.public_ip}:8081/artifactory"
}

output "jfrog_admin_url" {
  description = "JFrog Artifactory admin URL"
  value       = "http://${aws_eip.jfrog_eip.public_ip}:8081/ui"
}

# Security Group
output "security_group_id" {
  description = "ID of the security group"
  value       = aws_security_group.jfrog_sg.id
}

# VPC Information
output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.jfrog_vpc.id
}

output "subnet_id" {
  description = "ID of the public subnet"
  value       = aws_subnet.jfrog_public_subnet.id
}

# SSH Connection
output "ssh_connection_command" {
  description = "SSH command to connect to the instance"
  value       = "ssh -i ${var.private_key_path} ec2-user@${aws_eip.jfrog_eip.public_ip}"
}

# Diagnostic command
output "diagnostic_command" {
  description = "Command to run diagnostics on the instance"
  value       = "ssh -i ${var.private_key_path} ec2-user@${aws_eip.jfrog_eip.public_ip} 'sudo /tmp/diagnose.sh'"
}

# Key Pair
output "key_pair_name" {
  description = "Name of the key pair"
  value       = aws_key_pair.jfrog_key.key_name
}

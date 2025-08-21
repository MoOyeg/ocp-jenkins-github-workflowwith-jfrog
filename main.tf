# Provider configuration
terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# Data source for latest Amazon Linux 2 AMI
data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# Create a VPC
resource "aws_vpc" "jfrog_vpc" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "${var.project_name}-vpc"
  }
}

# Create an Internet Gateway
resource "aws_internet_gateway" "jfrog_igw" {
  vpc_id = aws_vpc.jfrog_vpc.id

  tags = {
    Name = "${var.project_name}-igw"
  }
}

# Create a public subnet
resource "aws_subnet" "jfrog_public_subnet" {
  vpc_id                  = aws_vpc.jfrog_vpc.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.project_name}-public-subnet"
  }
}

# Data source for availability zones
data "aws_availability_zones" "available" {
  state = "available"
}

# Create a route table
resource "aws_route_table" "jfrog_public_rt" {
  vpc_id = aws_vpc.jfrog_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.jfrog_igw.id
  }

  tags = {
    Name = "${var.project_name}-public-rt"
  }
}

# Associate route table with subnet
resource "aws_route_table_association" "jfrog_public_rta" {
  subnet_id      = aws_subnet.jfrog_public_subnet.id
  route_table_id = aws_route_table.jfrog_public_rt.id
}

# Create security group
resource "aws_security_group" "jfrog_sg" {
  name        = "${var.project_name}-security-group"
  description = "Security group for JFrog Artifactory"
  vpc_id      = aws_vpc.jfrog_vpc.id

  # SSH access
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "SSH access"
  }

  # JFrog Artifactory web interface
  ingress {
    from_port   = 8081
    to_port     = 8081
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "JFrog Artifactory web interface"
  }

  # JFrog Artifactory secure web interface
  ingress {
    from_port   = 8082
    to_port     = 8082
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "JFrog Artifactory secure web interface"
  }

  # HTTP
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTP"
  }

  # HTTPS
  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTPS"
  }

  # Outbound rules
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "All outbound traffic"
  }

  tags = {
    Name = "${var.project_name}-sg"
  }
}

# Create key pair
resource "aws_key_pair" "jfrog_key" {
  key_name   = "${var.project_name}-key"
  public_key = file(var.public_key_path)

  tags = {
    Name = "${var.project_name}-key"
  }
}

# Create IAM role for EC2 instance
resource "aws_iam_role" "jfrog_role" {
  name = "${var.project_name}-ec2-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name = "${var.project_name}-ec2-role"
  }
}

# Attach CloudWatch agent policy
resource "aws_iam_role_policy_attachment" "cloudwatch_agent" {
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
  role       = aws_iam_role.jfrog_role.name
}

# Create instance profile
resource "aws_iam_instance_profile" "jfrog_profile" {
  name = "${var.project_name}-ec2-profile"
  role = aws_iam_role.jfrog_role.name

  tags = {
    Name = "${var.project_name}-ec2-profile"
  }
}

# Create EC2 instance
resource "aws_instance" "jfrog_instance" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = var.instance_type
  key_name               = aws_key_pair.jfrog_key.key_name
  vpc_security_group_ids = [aws_security_group.jfrog_sg.id]
  subnet_id              = aws_subnet.jfrog_public_subnet.id
  iam_instance_profile   = aws_iam_instance_profile.jfrog_profile.name

  root_block_device {
    volume_type = "gp3"
    volume_size = var.root_volume_size
    encrypted   = true
  }

  user_data = base64encode(<<-EOF
#!/bin/bash
# Minimal user_data - just prepare the system
yum update -y
yum install -y wget curl unzip

# Create log file for installation tracking
touch /var/log/jfrog-install.log
chmod 666 /var/log/jfrog-install.log
echo "$(date): Instance started, waiting for provisioners..." >> /var/log/jfrog-install.log
EOF
  )

  tags = {
    Name = "${var.project_name}-jfrog-instance"
  }

  # Copy installation script to the instance
  provisioner "file" {
    source      = "${path.module}/user_data.sh"
    destination = "/tmp/user_data_install.sh"

    connection {
      type        = "ssh"
      user        = "ec2-user"
      private_key = file(var.private_key_path)
      host        = self.public_ip
      timeout     = "10m"
    }
  }

  # Copy diagnostic script to the instance
  provisioner "file" {
    source      = "${path.module}/diagnose.sh"
    destination = "/tmp/diagnose.sh"

    connection {
      type        = "ssh"
      user        = "ec2-user"
      private_key = file(var.private_key_path)
      host        = self.public_ip
      timeout     = "10m"
    }
  }

  # Copy JFrog tar file to the instance and run installation
  provisioner "file" {
    source      = var.jfrog_tar_file_path
    destination = "/tmp/jfrog-artifactory.tar.gz"

    connection {
      type        = "ssh"
      user        = "ec2-user"
      private_key = file(var.private_key_path)
      host        = self.public_ip
      timeout     = "10m"
    }
  }

  # Run the installation script after file is copied
  provisioner "remote-exec" {
    inline = [
      "sudo chmod +x /tmp/user_data_install.sh",
      "sudo chmod +x /tmp/diagnose.sh",
      "echo 'Starting JFrog installation...'",
      "sudo /tmp/user_data_install.sh || echo 'Installation failed, running diagnostics...'",
      "if [ $? -ne 0 ]; then sudo /tmp/diagnose.sh; fi"
    ]

    connection {
      type        = "ssh"
      user        = "ec2-user"
      private_key = file(var.private_key_path)
      host        = self.public_ip
      timeout     = "20m"
    }
  }
}

# Create Elastic IP
resource "aws_eip" "jfrog_eip" {
  instance = aws_instance.jfrog_instance.id
  domain   = "vpc"

  tags = {
    Name = "${var.project_name}-eip"
  }

  depends_on = [aws_internet_gateway.jfrog_igw]
}

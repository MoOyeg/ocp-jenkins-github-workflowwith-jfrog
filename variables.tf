# AWS Region
variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-west-2"
}

# Project name
variable "project_name" {
  description = "Name of the project"
  type        = string
  default     = "jfrog-artifactory"
}

# VPC CIDR
variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
  default     = "10.0.0.0/16"
}

# Public subnet CIDR
variable "public_subnet_cidr" {
  description = "CIDR block for public subnet"
  type        = string
  default     = "10.0.1.0/24"
}

# Instance type
variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.large"
}

# Root volume size
variable "root_volume_size" {
  description = "Size of root EBS volume in GB"
  type        = number
  default     = 50
}

# JFrog tar file path
variable "jfrog_tar_file_path" {
  description = "Local path to the JFrog Artifactory tar.gz file"
  type        = string
  validation {
    condition     = can(regex(".*\\.tar\\.gz$", var.jfrog_tar_file_path))
    error_message = "The jfrog_tar_file_path must point to a .tar.gz file."
  }
}

# Public key path
variable "public_key_path" {
  description = "Path to the public key file"
  type        = string
  default     = "~/.ssh/id_rsa.pub"
}

# Private key path
variable "private_key_path" {
  description = "Path to the private key file"
  type        = string
  default     = "~/.ssh/id_rsa"
}

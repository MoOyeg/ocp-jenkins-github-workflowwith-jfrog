# JFrog Artifactory on AWS EC2 with Terraform

This project provisions an AWS EC2 instance and automatically installs JFrog Artifactory OSS using a user-provided tar file.

## Architecture

- **VPC**: Custom VPC with public subnet
- **EC2 Instance**: Amazon Linux 2 with JFrog Artifactory
- **Security**: Security group with required ports (22, 8081, 8082, 80, 443)
- **Storage**: Encrypted EBS volume
- **Networking**: Elastic IP for static public IP

## Files Created

1. **`main.tf`** - Main Terraform configuration with VPC, EC2, and provisioning setup
2. **`variables.tf`** - All configurable variables
3. **`user_data.sh`** - Bootstrap script that installs JFrog from provided tar file
4. **`outputs.tf`** - Outputs including instance IPs and JFrog URLs
5. **`terraform.tfvars.example`** - Example configuration file
6. **`README.md`** - This documentation
7. **`.gitignore`** - Git ignore file for Terraform and sensitive files
8. **`deploy.sh`** - Automated deployment script with error checking
9. **`download-jfrog.sh`** - Helper script to download JFrog Artifactory

## Key Features

- **File Provisioning**: Copies user-provided JFrog tar file to EC2 instance
- **Security**: Encrypted EBS volumes, security groups, IAM roles
- **Scalability**: Configurable instance types and storage
- **Automation**: Complete hands-off installation via user data
- **Monitoring**: CloudWatch integration ready
- **Production-ready**: Systemd service, proper file permissions

## Prerequisites

1. **AWS CLI** configured with appropriate credentials
2. **Terraform** installed (version >= 1.0)
3. **SSH Key Pair** for EC2 access
4. **JFrog Artifactory tar.gz file** downloaded locally

### Download JFrog Artifactory

Download the JFrog Artifactory OSS tar.gz file from:
```bash
# Example download command
wget https://releases.jfrog.io/artifactory/artifactory-oss/org/artifactory/oss/jfrog-artifactory-oss/7.71.5/jfrog-artifactory-oss-7.71.5-linux.tar.gz
```

Or download from [JFrog Releases](https://releases.jfrog.io/ui/native/artifactory-oss/org/artifactory/oss/jfrog-artifactory-oss/) and place it in your project directory.

### Generate SSH Key Pair (if needed)

```bash
ssh-keygen -t rsa -b 4096 -f ~/.ssh/jfrog_key
```

## Quick Start

1. **Clone and navigate to the project**:
   ```bash
   cd ocp-jenkins-github-workflowwith-jfrog
   ```

2. **Download JFrog Artifactory** (if needed):
   ```bash
   # Option 1: Use the provided download script (recommended)
   ./download-jfrog.sh
   
   # Option 2: Manual download
   wget https://releases.jfrog.io/artifactory/artifactory-oss/org/artifactory/oss/jfrog-artifactory-oss/7.71.5/jfrog-artifactory-oss-7.71.5-linux.tar.gz
   ```

3. **Configure variables**:
   ```bash
   cp terraform.tfvars.example terraform.tfvars
   # Edit terraform.tfvars with your specific values
   # Make sure to set the correct path to your JFrog tar file
   ```

4. **Initialize Terraform**:
   ```bash
   terraform init
   ```

5. **Plan the deployment**:
   ```bash
   terraform plan
   ```

6. **Apply the configuration**:
   ```bash
   terraform apply
   ```

7. **Access JFrog Artifactory**:
   - URL will be displayed in the output
   - Default credentials: `admin/password`

## Configuration Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `aws_region` | AWS region | `us-west-2` |
| `project_name` | Project name prefix | `jfrog-artifactory` |
| `instance_type` | EC2 instance type | `t3.large` |
| `jfrog_tar_file_path` | Path to JFrog Artifactory tar.gz file | Required |
| `root_volume_size` | Root volume size (GB) | `50` |
| `public_key_path` | Path to SSH public key | `~/.ssh/id_rsa.pub` |
| `private_key_path` | Path to SSH private key | `~/.ssh/id_rsa` |

## Post-Installation

### Accessing Artifactory

After deployment, you can access JFrog Artifactory at:
- **Web UI**: `http://<public-ip>:8081/ui`
- **API**: `http://<public-ip>:8081/artifactory`

### Default Credentials
- **Username**: `admin`
- **Password**: `password`

**⚠️ Important**: Change the default password immediately after first login!

### SSH Access

```bash
ssh -i ~/.ssh/id_rsa ec2-user@<public-ip>
```

### Service Management

```bash
# Check service status
sudo systemctl status artifactory

# Stop/Start/Restart
sudo systemctl stop artifactory
sudo systemctl start artifactory
sudo systemctl restart artifactory

# View logs
sudo journalctl -u artifactory -f
```

## Helper Scripts

### Download Script Usage

```bash
# Download default version (7.71.5)
./download-jfrog.sh

# Download specific version
./download-jfrog.sh 7.68.14
```

### Deployment Script Usage

```bash
# Deploy infrastructure
./deploy.sh deploy

# Show deployment plan
./deploy.sh plan

# Destroy infrastructure
./deploy.sh destroy

# Show current outputs
./deploy.sh output
```

## Security Considerations

1. **Change default passwords** immediately
2. **Configure SSL/TLS** for production use
3. **Restrict security group** rules to your IP ranges
4. **Enable backup** for Artifactory data
5. **Configure monitoring** and alerting

## Customization

### Instance Size
For production workloads, consider larger instance types:
- `t3.xlarge` (4 vCPU, 16 GB RAM)
- `m5.large` (2 vCPU, 8 GB RAM)
- `m5.xlarge` (4 vCPU, 16 GB RAM)

### Storage
Increase `root_volume_size` for larger artifact storage needs.

### JFrog Configuration
Modify `/var/opt/jfrog/artifactory/etc/system.yaml` for advanced configuration.

## Cleanup

To destroy all resources:

```bash
terraform destroy
# or
./deploy.sh destroy
```

## Troubleshooting

### Quick Diagnostics
Run the diagnostic script on your instance:
```bash
# Use the built-in diagnostics
./deploy.sh diagnose

# SSH to the instance and run diagnostics
ssh -i ~/.ssh/id_rsa ec2-user@<public-ip> 'sudo /tmp/diagnose.sh'

# Or use the Terraform output command
terraform output diagnostic_command
```

**For detailed troubleshooting, see [TROUBLESHOOTING.md](TROUBLESHOOTING.md)**

### Installation Issues
1. Check installation logs:
   ```bash
   sudo cat /var/log/jfrog-install.log
   ```

2. Check cloud-init logs:
   ```bash
   sudo cat /var/log/cloud-init-output.log
   ```

3. Check Artifactory logs:
   ```bash
   sudo tail -f /var/opt/jfrog/artifactory/logs/artifactory.log
   ```

### File Provisioning Issues
1. Verify the tar file path in terraform.tfvars
2. Check SSH connectivity to the instance
3. Ensure the tar file exists and is readable

### Network Issues
1. Verify security group rules
2. Check route tables and internet gateway
3. Ensure Elastic IP is associated

### Service Issues
1. Check Java installation:
   ```bash
   java -version
   ```

2. Verify Artifactory installation:
   ```bash
   ls -la /opt/jfrog/artifactory/
   ```

3. Check if tar file was copied:
   ```bash
   ls -la /tmp/jfrog-artifactory.tar.gz
   ```

## Support

For JFrog Artifactory specific issues, refer to:
- [JFrog Documentation](https://www.jfrog.com/confluence/)
- [JFrog Support](https://jfrog.com/support/)

## License

This project is open source. JFrog Artifactory OSS is licensed under the Apache License 2.0.

### Generate SSH Key Pair (if needed)

```bash
ssh-keygen -t rsa -b 4096 -f ~/.ssh/jfrog_key
```

## Quick Start

1. **Clone and navigate to the project**:
   ```bash
   cd /root/repos/ocp-jenkins-github-workflowwith-jfrog
   ```

2. **Download JFrog Artifactory**:
   ```bash
   # Option 1: Use the provided download script (recommended)
   ./download-jfrog.sh
   
   # Option 2: Manual download
   wget https://releases.jfrog.io/artifactory/artifactory-oss/org/artifactory/oss/jfrog-artifactory-oss/7.71.5/jfrog-artifactory-oss-7.71.5-linux.tar.gz
   ```

3. **Configure variables**:
   ```bash
   cp terraform.tfvars.example terraform.tfvars
   # Edit terraform.tfvars with your specific values
   # Make sure to set the correct path to your JFrog tar file
   ```

3. **Initialize Terraform**:
   ```bash
   terraform init
   ```

4. **Plan the deployment**:
   ```bash
   terraform plan
   ```

5. **Apply the configuration**:
   ```bash
   terraform apply
   ```

6. **Access JFrog Artifactory**:
   - URL will be displayed in the output
   - Default credentials: `admin/password`

## Configuration Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `aws_region` | AWS region | `us-west-2` |
| `project_name` | Project name prefix | `jfrog-artifactory` |
| `instance_type` | EC2 instance type | `t3.large` |
| `jfrog_tar_file_path` | Path to JFrog Artifactory tar.gz file | Required |
| `root_volume_size` | Root volume size (GB) | `50` |
| `public_key_path` | Path to SSH public key | `~/.ssh/id_rsa.pub` |
| `private_key_path` | Path to SSH private key | `~/.ssh/id_rsa` |

## Post-Installation

### Accessing Artifactory

After deployment, you can access JFrog Artifactory at:
- **Web UI**: `http://<public-ip>:8081/ui`
- **API**: `http://<public-ip>:8081/artifactory`

### Default Credentials
- **Username**: `admin`
- **Password**: `password`

**⚠️ Important**: Change the default password immediately after first login!

### SSH Access

```bash
ssh -i ~/.ssh/id_rsa ec2-user@<public-ip>
```

### Service Management

```bash
# Check service status
sudo systemctl status artifactory

# Stop/Start/Restart
sudo systemctl stop artifactory
sudo systemctl start artifactory
sudo systemctl restart artifactory

# View logs
sudo journalctl -u artifactory -f
```

## Security Considerations

1. **Change default passwords** immediately
2. **Configure SSL/TLS** for production use
3. **Restrict security group** rules to your IP ranges
4. **Enable backup** for Artifactory data
5. **Configure monitoring** and alerting

## Customization

### Instance Size
For production workloads, consider larger instance types:
- `t3.xlarge` (4 vCPU, 16 GB RAM)
- `m5.large` (2 vCPU, 8 GB RAM)
- `m5.xlarge` (4 vCPU, 16 GB RAM)

### Storage
Increase `root_volume_size` for larger artifact storage needs.

### JFrog Configuration
Modify `/var/opt/jfrog/artifactory/etc/system.yaml` for advanced configuration.

## Cleanup

To destroy all resources:

```bash
terraform destroy
```

## Troubleshooting

### Installation Issues
1. Check user data script execution:
   ```bash
   sudo cat /var/log/cloud-init-output.log
   ```

2. Check Artifactory logs:
   ```bash
   sudo tail -f /var/opt/jfrog/artifactory/logs/artifactory.log
   ```

### Network Issues
1. Verify security group rules
2. Check route tables and internet gateway
3. Ensure Elastic IP is associated

### Service Issues
1. Check Java installation:
   ```bash
   java -version
   ```

2. Verify Artifactory installation:
   ```bash
   ls -la /opt/jfrog/artifactory/
   ```

## Support

For JFrog Artifactory specific issues, refer to:
- [JFrog Documentation](https://www.jfrog.com/confluence/)
- [JFrog Support](https://jfrog.com/support/)

## License

This project is open source. JFrog Artifactory OSS is licensed under the Apache License 2.0.

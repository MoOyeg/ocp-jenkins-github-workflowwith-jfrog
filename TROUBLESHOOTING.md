# File Provisioner Troubleshooting Guide

## Common File Provisioner Errors and Solutions

### 1. SSH Connection Failures

**Error**: `timeout - last error: dial tcp X.X.X.X:22: connect: connection refused`

**Solutions**:
- Check security group allows SSH (port 22) from your IP
- Verify the instance is fully booted (wait 2-3 minutes)
- Ensure the correct private key path in terraform.tfvars
- Check private key permissions: `chmod 600 ~/.ssh/id_rsa`

### 2. Authentication Failures

**Error**: `ssh: handshake failed: ssh: unable to authenticate`

**Solutions**:
- Verify the correct SSH key pair is specified
- Check if the public key matches the private key
- Ensure the key pair was created properly in AWS
- Try connecting manually: `ssh -i ~/.ssh/id_rsa ec2-user@<ip>`

### 3. File Not Found Errors

**Error**: `file provisioner error: file not found`

**Solutions**:
- Check the JFrog tar file path in terraform.tfvars
- Verify the tar file exists: `ls -la path/to/jfrog-file.tar.gz`
- Ensure the file is a valid gzip archive: `file path/to/jfrog-file.tar.gz`
- Download the file if missing: `./download-jfrog.sh`

### 4. Permission Denied Errors

**Error**: `scp: permission denied`

**Solutions**:
- Check private key permissions: `chmod 600 ~/.ssh/id_rsa`
- Verify you're using the correct username (ec2-user for Amazon Linux)
- Ensure the destination directory exists and is writable

### 5. Timeout Errors

**Error**: `timeout waiting for connection`

**Solutions**:
- Increase timeout in connection block
- Check network connectivity to the instance
- Verify the instance is in a public subnet with internet gateway
- Check if VPC/subnet configuration is correct

## Quick Diagnostic Steps

1. **Run the built-in diagnostics**:
   ```bash
   ./deploy.sh diagnose
   ```

2. **Check if the instance is accessible**:
   ```bash
   # Get the instance IP
   terraform output instance_public_ip
   
   # Try to SSH manually
   ssh -i ~/.ssh/id_rsa ec2-user@<instance-ip>
   ```

3. **Verify file paths**:
   ```bash
   # Check if JFrog tar file exists
   ls -la $(grep jfrog_tar_file_path terraform.tfvars | cut -d'"' -f2)
   
   # Check SSH key
   ls -la $(grep private_key_path terraform.tfvars | cut -d'"' -f2)
   ```

4. **Check Terraform state**:
   ```bash
   terraform show | grep -A 10 "aws_instance.jfrog_instance"
   ```

## Manual Recovery Steps

If provisioners fail but the instance is created:

1. **SSH to the instance manually**:
   ```bash
   ssh -i ~/.ssh/id_rsa ec2-user@<instance-ip>
   ```

2. **Copy the JFrog file manually**:
   ```bash
   scp -i ~/.ssh/id_rsa /path/to/jfrog-artifactory.tar.gz ec2-user@<instance-ip>:/tmp/
   ```

3. **Copy and run the installation script**:
   ```bash
   scp -i ~/.ssh/id_rsa user_data.sh ec2-user@<instance-ip>:/tmp/
   ssh -i ~/.ssh/id_rsa ec2-user@<instance-ip> 'chmod +x /tmp/user_data.sh && sudo /tmp/user_data.sh'
   ```

## Prevention Tips

1. **Test SSH connectivity first**:
   ```bash
   # After terraform apply, test SSH before provisioners run
   ssh -i ~/.ssh/id_rsa -o ConnectTimeout=10 ec2-user@<instance-ip> echo "OK"
   ```

2. **Use absolute paths** in terraform.tfvars:
   ```hcl
   jfrog_tar_file_path = "/full/path/to/jfrog-artifactory.tar.gz"
   private_key_path = "/home/user/.ssh/id_rsa"
   ```

3. **Validate files before deployment**:
   ```bash
   # Check file exists and is valid
   file /path/to/jfrog-artifactory.tar.gz
   
   # Check key permissions
   ls -l ~/.ssh/id_rsa
   ```

4. **Use the deploy script validation**:
   ```bash
   ./deploy.sh plan  # This will validate files before creating resources
   ```

## Emergency Recovery

If everything fails and you need to start over:

```bash
# Destroy the failed deployment
terraform destroy

# Check what went wrong
./deploy.sh diagnose

# Fix the issues and try again
./deploy.sh deploy
```

#!/bin/bash

# Deployment script for JFrog Artifactory on AWS EC2
# This script automates the Terraform deployment process

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Functions
print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check prerequisites
check_prerequisites() {
    print_status "Checking prerequisites..."
    
    # Check if terraform is installed
    if ! command -v terraform &> /dev/null; then
        print_error "Terraform is not installed. Please install Terraform first."
        exit 1
    fi
    
    # Check if aws cli is installed
    if ! command -v aws &> /dev/null; then
        print_error "AWS CLI is not installed. Please install AWS CLI first."
        exit 1
    fi
    
    # Check AWS credentials
    if ! aws sts get-caller-identity &> /dev/null; then
        print_error "AWS credentials not configured. Please run 'aws configure' first."
        exit 1
    fi
    
    print_success "Prerequisites check passed"
}

# Initialize Terraform
init_terraform() {
    print_status "Initializing Terraform..."
    terraform init
    print_success "Terraform initialized"
}

# Validate Terraform configuration
validate_terraform() {
    print_status "Validating Terraform configuration..."
    terraform validate
    print_success "Terraform configuration is valid"
}

# Plan Terraform deployment
plan_terraform() {
    print_status "Planning Terraform deployment..."
    terraform plan -out=tfplan
    print_success "Terraform plan completed"
}

# Apply Terraform configuration
apply_terraform() {
    print_status "Applying Terraform configuration..."
    
    # Apply with detailed logging
    if terraform apply tfplan; then
        print_success "Terraform apply completed"
    else
        print_error "Terraform apply failed!"
        print_status "Running diagnostics..."
        
        # Check if instance exists but provisioners failed
        if terraform show | grep -q "aws_instance.jfrog_instance"; then
            print_warning "Instance was created but provisioners may have failed"
            print_status "You can check the instance manually or destroy and retry"
            
            # Get instance IP if available
            INSTANCE_IP=$(terraform output -raw instance_public_ip 2>/dev/null || echo "unknown")
            if [ "$INSTANCE_IP" != "unknown" ]; then
                print_status "Instance IP: $INSTANCE_IP"
                print_status "You can SSH manually: ssh -i ~/.ssh/id_rsa ec2-user@$INSTANCE_IP"
            fi
        fi
        
        exit 1
    fi
}

# Diagnostic function for troubleshooting
run_diagnostics() {
    print_status "Running deployment diagnostics..."
    
    # Check Terraform state
    if [ -f "terraform.tfstate" ]; then
        print_status "Terraform state file exists"
        
        # Check if instance exists
        if terraform show | grep -q "aws_instance.jfrog_instance"; then
            print_success "EC2 instance found in state"
            
            # Try to get instance IP
            INSTANCE_IP=$(terraform output -raw instance_public_ip 2>/dev/null)
            if [ $? -eq 0 ] && [ ! -z "$INSTANCE_IP" ]; then
                print_success "Instance IP: $INSTANCE_IP"
                
                # Test SSH connectivity
                print_status "Testing SSH connectivity..."
                PRIVATE_KEY_PATH=$(grep "private_key_path" terraform.tfvars | cut -d'"' -f2 2>/dev/null || echo "~/.ssh/id_rsa")
                
                if ssh -i "$PRIVATE_KEY_PATH" -o ConnectTimeout=10 -o StrictHostKeyChecking=no ec2-user@"$INSTANCE_IP" echo "SSH OK" 2>/dev/null; then
                    print_success "SSH connectivity OK"
                    
                    # Run remote diagnostics if available
                    print_status "Running remote diagnostics..."
                    ssh -i "$PRIVATE_KEY_PATH" -o ConnectTimeout=10 -o StrictHostKeyChecking=no ec2-user@"$INSTANCE_IP" 'sudo /tmp/diagnose.sh 2>/dev/null || echo "Diagnostic script not found"'
                else
                    print_warning "SSH connectivity failed"
                    print_status "This could indicate:"
                    echo "  - Security group rules blocking SSH"
                    echo "  - Instance not fully booted"
                    echo "  - Wrong SSH key"
                    echo "  - Network connectivity issues"
                fi
            else
                print_warning "Could not retrieve instance IP"
            fi
        else
            print_warning "No EC2 instance found in Terraform state"
        fi
    else
        print_warning "No Terraform state file found"
    fi
    
    # Check for common file issues
    print_status "Checking configuration files..."
    
    if [ -f "terraform.tfvars" ]; then
        JFROG_TAR_PATH=$(grep "jfrog_tar_file_path" terraform.tfvars | cut -d'"' -f2 2>/dev/null)
        if [ -f "$JFROG_TAR_PATH" ]; then
            print_success "JFrog tar file exists: $JFROG_TAR_PATH"
            ls -lh "$JFROG_TAR_PATH"
        else
            print_error "JFrog tar file missing: $JFROG_TAR_PATH"
        fi
        
        PRIVATE_KEY_PATH=$(grep "private_key_path" terraform.tfvars | cut -d'"' -f2 2>/dev/null)
        if [ -f "$PRIVATE_KEY_PATH" ]; then
            print_success "Private key exists: $PRIVATE_KEY_PATH"
            ls -l "$PRIVATE_KEY_PATH"
        else
            print_error "Private key missing: $PRIVATE_KEY_PATH"
        fi
    fi
}

# Show outputs
show_outputs() {
    print_status "Deployment outputs:"
    terraform output
    
    echo ""
    print_success "JFrog Artifactory deployment completed!"
    echo ""
    print_warning "Please note:"
    echo "1. It may take 5-10 minutes for JFrog Artifactory to fully start"
    echo "2. Default credentials are admin/password - change them immediately!"
    echo "3. Access the web interface at the URL shown above"
}

# Main deployment function
deploy() {
    print_status "Starting JFrog Artifactory deployment..."
    
    check_prerequisites
    
    # Check if terraform.tfvars exists
    if [ ! -f "terraform.tfvars" ]; then
        print_warning "terraform.tfvars not found. Creating from example..."
        cp terraform.tfvars.example terraform.tfvars
        print_warning "Please edit terraform.tfvars with your specific values before continuing."
        print_warning "Make sure to set the correct path to your JFrog Artifactory tar.gz file!"
        read -p "Press Enter to continue after editing terraform.tfvars..."
    fi
    
    # Check if JFrog tar file exists
    if [ -f "terraform.tfvars" ]; then
        JFROG_TAR_PATH=$(grep "jfrog_tar_file_path" terraform.tfvars | cut -d'"' -f2)
        if [ ! -z "$JFROG_TAR_PATH" ] && [ ! -f "$JFROG_TAR_PATH" ]; then
            print_error "JFrog tar file not found at: $JFROG_TAR_PATH"
            print_error "Please download the JFrog Artifactory tar.gz file and update the path in terraform.tfvars"
            print_error "You can use: ./download-jfrog.sh to download the file"
            exit 1
        fi
        
        # Validate tar file
        if [ ! -z "$JFROG_TAR_PATH" ] && [ -f "$JFROG_TAR_PATH" ]; then
            print_status "Validating JFrog tar file..."
            if file "$JFROG_TAR_PATH" | grep -q "gzip compressed"; then
                print_success "JFrog tar file validation passed: $JFROG_TAR_PATH"
                ls -lh "$JFROG_TAR_PATH"
            else
                print_error "Invalid tar file format: $JFROG_TAR_PATH"
                print_error "Expected: gzip compressed tar archive"
                print_error "Found: $(file "$JFROG_TAR_PATH")"
                exit 1
            fi
        fi
    fi
    
    # Check SSH key files
    if [ -f "terraform.tfvars" ]; then
        PRIVATE_KEY_PATH=$(grep "private_key_path" terraform.tfvars | cut -d'"' -f2)
        PUBLIC_KEY_PATH=$(grep "public_key_path" terraform.tfvars | cut -d'"' -f2)
        
        if [ ! -z "$PRIVATE_KEY_PATH" ] && [ ! -f "$PRIVATE_KEY_PATH" ]; then
            print_error "Private key file not found at: $PRIVATE_KEY_PATH"
            print_error "Please check your SSH key path in terraform.tfvars"
            exit 1
        fi
        
        if [ ! -z "$PUBLIC_KEY_PATH" ] && [ ! -f "$PUBLIC_KEY_PATH" ]; then
            print_error "Public key file not found at: $PUBLIC_KEY_PATH"
            print_error "Please check your SSH key path in terraform.tfvars"
            exit 1
        fi
        
        if [ ! -z "$PRIVATE_KEY_PATH" ] && [ -f "$PRIVATE_KEY_PATH" ]; then
            # Check key permissions
            KEY_PERMS=$(stat -c "%a" "$PRIVATE_KEY_PATH")
            if [ "$KEY_PERMS" != "600" ]; then
                print_warning "Private key permissions are $KEY_PERMS, should be 600"
                print_status "Fixing private key permissions..."
                chmod 600 "$PRIVATE_KEY_PATH"
                print_success "Private key permissions fixed"
            fi
        fi
    fi
    
    init_terraform
    validate_terraform
    plan_terraform
    
    # Confirm before applying
    echo ""
    print_warning "This will create AWS resources that may incur costs."
    read -p "Do you want to continue? (y/N): " confirm
    if [[ $confirm != [yY] ]]; then
        print_status "Deployment cancelled."
        exit 0
    fi
    
    apply_terraform
    show_outputs
}

# Destroy function
destroy() {
    print_warning "This will destroy all AWS resources created by this Terraform configuration."
    read -p "Are you sure you want to continue? (y/N): " confirm
    if [[ $confirm != [yY] ]]; then
        print_status "Destroy cancelled."
        exit 0
    fi
    
    print_status "Destroying infrastructure..."
    terraform destroy -auto-approve
    print_success "Infrastructure destroyed"
}

# Help function
show_help() {
    echo "Usage: $0 [COMMAND]"
    echo ""
    echo "Commands:"
    echo "  deploy      Deploy JFrog Artifactory infrastructure"
    echo "  destroy     Destroy JFrog Artifactory infrastructure"
    echo "  plan        Show Terraform plan without applying"
    echo "  output      Show current deployment outputs"
    echo "  diagnose    Run diagnostics on current deployment"
    echo "  help        Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0 deploy      # Deploy infrastructure"
    echo "  $0 destroy     # Destroy infrastructure"
    echo "  $0 plan        # Show deployment plan"
    echo "  $0 diagnose    # Run diagnostics"
}

# Main script logic
case "${1:-deploy}" in
    deploy)
        deploy
        ;;
    destroy)
        destroy
        ;;
    plan)
        check_prerequisites
        init_terraform
        validate_terraform
        terraform plan
        ;;
    output)
        terraform output
        ;;
    diagnose)
        run_diagnostics
        ;;
    help|--help|-h)
        show_help
        ;;
    *)
        print_error "Unknown command: $1"
        show_help
        exit 1
        ;;
esac

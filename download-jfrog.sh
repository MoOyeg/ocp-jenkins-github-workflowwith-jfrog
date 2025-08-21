#!/bin/bash

# JFrog Artifactory Download Script
# This script helps download JFrog Artifactory OSS for use with the Terraform deployment

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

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

# Default version
DEFAULT_VERSION="7.117.14"
VERSION=${1:-$DEFAULT_VERSION}


# Download URL
BASE_URL="https://releases.jfrog.io/artifactory/bintray-artifactory/org/artifactory/jcr/jfrog-artifactory-jcr"
DOWNLOAD_URL="${BASE_URL}/${VERSION}/jfrog-artifactory-jcr-${VERSION}-linux.tar.gz"
#DOWNLOAD_URL="${BASE_URL}/${VERSION}/jfrog-artifactory-oss-${VERSION}-linux.tar.gz"
FILENAME="jfrog-artifactory-oss-${VERSION}-linux.tar.gz"

print_status "JFrog Artifactory OSS Download Script"
echo "Version: ${VERSION}"
echo "Download URL: ${DOWNLOAD_URL}"
echo "Output file: ${FILENAME}"
echo ""

# Check if file already exists
if [ -f "${FILENAME}" ]; then
    print_warning "File ${FILENAME} already exists!"
    read -p "Do you want to overwrite it? (y/N): " confirm
    if [[ $confirm != [yY] ]]; then
        print_status "Download cancelled."
        exit 0
    fi
fi

# Download the file
print_status "Downloading JFrog Artifactory OSS ${VERSION}..."
if wget -O "${FILENAME}" "${DOWNLOAD_URL}"; then
    print_success "Download completed successfully!"
    
    # Verify the file
    if [ -f "${FILENAME}" ]; then
        FILE_SIZE=$(ls -lh "${FILENAME}" | awk '{print $5}')
        print_status "File size: ${FILE_SIZE}"
        
        # Update terraform.tfvars if it exists
        if [ -f "terraform.tfvars" ]; then
            print_status "Updating terraform.tfvars with the downloaded file path..."
            # Create a backup
            cp terraform.tfvars terraform.tfvars.backup
            
            # Update the file path
            sed -i "s|jfrog_tar_file_path = \".*\"|jfrog_tar_file_path = \"./${FILENAME}\"|" terraform.tfvars
            print_success "Updated terraform.tfvars with file path: ./${FILENAME}"
        else
            print_warning "terraform.tfvars not found. Remember to set jfrog_tar_file_path = \"./${FILENAME}\" in your terraform.tfvars file."
        fi
        
        print_success "JFrog Artifactory OSS ${VERSION} is ready for deployment!"
        echo ""
        print_status "Next steps:"
        echo "1. Review and update terraform.tfvars with your settings"
        echo "2. Run './deploy.sh deploy' to start the deployment"
    else
        print_error "Downloaded file verification failed!"
        exit 1
    fi
else
    print_error "Download failed!"
    print_error "Please check the version number and try again."
    print_error "Available versions can be found at: https://releases.jfrog.io/ui/native/artifactory-oss/org/artifactory/oss/jfrog-artifactory-oss/"
    exit 1
fi

# Show help for different versions
echo ""
print_status "To download a different version, run:"
echo "./download-jfrog.sh <version>"
echo "Example: ./download-jfrog.sh 7.68.14"

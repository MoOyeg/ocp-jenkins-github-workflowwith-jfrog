#!/bin/bash
set -e

# Logging function
log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a /var/log/jfrog-install.log
}

log "Starting JFrog Artifactory installation script"

# Update system
log "Updating system packages..."
yum update -y

# Install required packages
log "Installing required packages..."
yum install -y wget curl unzip java-11-amazon-corretto-headless

# Set JAVA_HOME
log "Setting JAVA_HOME..."
echo 'export JAVA_HOME=/usr/lib/jvm/java-11-amazon-corretto' >> /etc/environment
export JAVA_HOME=/usr/lib/jvm/java-11-amazon-corretto

log "Java version: $(java -version 2>&1 | head -n 1)"

# Create jfrog user
log "Creating jfrog user..."
useradd -m -s /bin/bash jfrog

# Create directories
log "Creating JFrog directories..."
mkdir -p /opt/jfrog/artifactory
mkdir -p /var/opt/jfrog/artifactory
chown -R jfrog:jfrog /opt/jfrog
chown -R jfrog:jfrog /var/opt/jfrog

# Create a marker file to indicate user_data started
log "Creating startup marker..."
touch /tmp/user_data_started

# Wait for the tar file to be copied (file provisioner will handle this)
log "Waiting for JFrog Artifactory tar file to be available..."
JFROG_TAR_FILE="/tmp/jfrog-artifactory.tar.gz"
timeout=600  # 10 minutes timeout
elapsed=0

while [ ! -f "$JFROG_TAR_FILE" ] && [ $elapsed -lt $timeout ]; do
    log "Waiting for JFrog tar file... ($elapsed/$timeout seconds)"
    sleep 10
    elapsed=$((elapsed + 10))
done

if [ ! -f "$JFROG_TAR_FILE" ]; then
    log "ERROR: JFrog Artifactory tar file not found at $JFROG_TAR_FILE after $timeout seconds"
    log "Please ensure the tar file is provided via Terraform file provisioner"
    
    # List files in /tmp for debugging
    log "Contents of /tmp directory:"
    ls -la /tmp/ | tee -a /var/log/jfrog-install.log
    
    exit 1
fi

log "Found JFrog Artifactory tar file: $(ls -lh $JFROG_TAR_FILE)"

# Install JFrog Artifactory from provided tar file
cd /tmp

log "Extracting JFrog Artifactory..."
tar -xzf "$JFROG_TAR_FILE"

# Check extraction results
log "Checking extracted contents..."
ls -la | tee -a /var/log/jfrog-install.log

# Move files to installation directory

log "Moving files to installation directory..."
if [ -d "artifactory-jcr-"* ]; then
    # Move the app directory to /opt/jfrog/artifactory, ensuring correct structure
    mv artifactory-jcr-*/app /opt/jfrog/artifactory/
    log "App directory moved successfully"
else
    log "ERROR: No artifactory-jcr-* directory found after extraction"
    log "Available directories:"
    ls -la | grep "^d" | tee -a /var/log/jfrog-install.log
    exit 1
fi

chown -R jfrog:jfrog /opt/jfrog/artifactory
log "Set ownership of JFrog files to jfrog user"

# Create systemd service file
log "Creating systemd service file..."
cat > /etc/systemd/system/artifactory.service << 'EOF'
[Unit]
Description=JFrog Artifactory
After=network.target

[Service]
Type=forking
User=jfrog
Group=jfrog
Environment=JAVA_HOME=/usr/lib/jvm/java-11-amazon-corretto
Environment=ARTIFACTORY_HOME=/opt/jfrog/artifactory
Environment=ARTIFACTORY_DATA=/var/opt/jfrog/artifactory
ExecStart=/opt/jfrog/artifactory/app/bin/artifactory.sh start
ExecStop=/opt/jfrog/artifactory/app/bin/artifactory.sh stop
Restart=always
RestartSec=10
LimitNOFILE=32000

[Install]
WantedBy=multi-user.target
EOF

# Set proper permissions
chmod 644 /etc/systemd/system/artifactory.service
log "Set systemd service file permissions"

# Configure Artifactory
log "Creating Artifactory configuration..."
mkdir -p /var/opt/jfrog/artifactory/etc
cat > /var/opt/jfrog/artifactory/etc/system.yaml << 'EOF'
configVersion: 1
shared:
  extraJavaOpts: "-Xms2g -Xmx4g"
  database:
    type: derby
    driver: org.apache.derby.jdbc.EmbeddedDriver
    url: "jdbc:derby:$${shared.node.haDataDir}/derby/artifactory;create=true"
  security:
    accessClientServerCertificatesChain: false
    accessClientServerCertificatesChainPath: ""
EOF

chown -R jfrog:jfrog /var/opt/jfrog/artifactory
log "Set ownership of Artifactory data directory"

# Create log directory
log "Creating log directory..."
mkdir -p /var/opt/jfrog/artifactory/logs
chown -R jfrog:jfrog /var/opt/jfrog/artifactory/logs
log "Created and set ownership of log directory"

# Set environment variables
log "Setting environment variables..."
echo 'ARTIFACTORY_HOME=/opt/jfrog/artifactory' >> /etc/environment
echo 'ARTIFACTORY_DATA=/var/opt/jfrog/artifactory' >> /etc/environment
log "Environment variables set"

# Enable and start services
log "Enabling and starting Artifactory service..."
systemctl daemon-reload
systemctl enable artifactory
log "Artifactory service enabled"

# Check if Artifactory binary exists before starting
if [ ! -f "/opt/jfrog/artifactory/app/bin/artifactory.sh" ]; then
    log "ERROR: Artifactory binary not found at /opt/jfrog/artifactory/app/bin/artifactory.sh"
    log "Contents of /opt/jfrog/artifactory:"
    find /opt/jfrog/artifactory -type f -name "artifactory*" | tee -a /var/log/jfrog-install.log
    exit 1
fi

log "Starting Artifactory service..."
systemctl start artifactory

# Check service status
sleep 5
if systemctl is-active --quiet artifactory; then
    log "Artifactory service started successfully"
else
    log "ERROR: Artifactory service failed to start"
    log "Service status:"
    systemctl status artifactory | tee -a /var/log/jfrog-install.log
    log "Service logs:"
    journalctl -u artifactory --no-pager -n 50 | tee -a /var/log/jfrog-install.log
    exit 1
fi

# Configure firewall (if firewalld is running)
log "Configuring firewall if needed..."
if systemctl is-active --quiet firewalld; then
    firewall-cmd --permanent --add-port=8081/tcp
    firewall-cmd --permanent --add-port=8082/tcp
    firewall-cmd --reload
    log "Firewall configured for JFrog ports"
else
    log "Firewalld not running, skipping firewall configuration"
fi

# Wait for Artifactory to start
log "Waiting for Artifactory to start..."
sleep 60

# Check if Artifactory is running
log "Checking if Artifactory is responding..."
max_attempts=30
attempt=0

until curl -f http://localhost:8081/artifactory/api/system/ping; do
    attempt=$((attempt + 1))
    if [ $attempt -ge $max_attempts ]; then
        log "ERROR: Artifactory failed to respond after $max_attempts attempts"
        log "Final service status:"
        systemctl status artifactory | tee -a /var/log/jfrog-install.log
        log "Recent logs:"
        journalctl -u artifactory --no-pager -n 100 | tee -a /var/log/jfrog-install.log
        exit 1
    fi
    log "Waiting for Artifactory to be ready... (attempt $attempt/$max_attempts)"
    sleep 10
done

log "Artifactory is responding to health checks!"

# Get public IP
PUBLIC_IP=$(curl -s http://169.254.169.254/latest/meta-data/public-ipv4)

log "JFrog Artifactory installation completed successfully!"
log "Access Artifactory at: http://$PUBLIC_IP:8081/artifactory"
log "Web UI at: http://$PUBLIC_IP:8081/ui"
log "Default credentials: admin/password"

# Final log entry
log "$(date): JFrog Artifactory installation completed successfully"

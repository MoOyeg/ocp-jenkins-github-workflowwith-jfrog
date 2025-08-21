#!/bin/bash

# JFrog Artifactory Diagnostic Script
# This script helps diagnose installation issues

echo "=== JFrog Artifactory Diagnostic Script ==="
echo "Timestamp: $(date)"
echo ""

# Check if tar file exists
echo "=== Checking for JFrog tar file ==="
if [ -f "/tmp/jfrog-artifactory.tar.gz" ]; then
    echo "✓ JFrog tar file found"
    ls -lh /tmp/jfrog-artifactory.tar.gz
    echo "File type: $(file /tmp/jfrog-artifactory.tar.gz)"
else
    echo "✗ JFrog tar file NOT found at /tmp/jfrog-artifactory.tar.gz"
    echo "Contents of /tmp:"
    ls -la /tmp/
fi
echo ""

# Check Java installation
echo "=== Checking Java installation ==="
if command -v java &> /dev/null; then
    echo "✓ Java found"
    java -version
    echo "JAVA_HOME: $JAVA_HOME"
else
    echo "✗ Java NOT found"
fi
echo ""

# Check jfrog user
echo "=== Checking jfrog user ==="
if id "jfrog" &>/dev/null; then
    echo "✓ jfrog user exists"
    id jfrog
else
    echo "✗ jfrog user does NOT exist"
fi
echo ""

# Check directories
echo "=== Checking JFrog directories ==="
for dir in "/opt/jfrog/artifactory" "/var/opt/jfrog/artifactory"; do
    if [ -d "$dir" ]; then
        echo "✓ Directory exists: $dir"
        ls -la "$dir" | head -5
    else
        echo "✗ Directory missing: $dir"
    fi
done
echo ""

# Check installation files
echo "=== Checking Artifactory installation ==="
if [ -f "/opt/jfrog/artifactory/app/bin/artifactory.sh" ]; then
    echo "✓ Artifactory binary found"
    ls -la /opt/jfrog/artifactory/app/bin/artifactory.sh
else
    echo "✗ Artifactory binary NOT found"
    echo "Contents of /opt/jfrog/artifactory:"
    find /opt/jfrog/artifactory -type f 2>/dev/null | head -10
fi
echo ""

# Check systemd service
echo "=== Checking Artifactory service ==="
if [ -f "/etc/systemd/system/artifactory.service" ]; then
    echo "✓ Systemd service file exists"
    systemctl status artifactory --no-pager
else
    echo "✗ Systemd service file missing"
fi
echo ""

# Check if service is running
echo "=== Checking if Artifactory is running ==="
if systemctl is-active --quiet artifactory; then
    echo "✓ Artifactory service is active"
    echo "Attempting to ping Artifactory API..."
    if curl -f http://localhost:8081/artifactory/api/system/ping 2>/dev/null; then
        echo "✓ Artifactory API is responding"
    else
        echo "✗ Artifactory API is NOT responding"
    fi
else
    echo "✗ Artifactory service is NOT active"
    echo "Recent service logs:"
    journalctl -u artifactory --no-pager -n 20 2>/dev/null
fi
echo ""

# Check ports
echo "=== Checking network ports ==="
if command -v netstat &> /dev/null; then
    echo "Listening ports:"
    netstat -tlnp | grep -E ':808[12]'
else
    echo "netstat not available, checking with ss:"
    ss -tlnp | grep -E ':808[12]' 2>/dev/null || echo "No JFrog ports listening"
fi
echo ""

# Check installation logs
echo "=== Checking installation logs ==="
if [ -f "/var/log/jfrog-install.log" ]; then
    echo "✓ Installation log found"
    echo "Last 20 lines of installation log:"
    tail -20 /var/log/jfrog-install.log
else
    echo "✗ Installation log NOT found"
fi
echo ""

# Check cloud-init logs
echo "=== Checking cloud-init logs ==="
if [ -f "/var/log/cloud-init-output.log" ]; then
    echo "✓ Cloud-init log found"
    echo "Last 10 lines of cloud-init log:"
    tail -10 /var/log/cloud-init-output.log
else
    echo "✗ Cloud-init log NOT found"
fi
echo ""

# Check system resources
echo "=== System Resources ==="
echo "Memory usage:"
free -h
echo ""
echo "Disk usage:"
df -h
echo ""

echo "=== Diagnostic complete ==="

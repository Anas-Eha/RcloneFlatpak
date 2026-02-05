#!/bin/bash

# Rclone WebDAV Mount Wrapper Script for RetroDeck
# Hardcoded configuration for testing purposes

set -e

echo "=========================================="
echo "[DEBUG] Starting mount-webdav.sh wrapper"
echo "[DEBUG] Timestamp: $(date '+%Y-%m-%d %H:%M:%S')"
echo "=========================================="

# Hardcoded mount path
MOUNT_POINT="/home/docker/retrodeck/roms/gba"

# Hardcoded WebDAV remote name (as defined in rclone.conf)
REMOTE_NAME="webdav-remote"

echo "[DEBUG] Configuration:"
echo "[DEBUG]   MOUNT_POINT: $MOUNT_POINT"
echo "[DEBUG]   REMOTE_NAME: $REMOTE_NAME"
echo "[DEBUG]   WebDAV URL: http://10.10.50.50:9058"
echo "[DEBUG]   Config file: /app/etc/rclone.conf"

# Check if running inside Flatpak
echo "[DEBUG] Checking environment..."
if [ -n "$FLATPAK_ID" ]; then
    echo "[DEBUG]   Running inside Flatpak: $FLATPAK_ID"
else
    echo "[DEBUG]   NOT running inside Flatpak (direct execution)"
fi

# Check current user
echo "[DEBUG]   Current user: $(whoami 2>/dev/null || echo 'unknown')"
echo "[DEBUG]   UID: $(id -u 2>/dev/null || echo 'unknown')"
echo "[DEBUG]   GID: $(id -g 2>/dev/null || echo 'unknown')"

# Check if rclone is available
echo "[DEBUG] Checking rclone binary..."
if command -v rclone &> /dev/null; then
    RCLONE_PATH=$(command -v rclone)
    echo "[DEBUG]   rclone found at: $RCLONE_PATH"
    echo "[DEBUG]   rclone version: $(rclone version 2>/dev/null | head -1 || echo 'unable to get version')"
else
    echo "[ERROR] rclone not found in PATH!"
    echo "[DEBUG]   PATH: $PATH"
    exit 1
fi

# Check if fusermount is available
echo "[DEBUG] Checking fusermount..."
if command -v fusermount &> /dev/null; then
    echo "[DEBUG]   fusermount found at: $(command -v fusermount)"
else
    echo "[WARNING] fusermount not found in default PATH!"
    echo "[DEBUG]   PATH: $PATH"
    echo "[DEBUG]   Searching for fusermount in host locations..."
    
    # In Flatpak, host OS is at /run/host
    for loc in /run/host/usr/bin/fusermount /run/host/bin/fusermount /usr/bin/fusermount /bin/fusermount; do
        if [ -x "$loc" ]; then
            echo "[DEBUG]   Found fusermount at: $loc"
            # Create symlink in /app/bin
            ln -sf "$loc" /app/bin/fusermount 2>/dev/null || echo "[WARNING] Could not create symlink"
            export PATH="/app/bin:$PATH"
            echo "[DEBUG]   Updated PATH: $PATH"
            break
        fi
    done
    
    # Final check
    if command -v fusermount &> /dev/null; then
        echo "[DEBUG]   fusermount now available: $(command -v fusermount)"
    else
        echo "[ERROR] fusermount is required but cannot be found!"
        echo "[ERROR] Please ensure fuse3 is installed on the host system:"
        echo "[ERROR]   sudo apt install fuse3  # Debian/Ubuntu"
        exit 1
    fi
fi

# Also check for mount/umount commands
echo "[DEBUG] Checking mount/umount utilities..."
for cmd in mount umount; do
    if command -v $cmd &> /dev/null; then
        echo "[DEBUG]   $cmd found at: $(command -v $cmd)"
    else
        echo "[WARNING] $cmd not found, will try host locations..."
        # Try to find in host
        for loc in /run/host/usr/bin/$cmd /run/host/bin/$cmd /usr/bin/$cmd /bin/$cmd; do
            if [ -x "$loc" ]; then
                echo "[DEBUG]   Found $cmd at: $loc"
                ln -sf "$loc" /app/bin/$cmd 2>/dev/null || true
                break
            fi
        done
    fi
done

# Check if config file exists
echo "[DEBUG] Checking rclone configuration..."
if [ -f "/app/etc/rclone.conf" ]; then
    echo "[DEBUG]   Config file exists: /app/etc/rclone.conf"
    echo "[DEBUG]   Config file contents (without passwords):"
    grep -v "^pass" /app/etc/rclone.conf 2>/dev/null | sed 's/^/[DEBUG]     /' || echo "[DEBUG]     (unable to read config)"
else
    echo "[ERROR] Config file NOT found: /app/etc/rclone.conf"
    echo "[DEBUG]   Listing /app/etc/:"
    ls -la /app/etc/ 2>/dev/null | sed 's/^/[DEBUG]     /' || echo "[DEBUG]     (directory not accessible)"
    exit 1
fi

# Create mount point if it doesn't exist
echo "[DEBUG] Checking mount point..."
if [ ! -d "$MOUNT_POINT" ]; then
    echo "[DEBUG]   Mount point does not exist. Creating: $MOUNT_POINT"
    mkdir -p "$MOUNT_POINT" 2>&1 | sed 's/^/[DEBUG]     /'
    if [ $? -eq 0 ]; then
        echo "[DEBUG]   Mount point created successfully"
    else
        echo "[ERROR] Failed to create mount point!"
        exit 1
    fi
else
    echo "[DEBUG]   Mount point already exists: $MOUNT_POINT"
fi

# Check mount point permissions
echo "[DEBUG]   Mount point permissions:"
ls -ld "$MOUNT_POINT" 2>/dev/null | sed 's/^/[DEBUG]     /' || echo "[DEBUG]     (unable to stat)"

# Check if already mounted
echo "[DEBUG] Checking if already mounted..."
if mountpoint -q "$MOUNT_POINT" 2>/dev/null; then
    echo "[WARNING] $MOUNT_POINT is already mounted!"
    echo "[DEBUG]   Current mounts at this point:"
    mount | grep "$MOUNT_POINT" | sed 's/^/[DEBUG]     /'
    echo "[DEBUG]   Attempting to unmount first..."
    fusermount -u "$MOUNT_POINT" 2>&1 | sed 's/^/[DEBUG]     /'
    if [ $? -eq 0 ]; then
        echo "[DEBUG]   Unmount successful"
    else
        echo "[ERROR] Failed to unmount existing mount!"
        exit 1
    fi
    sleep 1
else
    echo "[DEBUG]   Mount point is not currently mounted (good)"
fi

# Test WebDAV connectivity before mounting
echo "[DEBUG] Testing WebDAV connectivity..."
echo "[DEBUG]   Attempting to list remote root..."
TEST_OUTPUT=$(rclone ls "$REMOTE_NAME:" --config /app/etc/rclone.conf --max-depth 1 2>&1)
TEST_EXIT_CODE=$?
echo "$TEST_OUTPUT" | head -5 | sed 's/^/[DEBUG]     /'
if [ $TEST_EXIT_CODE -eq 0 ]; then
    echo "[DEBUG]   WebDAV connectivity test: SUCCESS"
    echo "[DEBUG]   Found $(echo "$TEST_OUTPUT" | wc -l) items at remote root"
else
    echo "[ERROR] WebDAV connectivity test: FAILED"
    echo "[ERROR]   Error: $TEST_OUTPUT"
    echo "[ERROR] Cannot proceed with mount. Please check:"
    echo "[ERROR]   - WebDAV server is running at http://10.10.50.50:9058"
    echo "[ERROR]   - Username and password are correct"
    echo "[ERROR]   - Network connectivity to 10.10.50.50:9058"
    exit 1
fi

echo "=========================================="
echo "[DEBUG] Starting mount operation..."
echo "[DEBUG]   Command: rclone mount $REMOTE_NAME: $MOUNT_POINT"
echo "=========================================="

# Run rclone mount with the hardcoded WebDAV remote
rclone mount "$REMOTE_NAME:" "$MOUNT_POINT" \
    --config /app/etc/rclone.conf \
    --allow-other \
    --vfs-cache-mode writes \
    --vfs-cache-max-size 100M \
    --no-modtime \
    --read-only \
    --daemon \
    --log-level INFO \
    --log-file /tmp/rclone-mount.log 2>&1 | sed 's/^/[DEBUG] [rclone] /'

MOUNT_EXIT_CODE=$?

echo "[DEBUG] rclone mount process exited with code: $MOUNT_EXIT_CODE"

# Wait a moment for daemon to start
sleep 2

# Verify mount was successful
echo "[DEBUG] Verifying mount..."
if mountpoint -q "$MOUNT_POINT" 2>/dev/null; then
    echo "=========================================="
    echo "[SUCCESS] Mount completed successfully!"
    echo "[SUCCESS] Access your files at: $MOUNT_POINT"
    echo "=========================================="
    echo "[DEBUG] Mount details:"
    mount | grep "$MOUNT_POINT" | sed 's/^/[DEBUG]   /'
    echo "[DEBUG] Contents of mount point:"
    ls -la "$MOUNT_POINT" 2>/dev/null | head -10 | sed 's/^/[DEBUG]   /' || echo "[DEBUG]   (unable to list contents)"
    echo "[DEBUG] rclone log (last 10 lines):"
    tail -10 /tmp/rclone-mount.log 2>/dev/null | sed 's/^/[DEBUG]   /' || echo "[DEBUG]   (log file not available)"
    exit 0
else
    echo "=========================================="
    echo "[ERROR] Mount FAILED!"
    echo "=========================================="
    echo "[DEBUG] Current mounts:"
    mount | sed 's/^/[DEBUG]   /'
    echo "[DEBUG] rclone log (if available):"
    cat /tmp/rclone-mount.log 2>/dev/null | sed 's/^/[DEBUG]   /' || echo "[DEBUG]   (log file not available)"
    echo "[DEBUG] Process status:"
    ps aux | grep rclone | grep -v grep | sed 's/^/[DEBUG]   /' || echo "[DEBUG]   (no rclone processes found)"
    exit 1
fi

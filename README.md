# RetroDeck WebDAV Rclone Mount

A Flatpak package for rclone with hardcoded WebDAV configuration for RetroDeck testing.

## Features

- **Unique namespace**: `dev.retrodeck.rclone.webdav-mount` (no conflicts)
- **Hardcoded WebDAV**: Pre-configured for `10.10.50.50:9058`
- **Fixed mount point**: `/home/docker/retrodeck/roms/gba`
- **FUSE support**: Full mounting capabilities

## Configuration

The following settings are hardcoded:

| Setting | Value |
|---------|-------|
| WebDAV URL | `http://10.10.50.50:9058` |
| Username | `user` |
| Password | `pass` |
| Mount Point | `/home/docker/retrodeck/roms/gba` |

## Building

```bash
flatpak-builder --force-clean build-dir dev.retrodeck.rclone.webdav-mount.yml
```

## Installing

```bash
flatpak-builder --user --install --force-clean build-dir dev.retrodeck.rclone.webdav-mount.yml
```

## Running

Simply run the Flatpak - it will automatically mount the WebDAV:

```bash
flatpak run dev.retrodeck.rclone.webdav-mount
```

The mount will be available at `/home/docker/retrodeck/roms/gba` on your host system.

## Permissions

The Flatpak has the following permissions:
- `--device=all` - Access to all devices (required for FUSE)
- `--filesystem=/home/docker/retrodeck/roms/gba:create` - Specific access to the mount point
- `--share=network` - Network access for WebDAV operations
- `--talk-name=org.freedesktop.Flatpak` - Required for FUSE mounting

## Files

- `dev.retrodeck.rclone.webdav-mount.yml` - Flatpak manifest
- `mount-webdav.sh` - Mount wrapper script with hardcoded configuration
- `rclone.conf` - Pre-configured rclone WebDAV remote

## Notes

- This is for **testing purposes only**
- Credentials are hardcoded in plain text - not for production use
- Ensure `/home/docker/retrodeck/roms/gba` exists or the Flatpak will create it
- FUSE may require additional setup on some systems (e.g., `modprobe fuse`)

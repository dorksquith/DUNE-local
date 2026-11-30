#!/bin/bash
# Mount the CVMFS repositories DUNE needs (macOS has no automounter).
# Usage:  sudo ./mount_cvmfs.sh        (run again after every restart)
set -u

if [ "$(id -u)" -ne 0 ]; then
    echo "Please run with sudo:  sudo ./mount_cvmfs.sh"; exit 1
fi

# macFUSE does not start by itself after a restart: load it if it is not running yet.
LOAD_MACFUSE=/Library/Filesystems/macfuse.fs/Contents/Resources/load_macfuse
if ! kmutil showloaded 2>/dev/null | grep -qi macfuse; then
    if [ -x "$LOAD_MACFUSE" ]; then
        echo "loading macFUSE ..."
        "$LOAD_MACFUSE" || echo "Could not load macFUSE (see 'If something goes wrong' in 01-CVMFS.md)"
    else
        echo "macFUSE is not installed (see guide 01, "Install macFUSE")"; exit 1
    fi
fi

# The configuration repository must be mounted first: it tells CVMFS how to reach the others.
# Ask CVMFS which one this laptop uses (cvmfs-config.cern.ch in Europe,
# config-osg.opensciencegrid.org if the OSG configuration was installed, guide 01, "Your settings file", Outside Europe tab).
CONFIG_REPO="$(cvmfs_config showconfig dune.opensciencegrid.org 2>/dev/null \
               | awk -F'[= ]' '/^CVMFS_CONFIG_REPOSITORY=/{print $2; exit}')"
CONFIG_REPO="${CONFIG_REPO:-cvmfs-config.cern.ch}"

REPOS="$CONFIG_REPO dune.opensciencegrid.org larsoft.opensciencegrid.org"

status=0
for repo in $REPOS; do
    mountpoint="/cvmfs/$repo"
    # On macOS /cvmfs is a link to /Users/Shared/cvmfs, and `mount` lists the real path
    realpoint="$(cd /cvmfs 2>/dev/null && pwd -P)/$repo"
    if mount | grep -qE " on ($mountpoint|$realpoint) "; then
        echo "already mounted: $repo"
        continue
    fi
    mkdir -p "$mountpoint"
    if mount -t cvmfs "$repo" "$mountpoint"; then
        echo "mounted:         $repo"
    else
        echo "FAILED:          $repo   (see 'If something goes wrong' in 01-CVMFS.md)"
        status=1
    fi
done
exit $status

#!/bin/bash

# Ensures that BOMnipotent Client, which is used to download the CSAF files, is available and up to date.

set -e

cd "$(git rev-parse --show-toplevel)"

function fetch_latest_version() {
    local url="https://www.bomnipotent.de/downloads/raw/latest/metadata.json"
    curl -fsS $url | grep -oP '"version":\s*"\K(.*?)(?=")'
}

function download() {
    local url="https://www.bomnipotent.de/downloads/raw/latest/debian-glibc/bomnipotent_client"
    echo "Downloading latest BOMnipotent Client from $url"
    # Via a temporary file, so that a failed download does not replace a working client.
    if ! curl -fL $url -o bomnipotent_client.tmp; then
        rm -f bomnipotent_client.tmp
        return 1
    fi
    chmod +x bomnipotent_client.tmp
    touch bomnipotent_client.tmp # To avoid immediate re-download
    mv bomnipotent_client.tmp bomnipotent_client
}

if [ ! -f "bomnipotent_client" ] && ! download; then
    echo "ERROR: Failed to download the BOMnipotent Client." >&2
    exit 1
fi

last_modified=$(stat -c %Y "bomnipotent_client")
current_time=$(date +%s)
age=$(( (current_time - last_modified) / 86400 ))
if [ $age -gt 7 ]; then
    echo "BOMnipotent Client is older than 7 days, checking for updates..."
    tool_version=$(./bomnipotent_client --version | awk '{print $2}')
    if ! latest_version=$(fetch_latest_version); then
        echo "WARNING: Failed to fetch the latest version. Keeping BOMnipotent Client $tool_version." >&2
    elif [ "$tool_version" != "$latest_version" ]; then
        echo "Updating BOMnipotent Client from version $tool_version to $latest_version"
        download || echo "WARNING: Failed to download the update. Keeping BOMnipotent Client $tool_version." >&2
    else
        echo "BOMnipotent Client is up to date."
        touch bomnipotent_client # Update timestamp to avoid re-checking too soon
    fi
fi

#!/usr/bin/env bash
# install-cu-manager.sh - download and install the third-party bc250-cu-live-manager.
#
# The script (https://github.com/WinnieLV/bc250-cu-live-manager) is not
# redistributed in this repository because upstream publishes no license. It is
# fetched from a pinned commit and verified against a SHA-256 before install.
#
# Usage: sudo install-cu-manager.sh
# Test/override hooks: DEST (install path), URL (source), SKIP_ROOT_CHECK=1.
set -euo pipefail

COMMIT=a929085d791f126ce76a60eb609610820fb08066
SHA256=304d0b51838ec4ffc80c56894c4867a04523bf1ba27e51f662cbfc79616e442d
URL=${URL:-https://raw.githubusercontent.com/WinnieLV/bc250-cu-live-manager/$COMMIT/bc250-cu-live-manager.sh}
DEST=${DEST:-/usr/local/bin/bc250-cu-live-manager}

[ "${SKIP_ROOT_CHECK:-0}" = 1 ] || [ "$EUID" -eq 0 ] || { echo "Run with sudo" >&2; exit 1; }

tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
curl -fsSL "$URL" -o "$tmp"

if command -v sha256sum >/dev/null; then got=$(sha256sum "$tmp" | cut -d' ' -f1); else got=$(shasum -a 256 "$tmp" | cut -d' ' -f1); fi
if [ "$got" != "$SHA256" ]; then
  echo "Checksum mismatch!" >&2
  echo "  expected $SHA256" >&2
  echo "  got      $got" >&2
  exit 1
fi

install -m 755 "$tmp" "$DEST"
echo "Installed $DEST (upstream commit ${COMMIT:0:7}, checksum OK)"

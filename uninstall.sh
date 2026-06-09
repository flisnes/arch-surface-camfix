#!/usr/bin/env bash
# Remove the dw9719 fix (reverts to the in-tree driver). Must be root.
set -euo pipefail
PKG=dw9719-fix; VER=1.0
[ "$(id -u)" -eq 0 ] || { echo "Run as root: sudo $0" >&2; exit 1; }
dkms remove -m "$PKG" -v "$VER" --all 2>/dev/null || true
rm -rf "/usr/src/$PKG-$VER"
depmod -a
echo "Removed. The cameras will stop enumerating again until reinstalled."

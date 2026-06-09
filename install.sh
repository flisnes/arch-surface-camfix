#!/usr/bin/env bash
# Install the dw9719 VCM fix as a DKMS module so the Surface Pro 4 cameras work.
# Re-run safe (idempotent). Must be root:  sudo ./install.sh
set -euo pipefail

PKG=dw9719-fix
VER=1.0
SRC_DIR="$(cd "$(dirname "$0")" && pwd)"
DEST=/usr/src/$PKG-$VER

[ "$(id -u)" -eq 0 ] || { echo "Run as root: sudo $0" >&2; exit 1; }

echo "==> Installing build prerequisites (dkms + toolchain)"
if command -v pacman >/dev/null; then
    pacman -S --noconfirm --needed dkms base-devel
fi

# Need kernel headers for the RUNNING kernel so DKMS can build.
if [ ! -e "/lib/modules/$(uname -r)/build" ]; then
    echo "!! No kernel headers for $(uname -r)." >&2
    echo "!! Install them first, e.g.:  pacman -S linux-surface-headers   (or linux-headers)" >&2
    exit 1
fi

echo "==> Laying down DKMS source at $DEST"
rm -rf "$DEST"
mkdir -p "$DEST"
cp "$SRC_DIR/dw9719.c" "$SRC_DIR/Makefile" "$SRC_DIR/dkms.conf" "$DEST/"

echo "==> dkms add / build / install"
dkms remove -m "$PKG" -v "$VER" --all 2>/dev/null || true
dkms add    -m "$PKG" -v "$VER"
dkms build  -m "$PKG" -v "$VER"
dkms install -m "$PKG" -v "$VER" --force

echo "==> Refreshing module deps and (re)loading"
depmod -a
modprobe -r dw9719 2>/dev/null || true
modprobe dw9719

echo
echo "==> Verify"
dkms status
echo "Resolved module: $(modinfo dw9719 | awk -F': +' '/^filename/{print $2}')"
echo
echo "Cameras:"
cam --list 2>/dev/null | grep -iE 'Available|Internal' || \
  echo "  (install libcamera-tools and run 'cam --list' to confirm)"

echo
echo "Done. If the cameras don't appear immediately, reboot once."

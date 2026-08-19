#!/usr/bin/env bash
set -euo pipefail

PKG="snd-hda-codec-conexant"
VER="1.0"
KVER="${KVER:-$(uname -r)}"

if [[ "$(id -u)" -ne 0 ]]; then
	echo "run as root: sudo $0" >&2
	exit 1
fi

if command -v dkms >/dev/null 2>&1; then
	dkms remove -m "$PKG" -v "$VER" --all || true
fi

rm -rf "/usr/src/${PKG}-${VER}"
rm -f /etc/depmod.d/snd-hda-codec-conexant.conf
depmod -a "$KVER" || true

echo "removed ${PKG}. in-tree module will be used after reboot or:"
echo "  modprobe -r snd_hda_codec_conexant; modprobe snd_hda_codec_conexant"

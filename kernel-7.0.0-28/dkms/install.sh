#!/usr/bin/env bash
# Install snd-hda-codec-conexant via DKMS on the running (or given) kernel.
set -euo pipefail

PKG="snd-hda-codec-conexant"
VER="1.0"
KVER="${KVER:-$(uname -r)}"
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="/usr/src/${PKG}-${VER}"

if [[ "$(id -u)" -ne 0 ]]; then
	echo "run as root: sudo $0" >&2
	exit 1
fi

need_pkgs=()
command -v dkms >/dev/null 2>&1 || need_pkgs+=(dkms)
[[ -d "/lib/modules/${KVER}/build" ]] || need_pkgs+=("linux-headers-${KVER}")
command -v gcc >/dev/null 2>&1 || need_pkgs+=(build-essential)
if ((${#need_pkgs[@]})); then
	if command -v apt-get >/dev/null 2>&1; then
		apt-get update -qq
		apt-get install -y "${need_pkgs[@]}"
	else
		echo "install first: ${need_pkgs[*]}" >&2
		exit 1
	fi
fi

if [[ ! -d "/lib/modules/${KVER}/build" ]]; then
	echo "missing linux-headers for ${KVER}" >&2
	exit 1
fi

if ! grep -q '^7\.' <<<"${KVER}"; then
	echo "this package is built for Linux 7.x (HDA layout since 6.17)." >&2
	echo "running kernel is ${KVER}; continue only if you know the ABI matches." >&2
	exit 1
fi

if dkms status -m "$PKG" -v "$VER" 2>/dev/null | grep -q "$PKG"; then
	dkms remove -m "$PKG" -v "$VER" --all || true
fi

rm -rf "$SRC"
mkdir -p "$SRC"
cp -a "$HERE"/Makefile "$HERE"/dkms.conf "$HERE"/conexant.c \
	"$HERE"/post-install.sh "$HERE"/depmod-override.conf \
	"$HERE"/include "$HERE"/helpers "$SRC/"
chmod 0755 "$SRC/post-install.sh"

dkms add -m "$PKG" -v "$VER"
dkms build -m "$PKG" -v "$VER" -k "$KVER"
dkms install -m "$PKG" -v "$VER" -k "$KVER"

install -m 0644 "$HERE/depmod-override.conf" \
	/etc/depmod.d/snd-hda-codec-conexant.conf
depmod -a "$KVER"

echo
echo "installed ${PKG} ${VER} for ${KVER}"
modinfo "${PKG}" | sed -n '1,12p' || true
echo
echo "reload (will drop audio briefly):"
echo "  rmmod snd_hda_codec_conexant 2>/dev/null || true"
echo "  modprobe snd_hda_codec_conexant"
echo "or:  alsa force-reload"
echo
if mokutil --sb-state 2>/dev/null | grep -qi 'SecureBoot enabled'; then
	echo "Secure Boot is on: unsigned DKMS modules will be rejected."
	echo "enroll a MOK and let dkms sign, or disable Secure Boot for testing."
fi

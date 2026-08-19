#!/usr/bin/env bash
# Build snd-hda-codec-conexant.ko against Ubuntu linux-hwe-7.0 (7.0.0-28-generic).
# Run from any directory. Requires matching kernel headers and Ubuntu kernel source.
set -euo pipefail

KVER="${KVER:-7.0.0-28-generic}"
SRC_PKG="${SRC_PKG:-linux-hwe-7.0}"
JOBS="${JOBS:-$(nproc)}"
WORKDIR="${WORKDIR:-$PWD/build-conexant-$KVER}"
KBUILD="/lib/modules/${KVER}/build"

usage() {
	cat <<EOF
Usage: $0 [--fetch-source] [--src DIR]

  --fetch-source   apt-get source ${SRC_PKG} into ${WORKDIR}
  --src DIR        existing kernel tree that contains sound/hda/codecs/conexant.c
  KVER=...         target kernel (default: ${KVER})
  WORKDIR=...      apt-source / output directory (default: ${WORKDIR})

Output: sound/hda/codecs/snd-hda-codec-conexant.ko inside the kernel tree.
EOF
}

FETCH=0
SRC=""
while [[ $# -gt 0 ]]; do
	case "$1" in
		--fetch-source) FETCH=1; shift ;;
		--src) SRC="${2:-}"; shift 2 ;;
		-h|--help) usage; exit 0 ;;
		*) echo "unknown arg: $1" >&2; usage; exit 1 ;;
	esac
done

if [[ ! -d "$KBUILD" ]]; then
	echo "missing ${KBUILD}" >&2
	echo "install: sudo apt install linux-headers-${KVER}" >&2
	exit 1
fi

if [[ "$FETCH" -eq 1 ]]; then
	mkdir -p "$WORKDIR"
	cd "$WORKDIR"
	if ! grep -Rqs '^deb-src ' /etc/apt/sources.list /etc/apt/sources.list.d 2>/dev/null; then
		echo "enable deb-src for Ubuntu (noble / noble-updates / noble-security) first:" >&2
		echo "  sudo sed -i 's/^# deb-src/deb-src/' /etc/apt/sources.list" >&2
		echo "  sudo apt update" >&2
		exit 1
	fi
	apt-get source "$SRC_PKG"
	SRC="$(find "$WORKDIR" -maxdepth 1 -type d -name "${SRC_PKG}-*" | head -n1)"
fi

if [[ -z "$SRC" ]]; then
	if [[ -f sound/hda/codecs/conexant.c ]]; then
		SRC="$PWD"
	else
		echo "pass --src /path/to/linux-hwe-7.0 tree, or --fetch-source" >&2
		exit 1
	fi
fi

SRC="$(cd "$SRC" && pwd)"
CODEC_DIR="${SRC}/sound/hda/codecs"
if [[ ! -f "${CODEC_DIR}/conexant.c" ]]; then
	echo "conexant.c not found under ${CODEC_DIR}" >&2
	echo "kernel 7.0 lives at sound/hda/codecs/conexant.c (not sound/pci/hda/patch_conexant.c)" >&2
	exit 1
fi

if ! grep -q 'CONFIG_SND_HDA_CODEC_CONEXANT=m' "${KBUILD}/.config" \
	&& ! zgrep -q 'CONFIG_SND_HDA_CODEC_CONEXANT=m' /boot/config-"$KVER" 2>/dev/null; then
	echo "warning: CONFIG_SND_HDA_CODEC_CONEXANT is not m in the running config." >&2
	echo "the distro 7.0.0-28-generic image normally builds this as a module." >&2
fi

echo "Kbuild: ${KBUILD}"
echo "Source: ${SRC}"
make -C "$KBUILD" M="$CODEC_DIR" snd-hda-codec-conexant.ko -j"$JOBS"

KO="${CODEC_DIR}/snd-hda-codec-conexant.ko"
modinfo "$KO"
echo
echo "built: $KO"
echo "load (unsigned / Secure Boot off):"
echo "  sudo rmmod snd_hda_codec_conexant 2>/dev/null || true"
echo "  sudo insmod $KO"

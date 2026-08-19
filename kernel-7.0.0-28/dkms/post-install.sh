#!/bin/sh
# Installed by DKMS POST_INSTALL. $kernelver is provided by dkms.
set -e

if [ -f depmod-override.conf ]; then
	install -m 0644 depmod-override.conf \
		/etc/depmod.d/snd-hda-codec-conexant.conf
fi

if [ -n "${kernelver:-}" ]; then
	depmod -a "$kernelver"
else
	depmod -a
fi

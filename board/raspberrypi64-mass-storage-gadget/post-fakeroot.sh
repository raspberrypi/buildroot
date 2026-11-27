#!/bin/sh
#
# Runs on the copy of the target directory which is packed into the initramfs.
# Removes files which are installed by the packages but which nothing in the
# image uses, to keep the initramfs small. No tools are removed.

set -u
set -e

# The systemd name service plugins are large. Users and groups come from the
# /etc files and host names from /etc/hosts and DNS.
rm -f "${TARGET_DIR}"/usr/lib/libnss_systemd.so* \
	"${TARGET_DIR}"/usr/lib/libnss_resolve.so* \
	"${TARGET_DIR}"/usr/lib/libnss_myhostname.so*
sed -i -E -e 's/^(passwd|group|shadow|gshadow):.*/\1:\t\tfiles/' \
	-e 's/^hosts:.*/hosts:\t\tfiles dns/' "${TARGET_DIR}/etc/nsswitch.conf"

# systemd adds terminal escape sequences (OSC 3008) to the shell prompt, which
# are printed as text on the serial and USB gadget consoles and confuse
# scripts which drive the console.
# The link in /etc/profile.d is created at boot by the tmpfiles.d file.
rm -f "${TARGET_DIR}/etc/profile.d/80-systemd-osc-context.sh" \
	"${TARGET_DIR}/usr/lib/systemd/profile.d/80-systemd-osc-context.sh" \
	"${TARGET_DIR}/usr/lib/tmpfiles.d/20-systemd-osc-context.conf"

# The lvm tool does not use the command library. Only the device-mapper
# event plugins do, and volumes are not monitored in this image.
rm -f "${TARGET_DIR}"/usr/lib/liblvm2cmd.so* \
	"${TARGET_DIR}"/usr/lib/libdevmapper-event-lvm2*.so* \
	"${TARGET_DIR}"/usr/lib/device-mapper/libdevmapper-event-lvm2*.so*
if [ -f "${TARGET_DIR}/etc/lvm/lvm.conf" ]; then
	sed -i -E 's/^([[:space:]]*)(# )?monitoring = 1/\1monitoring = 0/' \
		"${TARGET_DIR}/etc/lvm/lvm.conf"
fi

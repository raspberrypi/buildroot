#!/bin/bash
#
# Creates boot.vfat (firmware, device-trees, kernel and initramfs) and
# sdcard.img, which is the same file-system in a partition. sdcard.img is the
# boot.img in the mass-storage-gadget64 directory of the usbboot repo.

set -e
set -o pipefail

BOARD_DIR="$(dirname $0)"
GENIMAGE_CFG="${BOARD_DIR}/genimage.cfg"
GENIMAGE_TMP="${BUILD_DIR}/genimage.tmp"
KERNEL_BUILD_DIR="$(ls -d "${BUILD_DIR}"/linux-* | grep -v headers | head -n 1)"

trap 'rm -rf "${ROOTPATH_TMP}"' EXIT
ROOTPATH_TMP="$(mktemp -d)"

# RPi firmware supports 64-bit kernels
if [ -f "${BINARIES_DIR}/Image" ]; then
	rm -f "${BINARIES_DIR}/Image.gz" "${BINARIES_DIR}/kernel8.img"
	gzip "${BINARIES_DIR}/Image"
	mv "${BINARIES_DIR}/Image.gz" "${BINARIES_DIR}/kernel8.img"
fi

# Use the device-tree files from the kernel build rather than rpi-firmware.
rm -f "${BINARIES_DIR}"/*.dtb
cp -f "${KERNEL_BUILD_DIR}/arch/arm64/boot/dts/broadcom/"*.dtb "${BINARIES_DIR}"

STAGING="${ROOTPATH_TMP}/boot"
mkdir -p "${STAGING}/overlays"
for dtb in bcm2710-rpi-cm0 bcm2710-rpi-zero-2 bcm2710-rpi-zero-2-w \
		bcm2710-rpi-3-b bcm2710-rpi-3-b-plus bcm2710-rpi-cm3 \
		bcm2711-rpi-cm4 bcm2711-rpi-cm4s bcm2711-rpi-4-b bcm2711-rpi-400 \
		bcm2712-rpi-5-b bcm2712d0-rpi-5-b bcm2712-d-rpi-5-b bcm2712-rpi-500 \
		bcm2712-rpi-cm5-cm5io bcm2712-rpi-cm5-cm4io \
		bcm2712-rpi-cm5l-cm5io bcm2712-rpi-cm5l-cm4io; do
	cp "${BINARIES_DIR}/${dtb}.dtb" "${STAGING}"
done
cp "${BINARIES_DIR}/kernel8.img" "${BINARIES_DIR}/rootfs.cpio.zst" "${STAGING}"
for f in cmdline.txt config.txt fixup4.dat start4.elf; do
	cp "${BINARIES_DIR}/rpi-firmware/${f}" "${STAGING}"
done
# Only the overlays which are used: dwc2 by config.txt and bcm2712d0, which
# the firmware applies on BCM2712 D0 boards. Anyone who edits config.txt in
# boot.img to use another overlay must copy it into overlays/ as well.
for ovl in bcm2712d0 dwc2; do
	cp "${KERNEL_BUILD_DIR}/arch/arm64/boot/dts/overlays/${ovl}.dtbo" \
		"${STAGING}/overlays"
done

# rpi-make-boot-image makes the FAT file-system no larger than the files
# need, which keeps the download and boot time down. Leave 256KiB free so
# that config.txt can be edited and a few overlays added to boot.img.
# The warning that the image is over 20MB is expected, so it is not shown.
rm -f "${BINARIES_DIR}/boot.vfat" "${BINARIES_DIR}/sdcard.img"
FAT_OVERHEAD=256 rpi-make-boot-image -a 64 -d "${STAGING}" \
	-o "${BINARIES_DIR}/boot.vfat" 2>&1 | \
	grep -v '^Warning: Large image size detected'

rm -rf "${GENIMAGE_TMP}"
genimage \
	--rootpath "${ROOTPATH_TMP}"   \
	--tmppath "${GENIMAGE_TMP}"    \
	--inputpath "${BINARIES_DIR}"  \
	--outputpath "${BINARIES_DIR}" \
	--config "${GENIMAGE_CFG}"

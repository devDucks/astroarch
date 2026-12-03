#!/bin/bash

# WARNING: This script doesn't work with encrypted/lvm/luks partitions

set -e

ROOT_PARTITION_DEV=$(readlink -f "$(findmnt -no SOURCE /)")
case "$ROOT_PARTITION_DEV" in
    /dev/*) ;;
    *) exit 2 ;;
esac

# Any kind of disk (sda1, vda2, mmcblk0p2, nvme0n1p2): the disk and the number of the
# partition are read from the kernel, not guessed from the device name
PARENT=$(lsblk -no PKNAME "$ROOT_PARTITION_DEV" | head -n1)
ROOT_PARTITION=$(cat "/sys/class/block/$(basename "$ROOT_PARTITION_DEV")/partition" 2>/dev/null || true)

if [ -z "$PARENT" ] || [ -z "$ROOT_PARTITION" ]; then
    exit 2
fi
ROOT_DISK=/dev/$PARENT

# Run now growpart on the root disk to grow the partition
growpart -N "$ROOT_DISK" "$ROOT_PARTITION" && growpart "$ROOT_DISK" "$ROOT_PARTITION" || exit 0

# Resize the root partition to full available space
resize2fs "$ROOT_PARTITION_DEV" || exit 0

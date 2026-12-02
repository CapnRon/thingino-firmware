#!/bin/sh
# ZRT two-tier initramfs bootstrap.
#
# The initramfs is only a launcher: mount the read-only squashfs "system"
# partition, mount the writable jffs2 "data" partition, stack them with
# overlayfs, then pivot into the overlay and hand off to the system's
# /sbin/init (busybox init -> /etc/inittab -> rcF -> rcS).

die() {
	echo "zrt-init: [ERROR] $1" >&2
	exec /bin/sh
}

mount -t proc proc /proc || die "mount /proc"
mount -t sysfs sysfs /sys 2>/dev/null
mount -t devtmpfs devtmpfs /dev 2>/dev/null

sysblk=$(awk -F: '/"system"/{print "mtdblock" substr($1,4)}' /proc/mtd)
datblk=$(awk -F: '/"data"/{print "mtdblock" substr($1,4)}' /proc/mtd)
datmtd=$(awk -F: '/"data"/{print $1}' /proc/mtd)

[ -n "$sysblk" ] || die "system partition not found"
[ -n "$datblk" ] || die "data partition not found"

mkdir -p /system /overlay /mnt
mount -t squashfs -o ro /dev/$sysblk /system || die "mount $sysblk (system)"

if ! mount -t jffs2 -o noatime /dev/$datblk /overlay 2>/dev/null; then
	echo "zrt-init: formatting $datmtd (data)"
	flash_eraseall -j /dev/$datmtd
	mount -t jffs2 -o noatime /dev/$datblk /overlay || die "mount $datblk (data)"
fi

mkdir -p /overlay/root /overlay/work

if grep -q overlayfs /proc/filesystems; then
	mount -t overlayfs -o noatime,lowerdir=/system,upperdir=/overlay/root overlay /mnt \
		|| die "mount overlayfs"
else
	mount -t overlay -o noatime,lowerdir=/system,upperdir=/overlay/root,workdir=/overlay/work overlay /mnt \
		|| die "mount overlay"
fi

# pivot_root() refuses to run from the initramfs rootfs (see
# Documentation/filesystems/ramfs-rootfs-initramfs.txt); switch_root() is
# the supported hand-off.  Move the persistent mounts into the new root
# first; switch_root() then discards the old initramfs.
mkdir -p /mnt/proc /mnt/sys /mnt/dev /mnt/overlay
mount -o move /proc /mnt/proc || die "move /proc"
mount -o move /sys /mnt/sys 2>/dev/null
mount -o move /dev /mnt/dev 2>/dev/null
mount -o move /overlay /mnt/overlay || die "move /overlay"
mount -o bind /mnt/overlay/root /mnt/overlay || die "bind /overlay"

exec switch_root /mnt /sbin/init

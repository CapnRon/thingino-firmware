#!/bin/sh
# Assemble a 16 MiB ZRT two-tier image.
#
#   assemble_zrt_image.sh BASE TAG KERNEL ROOTFS SYSTEM OUT
#
# BASE   16 MiB image providing the SPL (boot 0x0..0x40000); everything else
#        is replaced by this script
# TAG    352 KiB ZRT tag (0x40000..0x98000)
# KERNEL uImage.jzlzma, <= 2560 KiB (0x98000..0x318000)
# ROOTFS jzlzma container, <= 1056 KiB (0x318000..0x420000)
# SYSTEM squashfs, <= 6144 KiB (0x420000..0xA20000)
# OUT    resulting 16 MiB image; data (0xA20000..0x1000000) is left blank 0xFF
set -eu

if [ "$#" -ne 6 ]; then
	echo "usage: $0 BASE TAG KERNEL ROOTFS SYSTEM OUT" >&2
	exit 2
fi

python3 - "$1" "$2" "$3" "$4" "$5" "$6" <<'PY'
import hashlib, os, sys

base_p, tag_p, ker_p, rfs_p, sys_p, out_p = sys.argv[1:7]

TAG_OFF, TAG_SLOT = 0x40000, 0x58000
KER_OFF, KER_SLOT = 0x98000, 0x280000
RFS_OFF, RFS_SLOT = 0x318000, 0x108000  # 1056K initramfs
SYS_OFF, SYS_SLOT = 0x420000, 0x600000  # 6144K squashfs
DAT_OFF, DAT_SLOT = 0xA20000, 0x5E0000  # 6016K jffs2 (94 x 64K)
IMG = 16 * 1024 * 1024

base = bytearray(open(base_p, "rb").read())
if len(base) != IMG:
	sys.exit(f"BASE must be {IMG} bytes (got {len(base)})")

tag = open(tag_p, "rb").read()
ker = open(ker_p, "rb").read()
rfs = open(rfs_p, "rb").read()
sysimg = open(sys_p, "rb").read()

for name, blob, slot in (("TAG", tag, TAG_SLOT),
                         ("KERNEL", ker, KER_SLOT),
                         ("ROOTFS", rfs, RFS_SLOT),
                         ("SYSTEM", sysimg, SYS_SLOT)):
	if len(blob) > slot:
		sys.exit(f"{name} too large: {len(blob)} > {slot} bytes")

base[TAG_OFF:TAG_OFF + TAG_SLOT] = b"\xff" * TAG_SLOT
base[TAG_OFF:TAG_OFF + len(tag)] = tag

base[KER_OFF:KER_OFF + KER_SLOT] = b"\xff" * KER_SLOT
base[KER_OFF:KER_OFF + len(ker)] = ker

base[RFS_OFF:RFS_OFF + RFS_SLOT] = b"\xff" * RFS_SLOT
base[RFS_OFF:RFS_OFF + len(rfs)] = rfs

base[SYS_OFF:SYS_OFF + SYS_SLOT] = b"\xff" * SYS_SLOT
base[SYS_OFF:SYS_OFF + len(sysimg)] = sysimg

base[DAT_OFF:DAT_OFF + DAT_SLOT] = b"\xff" * DAT_SLOT

os.makedirs(os.path.dirname(os.path.abspath(out_p)) or ".", exist_ok=True)
with open(out_p, "wb") as f:
	f.write(base)

h = hashlib.md5(base).hexdigest()
s = hashlib.sha256(base).hexdigest()
print(f"wrote {out_p} ({len(base)} bytes)")
print(f"  base      : {base_p}")
print(f"  tag       : {tag_p} ({len(tag)} B)")
print(f"  kernel    : {ker_p} ({len(ker)} B)")
print(f"  rootfs    : {rfs_p} ({len(rfs)} B)")
print(f"  system    : {sys_p} ({len(sysimg)} B)")
print(f"  md5       : {h}")
print(f"  sha256    : {s}")
PY

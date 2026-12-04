# Reproducible build: ZRT open fast-start image

This branch (`zrt-faststart`) builds the Wansview A1 / T23ZN open-stack image
used for the open fast-start work: gtx U-Boot + open-tx-isp/openimp +
Thingino Buildroot/Raptor.

## Build

```
CAMERA=wansview_a1_t23zn_zrt make fast
```

Output: `output/zrt/wansview_a1_t23zn_zrt-3.10.14-uclibc/images/thingino-wansview_a1_t23zn_zrt.bin`
(16,777,216 bytes; current md5 `ca620ae6486b5eccdb9c3612a71533dd`).

Flash (T23 USB bootrom / DFU):

```
thingino-dfu-2.1.1 --firmware-dir <dfu-fw> --erase -w IMG --verify
```
with the relay in the documented DFU strap state.

## What makes the image

- **Layout (aligned, 64/128 KiB friendly):** boot 512K, tag 384K, kernel
  2560K @ 0xE0000, rootfs 1280K @ 0x360000, system 6016K @ 0x4A0000,
  data 5632K @ 0xA80000. `scripts/zrt/make_zrt_tag.sh` and
  `scripts/zrt/assemble_zrt_image.sh` produce the tag/image.
- **Boot:** `package/thingino-zrt-data/files/zrt-spl.bin` is the open
  `u-boot-with-tpl-lzma.bin` (346,516 B, md5
  `50263caa0e38df509ff754059002ae62`) from gtxaspec/u-boot `790349c` plus the
  T23 quad-read fix (0x6B / dummy 8 / mode 5) and the SPL flash reset
  (0x66/0x99) + all-FF guard. The tag base is the stock V1 A1 tag
  (`09c308a1`, md5 `b1fe1ce1b5232e60a645f47680680769`); the generator
  rewrites CMDL/BTIF/ENV for the aligned layout.
- **ISP/IMP:** `package/open-tx-isp` pins `Lu-Fi/open-tx-isp`
  `bd4de115aba8f0198fe1a43726c6d30d23b10b3e` and applies
  `0001-t23-faststart-prime.patch` (fast-start, whole-NV12 channel-0 prime,
  rmem retry, first-DQBUF status).
- **Kernel:** Thingino `thingino-linux` `cb36bc5`, T23 fragment
  (`0214-zrt-sfc-module-build.patch`, `0215-vb2-kconfig-prompts.patch`).
  tx-isp + sensor + IQ are staged in the initramfs and bound before the
  system squashfs mount; the fast-start primes channel 0 at
  `rmem base + ALIGN(ncu) = 0x2a76000` with `nrvbs=2`.
- **No local overrides are required.** The package/patch and checked-in
  boot/tag blobs are the complete build inputs.

## Expected fast-start (second boot)

```
0.182 fast-start begin
0.378 sensor init ret=0
0.538 ISP stream + channel-0 prime (n=2)
1.038 done=2 total=2 unmatched=0
~1.7  first app DQBUF at 0x2a76000
~2.2  rmr RAM running
```

Stock A1 reference: fast_start 0.0678 s, first frame 0.162 s, codec 0.330 s;
that uses the vendor RISC-V fast firmware. The fully open path here is
~0.5 s to the kernel ring; reaching ~0.3 s needs the RISC-V firmware path or
a built-in sensor/ISP port.

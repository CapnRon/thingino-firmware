# CHECKPOINT — 2026-11-30 — ZRT fastboot + ATBM `wlan0` bring-up

Pre-pivot snapshot of the **hardware-verified working state** on branch
`zrt-stage1`. Everything below was built, flashed and observed on the
Wansview A1 (T23ZN / OS02G10 / ATBM6461).

## Base

- Upstream master base: `d1d2699` (ZRT integration commit `4d48ceb`).
- This snapshot = `4d48ceb` + the working-tree changes committed with this doc.

## Verified image

- Path: `output/zrt-stage1/wansview_a1_t23zn_zrt-3.10.14-uclibc/images/thingino-wansview_a1_t23zn_zrt.bin`
- Size: 16,777,216 B
- md5: `0d242d89a6363c238d01a4c0636aa485`
- sha256: `5a76ce32931b329e64fd1727bb9cce8866ecd30c7169d32b50887c0e1e7f7dee`
- Kernel: `uImage` `a9eacdb5c899dbcc3a4cbc27ea2f3e2a`, 2,016,351 B, comp=05,
  `Linux 3.10.14__isvp_pike_1.0__ #12` (built 2026-11-30 10:51).
- Flash: `thingino-dfu --alt flash -w <img> --verify` -> `Verify OK: 16777216 bytes match`.

## Boot / MMC observation

```
Set GPIO pins with /sbin/mmc_gpio
Send INSERT to MMC1
[   11.576604] mmc1: new SDIO card at address 0001
[wlan0] inet addr:172.16.0.1/24  UP BROADCAST RUNNING MULTICAST
```

No oops; uptime stable. The `mmc1: host doesn't support card's voltages` /
`error -22` lines in the first ~4 s are the normal pre-pinmux rescan retries
(also present in the known-good `#5` boot) and are benign.

## The MMC fix (the important one)

The vendor `atbm6461_wifi_sdio.ko` was built with `CONFIG_XFRM=y`, so its
`struct sk_buff` has a 4-byte `struct sec_path *sp` at offset 76 (SDK DWARF:
`sp@76`, `tail@152`, `end@156`, `head@160`, `data@164`, `truesize@168`).
Without `CONFIG_XFRM` our layout is 4 bytes shorter, so the `.ko` read
`skb->data` at +164 (our `truesize`, e.g. `0x4d8` = 1240) instead of +160 and
faulted in `r4k_dma_cache_inv` via `mips_dma_map_sg`.

Fix: `CONFIG_XFRM_USER=y` in the profile kernel fragment (lightest selector
that forces the hidden `CONFIG_XFRM=y`).

The SDIO pinmux (`/sbin/mmc_gpio`, PB8-PB14) is **required**; `package/wifi`
matches stock master (the earlier T23 skip-pinmux hack was removed).

## Snapshot contents (working-tree changes in this commit)

- `Makefile`, `Makefile.utils`: include `scripts/zrt/zrt.mk` and guard the
  SFC/squashfs targets under `BR2_THINGINO_BOOT_ZRT`.
- `configs/fragments/zrt.fragment`: ZRT boot-chain buildroot selections.
- `package/thingino-zrt-spl/`: LZMA tool/level + stock ATBM `.ko` options.
- `scripts/zrt/{zrt.mk,pack_zrt_cpio.sh}`: image assembly + rootfs trim.
- `configs/cameras/wansview_a1_t23zn_zrt/`: `defconfig`, `thingino.json`,
  `kernel.config` (incl. `CONFIG_XFRM_USER=y`), `base.config`.
- `package/all-patches/linux/3.10.14/`: new `0200-0203`, `*.off` renames.
- `board/ingenic/xburst1/kernel/3.10.14/t23.generic.config` and
  `package/thingino-kopt/thingino-kopt.mk`: incidental changes (see caveat).

## Known caveat (to drop in the minimal rebuild)

This snapshot deliberately captures the state *as it worked*, including
incidental, higher-blast-radius changes from earlier experiments:

- `t23.generic.config`: default scheduler NOOP->CFQ and built-in NLS.
- `thingino-kopt.mk`: FAT/VFAT/NLS modularization fixups commented out.
- Master patches `0094`/`0095` disabled (`.off`); `0096` off is intentional.

These are **not** required for the fastboot/MMC fix and should be omitted from
the clean minimal build.

## External inputs (not stored in git; proprietary)

| Input | sha256 |
|---|---|
| base image `ZRT_increment75_os02g10_rsd5.bin` | `2982dec301612f1865891bf0fd05dc51cbbcdde6d8074c097e0292e4ea6b4bb0` |
| tag base `tag_os02g10_1920_rmem28.bin` | `364f0d6e21c2a9c37a909a0e481fee1fd13175898476b0414f7b2242cfa77877` |
| tag generator `tag_generator_t23_host` | `1f35fd08f83eaf3b30c1cffb73fb5a4d2e818d8965d23dc168325c68c06a7fe3` |
| lzma tool `ingenic_hardlzma/lzma` | `37c278472ec3452d1a1f2897604e857ffd1d9443ccfe03c5dd43235a3ef97c96` |
| stock ATBM `.ko` `atbm_pike.ko` | `4ad304bf9bd3e479ad72f9b209d3c160c590cfb12ad12d8e1ee39a2b76d01a69` |

## Reproduce

```sh
cd thingino-zrt-src
CAMERA=wansview_a1_t23zn_zrt WORKFLOW=1 \
  BR2_DL_DIR=/mnt/storage/a1-work/thingino-dl make
# image: output/zrt-stage1/wansview_a1_t23zn_zrt-3.10.14-uclibc/images/thingino-wansview_a1_t23zn_zrt.bin
```

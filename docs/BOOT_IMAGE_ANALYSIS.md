# Boot Image Analysis

Status: read-only structural analysis of the owner-supplied image; **no phone boot validated**.

## Supplied boot image

Owner archive `HyperOS_Rosemary_OS4.0.8.XBNMIXM.D02_hybrid_Recovery.zip` contains:

- `boot.img`: 67,108,864 bytes (matches rosemary boot partition size 64 MiB), SHA-256 `db3bae0657adb85edabf517e77ed586b3839d889ee45997260ab9bc9d288c65f`.
- Format: Android boot header v2 (`ANDROID!`), page_size 2048, header_size 1660, os_version `0x18000189`, cmdline `bootopt=64S3,32N2,64N2 buildvariant=userdebug`; kernel_addr `0x40080000`, ramdisk_addr `0x47c80000`, dtb_addr `0x4bc80000`.
- Sections (page-aligned):
  - kernel offset 2048, size 16,670,459, SHA-256 `61562b2228795e8d522b1d2a1240d23a043b2a1628df588ae0a81abab5c47cd6`: gzip stream; decompresses to 33,740,816-byte ARM64 Image + 2 trailing FDTs (base 168,385 bytes `14927626...`; overlay 50,448 bytes `278566f9...`).
  - ramdisk offset 16,672,768, size 39,688,659, SHA-256 `875ed02055a935d4437ef82f0c519569d8a0d0e0c1815a6abc5caf88297d1bba`: gzip cpio, 4032 entries, 0 `.ko`; fstab.mt6785 (A/B slotselect, logical partitions), binderfs/binder/hwbinder/vndbinder devices, `/dev/ashmem*` ueventd rules.
  - dtb section offset 56,363,008, size 168,449, SHA-256 `a9dbc919fbe655985d3b4ef7b71d46d4a111d7bc164d5d8503d0097c11a183d1`: big-endian DTBO table (`0xd7b7ab1e`, version `0xC500`, total_size 168,449, header 32, entry 32, count 1, entries_offset 32, page 2048), entry 0 FDT size 168,385 SHA-256 `149276262a1b7f387c7266aac3ae0e3e77d26fe8b64f1830fc55136366eb96ea`, root model `MT6785`, compatible `mediatek,MT6785`, 865 nodes/3932 properties.
- Kernel version strings: `Linux version 4.19.325-hyperkernel_01820261209 ... ZyC clang version 14.0.6 ... #1 SMP PREEMPT`.

## Important identity caveat

The supplied `boot.img` is a **W4xOne TWRP/hybrid recovery-as-boot** image (ramdisk props `twrp_rosemary`, recovery.fstab/init.recovery.*), not a proven pristine HyperOS stock boot image. It is matching-rom evidence for layout/sections, but a pristine stock boot image should still be obtained/verified by the owner before relying on restore claims.

## Built 5.10 outputs vs stock layout

- `mt6785.dtb`: 169,964 bytes, SHA-256 `ff35bf317754f7b3b83c6a31999cf00f3a02b5477f5646f8d7bf62c2f3824e8e` (prior run); differs from stock FDT[0].
- `rosemary.dtb`: 50,448 bytes, SHA-256 `278566f972847449c1db20d01270c5c80c7521885f8a3beaea23a29bb3c90b44`; bit-identical to stock `dtbo.img` entry and stock kernel appended FDT[1].
- `Image.gz-dtb`: built by pinned 5.10 Makefile with 0 appended DTBs (equals `Image.gz`); 5.10 tree has no `CONFIG_BUILD_ARM64_APPENDED_DTB_IMAGE` Kconfig symbol, and stock 4.19 config symbols are not injected.
- Installer (pinned AnyKernel3 + magiskboot) unpacks boot, replaces kernel payload only, leaves ramdisk and existing `dtb` section/header intact, repacks, and returns `PATCH_VBMETA_FLAG=0` (no vbmeta/AVB changes). No `dtbo`, `vendor_dlkm`, `system_dlkm` payloads exist, so `flash_generic` has no extra writes.
- `package.py validate-boot` structurally parses boot v2 + DTBO/FDT + gzip kernel; host tests cover synthetic boot v2/DTBO/FDT and rejection; CI validates a synthetic boot v2 fixture assembled from built `Image.gz-dtb` and `rosemary.dtb`. Real magiskboot repack and actual phone boot are **NOT TESTED**.

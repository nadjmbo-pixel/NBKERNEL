# NBKERNEL AnyKernel3 customization

> **Current compatibility phase:** overlay now includes `nbk-backup.sh` (mandatory verified boot backup after dump_boot and before write_boot), `packaging/configs/rosemary-android.config` is merged/validated in CI, and official KernelSU v3.3.2 is fetched/integrated and build-verified. Current installer/docs: `docs/FLASHING_GUIDE.md`, `docs/BACKUP_AND_RESTORE.md`, `docs/KERNELSU_INTEGRATION.md`. Status: **COMPILED — NOT DEVICE VALIDATED**.


This directory contains NBKERNEL-owned overlay files for the recovery installer.
The upstream AnyKernel3 template itself is **not** committed here; CI downloads
the exact pinned upstream tarball, verifies its SHA-256, and copies the required
upstream files (`META-INF/`, `tools/`, `LICENSE`) into a clean staging directory
before overlaying the files below.

## Upstream pin

- Project: osm0sis/AnyKernel3 — <https://github.com/osm0sis/AnyKernel3>
- Commit: `41f04bdb4ee30a44e429c2c1131d5e8bb32b15f1` (upstream `AK_BASE_VERSION=20261027`)
- Tarball URL: <https://codeload.github.com/osm0sis/AnyKernel3/tar.gz/41f04bdb4ee30a44e429c2c1131d5e8bb32b15f1>
- Tarball SHA-256: `792b37fec7d1221570a4f1deb777a2d2cb8261596b1465a70bd7abfb30e268a2`
- License: upstream `LICENSE` retained unmodified in the final ZIP (SHA-256
  `df6f65da47d459fdf2a2ef0eadb34f37d838befc91352b64a84f35507bea95cd`).

Pinned upstream file hashes (verified from the downloaded tarball):

| File | SHA-256 |
|---|---|
| `LICENSE` | `df6f65da47d459fdf2a2ef0eadb34f37d838befc91352b64a84f35507bea95cd` |
| `META-INF/com/google/android/update-binary` | `cf3ebe7183d5e3f25e9215cde7ef9dd956e836232a70f2a671891ab4889c7e7d` |
| `tools/ak3-core.sh` | `0544478d92865e2f16aab00676de475af8bbbb0abecea738716f4aea3f484c9b` |
| upstream `anykernel.sh` (replaced) | `bda6e11795a0f2dd49ec9a8e655d2a1cecc6195eecb935aaa33bc918df2d09de` |

## Files in this directory

- `anykernel.sh` — NBKERNEL properties and install flow. Replaces upstream demo
  `anykernel.sh`. Uses strict `device.name1=rosemary` only (`do.devicecheck=1`),
  `do.modules=0`, `do.systemless=0`, target
  `BLOCK=/dev/block/by-name/boot` with `IS_SLOT_DEVICE=1`,
  `SLOT_SELECT=active`, `RAMDISK_COMPRESSION=auto`, and
  `PATCH_VBMETA_FLAG=0` (preserve original boot AVB flags; do not patch/disable
  vbmeta or AVB). It sources the unmodified upstream `tools/ak3-core.sh`,
  runs the NBKERNEL preflight, then uses unmodified upstream `dump_boot` and
  `write_boot` to preserve the existing ramdisk and flash only the boot slot.
- `nbk-preflight.sh` — fail-closed checks run after `setup_ak` resolves the
  partition/slot and before `dump_boot`/`write_boot` (the first write). Checks:
  device properties equal `rosemary`; A/B slot suffix is `_a` or `_b`; resolved
  boot partition basename equals `boot<slot>`; target exists; payload
  `Image.gz-dtb` exists, is non-empty, and begins with gzip magic `1f 8b`; and
  no unexpected `dtb`/`dtbo`/DLKM override payload is present. Every failure
  calls AK3 `abort` before any write.

The ZIP staging also includes generated `banner` and `version` files plus the
built `Image.gz-dtb` payload. No `modules/`, `patch/`, `ramdisk/`, `dtb`,
`dtbo`, `vendor_boot`, or `init_boot` payload is shipped. See
`packaging/README.md` for the exact ZIP layout and validation rules.

## Evidence used for the boot target

- Kernel source `arch/arm64/boot/Makefile` produces `Image.gz-dtb`;
  `arch/arm64/Makefile` and the top-level `dtbs` target build DTBs from
  `arch/arm64/boot/dts/mediatek/Makefile` (`mt6785.dtb`, `rosemary.dtb`).
- LineageOS `android_device_xiaomi_rosemary` at `lineage-24.0`
  (`5f6de9f809b13816687e946b0ff67b236ba3b5a3`):
  - `BoardConfig.mk`: `AB_OTA_UPDATER := true`,
    `BOARD_USES_RECOVERY_AS_BOOT := true`, `BOARD_BOOT_HEADER_VERSION := 2`,
    `BOARD_KERNEL_IMAGE_NAME := Image.gz`,
    `BOARD_INCLUDE_DTB_IN_BOOTIMG := true`,
    `BOARD_KERNEL_SEPARATED_DTBO := true`, `BOARD_AVB_ENABLE := true`.
  - `rootdir/etc/fstab.mt6785`: `/dev/block/by-name/boot` mounted with
    `slotselect`; `/dev/block/by-name/dtbo` is a separate partition.
- Therefore the kernel payload belongs in the active `boot_a`/`boot_b` slot;
  the existing boot-image DTB section and ramdisk are preserved by AK3's
  `magiskboot` unpack/repack, and the separate `dtbo` partition is not touched.

This evidence establishes the packaging target from auditable source metadata.
It does **not** prove runtime boot compatibility.

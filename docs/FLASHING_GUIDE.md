# Installation Guide — rosemary recovery ZIP (Experimental)

## Release status: **COMPILED — NOT DEVICE VALIDATED**

**NOT READY TO FLASH** until you accept that no phone boot/hardware/KernelSU runtime test exists. CI compilation and host package checks do not prove boot or stability. Never flash automatically; no agent/CI action flashes or reboots your phone.

## Package

- Artifact: `NBKERNEL-rosemary-5.10-5.10.214-NBKERNEL-recovery.zip` inside Actions artifact `NBKERNEL-rosemary-5.10-recovery-<run_number>` (see `docs/CHAT_REPORT.md` / `docs/BUILD_VALIDATION.md` for latest run checksums).
- Device-checked, rosemary-only, A/B slot-aware AnyKernel3 recovery ZIP; contains official KernelSU integration in the kernel image and a mandatory boot backup step.
- Does **not** contain Magisk, KernelSU manager APK, modules, ramdisk patches, or dtbo/vbmeta/DLKM payloads. It is not a Magisk/KernelSU module ZIP.
- Requires `/sdcard` or another persistent writable directory for boot backup; installing from `/tmp`/sideload without persistent storage will abort by design.

## Before you start

1. Verify downloaded artifact against `SHA256SUMS` and `BUILD_INFO.txt`; confirm `device_boot_test=NOT TESTED` and `hardware_validation=NOT TESTED`.
2. Keep a known-working recovery (matching TWRP/hybrid) and a verified stock boot or previous boot backup; note your active slot (`_a` or `_b`). Before testing, make read-only raw backups of `boot_a`, `boot_b`, `dtbo` (and `vbmeta` if present) plus SHA-256 checksums to persistent storage and copy them off-device; see `docs/BACKUP_AND_RESTORE.md`.
3. Do **not** use fastboot/sideload instructions from random sites; perform only owner-verified recovery steps.
4. Read `docs/BACKUP_AND_RESTORE.md` and `docs/KNOWN_ISSUES.md` first.

## Install via recovery (owner action)

1. Copy the ZIP to persistent storage such as `/sdcard/` (not `/tmp`), verify its SHA-256 on device/host.
2. Boot into your working recovery. Confirm device is `rosemary` and active boot slot.
3. Flash/install the ZIP in recovery (TWRP/hybrid recovery install ZIP).
4. Review installer output:
   - preflight passes device `rosemary`, active slot `_a`/`_b`, boot partition `boot_a`/`boot_b`, payload gzip;
   - `Boot backup created: /sdcard/.../NBKERNEL/backup/boot_a-....img` and `Boot backup SHA-256: ...` printed;
   - if any preflight/backup error occurs it aborts **before** writing boot; stop and report the message.
5. Copy the backup `.img`, `.sha256`, `.txt` off-device if possible.
6. Reboot manually only after backup exists and matches its checksum. First boot is unvalidated; expect possible bootloop/failure and use recovery restore.

## What installer checks / does

- Fail-closed preflight before `dump_boot`: device identity (rosemary), A/B slot `_a`/`_b`, active boot partition only, gzip payload `Image.gz-dtb`, rejects unexpected dtbo/DLKM files.
- Prepares persistent writable backup directory before `dump_boot`; verifies raw boot image backup SHA-256 after `dump_boot` and before `write_boot`; aborts before write on any failure.
- Unpacks existing boot, preserves ramdisk and existing dtb section/header, replaces only kernel with `Image.gz-dtb`, repacks via AK3/magiskboot; `PATCH_VBMETA_FLAG=0` leaves vbmeta/AVB alone; no other partition payloads shipped so no dtbo/vendor_dlkm/system_dlkm writes.
- No reboot, no fastboot, no network action by installer.

## Rollback

Follow `docs/BACKUP_AND_RESTORE.md` using the exact backup hash and active slot, or restore your verified matching stock boot image. If the device does not boot, do not flash random images; use recovery/fastboot rollback path carefully and verify partition names.

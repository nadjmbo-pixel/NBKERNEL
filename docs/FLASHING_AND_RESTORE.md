# Installation, backup, and restore — NBKERNEL rosemary 5.10

> **Historical phase notice:** The current installer now performs a mandatory verified raw boot backup before replacement and official KernelSU integration is compiled into the kernel image; the supplied matching-ROM boot image was analyzed (W4xOne TWRP/hybrid recovery-as-boot, not proven pristine stock). Use `docs/FLASHING_GUIDE.md` and `docs/BACKUP_AND_RESTORE.md` as current instructions. Never label any artifact READY TO FLASH; device status is **COMPILED — NOT DEVICE VALIDATED**.


## Read this first

- **Status: experimental, NOT boot-tested on any phone.** Compilation and
  host-side package tests do not prove that the kernel boots or that display,
  touch, camera, audio, GPU, modem/Wi-Fi/Bluetooth, USB, storage, sensors,
  charging, thermal, suspend, or battery functions work.
- **No phone was flashed, rebooted, sideloaded, or modified** while producing
  this repository, the kernel build, the tests, or the recovery ZIP.
- Runtime boot and hardware validation require a maintainer-led test with a
  verified rollback path. Keep the known-working Linux 4.19 kernel/boot image
  and recovery files untouched and stored off-device.
- The package is built from the pinned Linux 5.10 source and LineageOS
  `rosemary` boot-layout metadata. The maintainer's exact HyperOS/Android
  firmware boot image was not supplied or inspected. Treat compatibility with
  your exact ROM/recovery as unverified.
- **Do not flash this ZIP if you cannot restore a verified matching stock
  `boot` image for your active slot via a working bootloader/fastboot path.**

## Package identity

- File pattern:
  `NBKERNEL-rosemary-5.10-5.10.214-NBKERNEL-recovery.zip`
- Current CI artifact (run `50836331748`, artifact
  `NBKERNEL-rosemary-5.10-recovery-4`): 16,922,954 bytes, SHA-256
  `bf2c77d84b0d75a27aa8fd2f9c550a3d3c21985be2333cdcd26143dcad69c41d`.
  Always re-verify the ZIP you actually download against the artifact's
  `SHA256SUMS` and `BUILD_INFO.txt`; rebuilds produce new hashes.
- Type: **AnyKernel3 recovery ZIP** (recovery-flashable kernel package).
- This is **not** a Magisk module ZIP and **not** a KernelSU module/LKM ZIP.
  Do not use Magisk/KernelSU "install module from storage" actions for it.
- Installer banner: `NBKERNEL`, `Xiaomi Redmi Note 10S — rosemary`,
  `MediaTek MT6785`, `Linux 5.10`, `Maintainer: nbnadjm`; an optional
  `Telegram: ...` line appears only if the maintainer configured a validated
  public `NBKERNEL_TELEGRAM_CHANNEL` repository variable.
- Always verify checksums before copying to the phone. From the directory
  containing the downloaded workflow artifact files:

```sh
sha256sum -c SHA256SUMS
```

  `SHA256SUMS` covers the ZIP, raw `Image`, `Image.gz`, `Image.gz-dtb`, `dtbs/`,
  config, metadata, and logs present in `dist/`; `BUILD_INFO.txt` records the
  exact ZIP/payload hashes and source/toolchain pins.

## What the installer does

`packaging/anykernel/anykernel.sh` and `nbk-preflight.sh` use the pinned
upstream AnyKernel3 template (`osm0sis/AnyKernel3` commit
`41f04bdb4ee30a44e429c2c1131d5e8bb32b15f1`):

1. Displays `banner`, `version`, and the AnyKernel3 header.
2. Checks device identity properties; only `rosemary` is accepted (aliases are
   rejected).
3. Resolves the active A/B slot suffix (`_a` or `_b`) and
   `/dev/block/by-name/boot<slot>`.
4. Runs NBKERNEL preflight **before any write**: requires device `rosemary`,
   A/B layout, active slot `_a`/`_b`, resolved boot basename `boot<slot>`, an
   existing boot partition path, a non-empty gzip `Image.gz-dtb` payload, and
   rejects any unexpected `dtbo`/`dtb`/DLKM/other partition payloads.
5. Unpacks the existing active boot image with AnyKernel3/magiskboot,
   preserves its existing ramdisk (no ramdisk patches are shipped), replaces
   only the kernel payload, and repacks the boot image. In run `50836331748`
   the `Image.gz-dtb` payload had **no appended DTB bytes** (identical to
   `Image.gz`); the built `mt6785.dtb`/`rosemary.dtb` files are separate
   diagnostic artifacts and are **not** flashed, so the installer keeps the
   existing boot-image DTB. Kernel compatibility with that existing DTB is
   **untested**.
6. Writes only the active boot slot. It does **not** modify `dtbo`, `vbmeta`,
   `userdata`, or other partitions, does not patch vbmeta/AVB
   (`PATCH_VBMETA_FLAG=0`), and does not wipe/format anything.
7. Does not automatically reboot. If repacking fails or the new boot image is
   larger than the original boot image, AK3 aborts before flashing.

The installer does **not** create a backup of your boot partition. The warning
displayed by the installer says so explicitly. You must make and verify your
own backup first.

## Mandatory pre-install backup

Before flashing anything:

1. Establish the exact active slot, e.g. from Android root shell or recovery:

```sh
adb shell getprop ro.boot.slot_suffix
# expected: _a or _b
```

2. Back up **both** boot slots (or at minimum the active slot and ideally both
   slots) from your exact current firmware to your computer and keep a second
   copy off-device. Example on a rooted device (adjust paths only after
   confirming them from your recovery fstab; LineageOS rosemary uses
   `/dev/block/by-name/boot_a` and `/dev/block/by-name/boot_b`):

```sh
adb shell su -c 'dd if=/dev/block/by-name/boot_a of=/sdcard/boot_a_stock.img'
adb shell su -c 'dd if=/dev/block/by-name/boot_b of=/sdcard/boot_b_stock.img'
adb pull /sdcard/boot_a_stock.img
adb pull /sdcard/boot_b_stock.img
sha256sum boot_a_stock.img boot_b_stock.img
```

Alternative: in a working custom recovery, use its backup function to back up
the Boot partition (and keep the resulting image/checksum off-device). Do not
skip verification that your backup is the expected size/non-empty and matches
your firmware. Keep the known-working 4.19 boot image/recovery safe; never
overwrite it with experimental artifacts.

3. Confirm your installed recovery can flash an AnyKernel3 ZIP and that you
   can reach either recovery or bootloader/fastboot if Android fails to boot.
   Recovery compatibility is **not verified** by this project.

## Install via recovery (experimental)

Only after you have a verified backup and rollback path:

1. Download the recovery ZIP and `SHA256SUMS` from the workflow artifact.
2. Verify `sha256sum -c SHA256SUMS` on your computer.
3. Copy the ZIP to the phone's storage (internal storage/USB OTG).
4. Boot the verified recovery **without wiping data**.
5. Select the ZIP in recovery's "install/flash ZIP" function. Do not use
   Magisk/KernelSU's module installer.
6. Read the console output:
   - Device check must show `rosemary`.
   - Preflight must print `NBKERNEL preflight passed. No partition has been
     written yet.` before `dump_boot`/`write_boot`.
   - Any device/partition/payload/format error aborts **before any write**.
   - The installer must not reboot the phone automatically.
7. If the installer reports success, review the output and reboot manually
   only if you accept the experimental risk. If it fails at any point before
   writing, nothing was modified; if it fails after writing, restore from your
   backup.

There is no guarantee this kernel boots. The compiled kernel currently relies
on `rosemary_defconfig` unchanged except localversion branding; the audit in
`docs/ROSEMARY_COMPATIBILITY.md` flags unresolved items (notably Binder/ashmem
configuration not selected in the defconfig and no KernelSU integration).

## Restore / rollback procedure

If the phone does not boot or you want to roll back:

1. Determine your active slot from the bootloader (or your notes):

```sh
fastboot getvar current-slot
```

2. Enter bootloader/fastboot mode using the phone's documented key
   combination or `adb reboot bootloader` if Android still boots.
3. Flash your **verified matching stock boot backup** for the active slot. For
   example, if the active slot is `a`:

```sh
fastboot flash boot_a boot_a_stock.img
```

   For slot `b`, use `fastboot flash boot_b boot_b_stock.img`. Do not flash
   `dtbo`, `vbmeta`, or other partitions as part of kernel rollback unless
   following your exact full-firmware restore procedure. If you have a
   matching full firmware fastboot package, it is your last-resort recovery
   path; follow the firmware instructions exactly.

4. Reboot to system. If you only replaced the boot kernel and preserved the
   stock boot ramdisk (the normal AK3 result), restoring the stock boot image
   restores the stock kernel and ramdisk for that slot.
5. If fastboot/recovery is unavailable, seek maintainer/community recovery
   assistance for rosemary; never erase partitions or flash unrelated firmware
   images based on guesses.

## Magisk distinction

A Magisk module ZIP is installed under `/data/adb/modules` by the Magisk app;
it is not a boot-partition kernel installer. **Do not install this AnyKernel3
ZIP as a Magisk module.** AnyKernel3 has documented behavior for retaining
Magisk root during a kernel replacement when Magisk is present in the ramdisk,
but this project has not validated Magisk behavior on rosemary with this
Linux 5.10 kernel. If Magisk is present, treat root retention as untested and
keep a stock boot backup. There is no automated Magisk-app boot-image patcher
in this repository.

## KernelSU distinction

The pinned Linux 5.10 source contains **no KernelSU/ksu integration or hooks**
and the 4.19 SukiSU patches in the reference tooling are intentionally not
applied. Therefore:

- The recovery ZIP is **not** a KernelSU module, LKM, or manager-installable
  package.
- Flashing this kernel does not provide KernelSU root and may not preserve the
  maintainer's existing KernelSU setup.
- Do not use KernelSU manager "install/LKM" actions with this ZIP.
- KernelSU non-GKI integration for Linux 5.10 would be separate future work
  requiring source integration and validation.

## Raw image / manual image-patching route (not automated or verified)

The dist artifact includes raw `Image`, `Image.gz`, `Image.gz-dtb`, and built
`dtbs/mt6785.dtb` + `dtbs/rosemary.dtb` for inspection and future maintainer
work. No ready-made `boot.img` is bundled because no verified matching
firmware boot image was supplied in this repository. Do not fabricate or mix
boot images from another firmware/ROM/device.

A manual repack (for example with magiskboot or mkbootimg) is **not** provided
as an automated script and must not be attempted unless you have:

1. the exact matching boot image for your ROM/firmware/device slot;
2. the verified boot header/DTB/ramdisk handling for that image; and
3. an independent verified rollback path.

If you cannot establish those facts, use only the maintainer's verified
restore procedure and do not attempt a manual repack.

## Recovery/layout evidence and limits

The boot-layout assumptions come from LineageOS
`android_device_xiaomi_rosemary` (`lineage-24.0`, commit
`5f6de9f809b13816687e946b0ff67b236ba3b5a3`) `BoardConfig.mk` and
`rootdir/etc/fstab.mt6785`: A/B slots, boot header v2, `Image.gz` kernel,
DTB in boot image, separate `dtbo` partition, boot partition size
`67108864` bytes, AVB enabled, `/dev/block/by-name/boot` with `slotselect`,
no `vendor_boot`/`init_boot` entry. See `docs/ROSEMARY_COMPATIBILITY.md` for
paths, hashes, and unresolved risks, including the fact that stock HyperOS
firmware metadata was not inspected and the package is not boot-tested.

# Recoverable Backup and Restore

Status: backup logic is host-tested; **real recovery backup/restore on phone is NOT TESTED**. Release status remains `COMPILED — NOT DEVICE VALIDATED`.

## Installer backup behavior

The installer now performs a mandatory verified raw backup of the active boot image **before** repacking/writing:

1. `nbk_preflight` checks device identity (`rosemary`), A/B slot (`_a`/`_b`), exact active boot partition (`boot_a`/`boot_b`), payload `Image.gz-dtb` gzip magic, and rejects unexpected dtbo/DLKM payload files.
2. `nbk_backup_prepare` (before `dump_boot`) chooses and write-tests a persistent backup directory in this order:
   - directory of `$ZIPFILE` when it is persistent (not `/tmp`, `/sideload`, `/cache`): `<zip-dir>/NBKERNEL/backup`;
   - `/sdcard/NBKERNEL/backup`;
   - `/data/media/0/NBKERNEL/backup`;
   - or host-test override `NBK_BACKUP_DIR`.
   If none is writable, installation **aborts before `dump_boot`/any write**.
3. `dump_boot` unpacks the existing active boot image to `$BOOTIMG` (AK3 flow; no block write).
4. `nbk_backup_create` copies `$BOOTIMG` to `boot<slot>-<UTC timestamp>-<pid>.img`, computes source/destination SHA-256, checks size and hash equality, and writes sidecars `.sha256` and `.txt` (slot, block, source image, size, SHA-256, UTC timestamp). Any missing file/copy/hash/metadata failure calls `abort` **before `write_boot`**, so the boot partition is not modified.
5. Only after backup success does `write_boot` repack and write the active boot partition. No other partitions are written (no dtbo/vbmeta/DLKM payloads).

Installer output prints the backup file path and SHA-256. Keep the `.img`, `.sha256`, and `.txt` files somewhere persistent and copy them off-device too. Note: if the ZIP is stored on `/sdcard`, the backup is placed next to it under `NBKERNEL/backup`; verify the file exists and hash matches before rebooting.

## Restore procedure (owner-guided, not executed by agent/CI)

Preconditions: working recovery (e.g., the supplied TWRP/hybrid recovery image matching the device) or fastboot path, verified backup file, active slot known.

Before restore verify the backup hash on a host or recovery shell, for example:

```sh
sha256sum /sdcard/NBKERNEL/backup/boot_a-YYYYMMDD-HHMMSS-PID.img
# compare with the value in the matching .sha256 / .txt file and with the installer output
```

From a recovery shell with confirmed active slot and matching partition path (examples only; verify device/slot first, never guess):

```sh
# Example only for active slot _a; for _b use /dev/block/by-name/boot_b.
# Verify backup checksum and partition path BEFORE writing.
dd if=/sdcard/NBKERNEL/backup/boot_a-YYYYMMDD-HHMMSS-PID.img \
   of=/dev/block/by-name/boot_a bs=4096
sync
```

Alternative: fastboot restore of the exact same verified raw image (owner action only):

```sh
fastboot flash boot_a boot_a-YYYYMMDD-HHMMSS-PID.img   # use boot_b if active slot is _b
fastboot reboot                                        # only after verifying success
```

Do not restore an `_a` backup to `boot_b` or vice versa. Do not restore via `dtbo`, `vbmeta`, `super`, or userdata; this package never touches them. A TWRP/hybrid recovery-as-boot image is not a pristine HyperOS stock boot image; if you need a stock baseline, obtain a verified matching stock boot image for your exact ROM/slot.

## What backup does not cover

- It backs up only the active boot image unpacked by AK3 (`$BOOTIMG`), not userdata, vendor_boot, dtbo, vbmeta, or the inactive slot.
- It cannot guarantee Android data decryption/recovery compatibility; keep a matching ROM/recovery rollback path.
- Host tests prove ordering/fail-closed logic, not real `/sdcard`/busybox behavior on your recovery; verify the printed backup path/hash on device before rebooting.

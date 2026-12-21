# NBKERNEL packaging

> **Current compatibility phase:** overlay now includes `nbk-backup.sh` (mandatory verified boot backup after dump_boot and before write_boot), `packaging/configs/rosemary-android.config` is merged/validated in CI, and official KernelSU v3.3.2 is fetched/integrated and build-verified. Current installer/docs: `docs/FLASHING_GUIDE.md`, `docs/BACKUP_AND_RESTORE.md`, `docs/KERNELSU_INTEGRATION.md`. Status: **COMPILED — NOT DEVICE VALIDATED**.


This directory implements the host-side packaging, validation, and installer
customization for the experimental Xiaomi Redmi Note 10S (`rosemary`) /
MediaTek MT6785 / Linux 5.10 recovery ZIP. Nothing here flashes, reboots, or
writes a phone or block device.

## Package type and scope

The deliverable is an **AnyKernel3 recovery ZIP** built from the exact kernel
build outputs of the current successful workflow run:

`NBKERNEL-rosemary-5.10-<release>-recovery.zip`

It is not a Magisk module ZIP and not a KernelSU module/LKM ZIP. See
`docs/FLASHING_AND_RESTORE.md` for the distinction and restore procedure.

## Pinned upstream template

- Upstream: `osm0sis/AnyKernel3`
- Commit: `41f04bdb4ee30a44e429c2c1131d5e8bb32b15f1`
- Tarball URL: `https://codeload.github.com/osm0sis/AnyKernel3/tar.gz/41f04bdb4ee30a44e429c2c1131d5e8bb32b15f1`
- Tarball SHA-256: `792b37fec7d1221570a4f1deb777a2d2cb8261596b1465a70bd7abfb30e268a2`
- Upstream `LICENSE` SHA-256: `df6f65da47d459fdf2a2ef0eadb34f37d838befc91352b64a84f35507bea95cd`
- Upstream `META-INF/com/google/android/update-binary` SHA-256: `cf3ebe7183d5e3f25e9215cde7ef9dd956e836232a70f2a671891ab4889c7e7d`
- Upstream `tools/ak3-core.sh` SHA-256: `0544478d92865e2f16aab00676de475af8bbbb0abecea738716f4aea3f484c9b`

`packaging/scripts/fetch-anykernel3.sh` downloads that exact tarball, verifies
the tarball hash, extracts it to a fresh directory, and verifies the pinned
file hashes with `package.py validate-ak3`. Upstream template files are never
committed to this repository; CI fetches them reproducibly. Only NBKERNEL's
own overlay files live in `packaging/anykernel/`.

## ZIP layout (archive root, no enclosing directory)

| Entry | Purpose |
|---|---|
| `META-INF/com/google/android/update-binary` | pinned upstream AnyKernel3 installer entry point, unmodified |
| `META-INF/com/google/android/updater-script` | pinned upstream updater script, unmodified |
| `tools/` | pinned upstream AnyKernel3 helper scripts/binaries (`ak3-core.sh`, `busybox`, `magiskboot`, etc.), unmodified |
| `LICENSE` | pinned upstream AnyKernel3 license, retained verbatim |
| `anykernel.sh` | NBKERNEL installer properties and boot flow |
| `nbk-preflight.sh` | NBKERNEL fail-closed preflight checks |
| `banner` | generated NBKERNEL branding (optional Telegram line only if configured) |
| `version` | generated build/package metadata with `NOT TESTED` labels |
| `Image.gz-dtb` | real compiled kernel payload from the current successful build |

No `README.md`, `.github/`, `modules/`, `patch/`, `ramdisk/`, placeholder
files, dtbo/DTB override payloads, DLKM payloads, or kernel modules are
included in the ZIP. AnyKernel3 preserves the original boot image's ramdisk
and DTB sections via `magiskboot` repack; no speculative DTB/DTBO payload is
shipped.

## Installer behavior and fail-closed checks

`packaging/anykernel/anykernel.sh` sets:

- `do.devicecheck=1` with the single allowed identity `device.name1=rosemary`
  (LineageOS also lists aliases such as `rosemary_p`/`secret`; NBKERNEL
  intentionally rejects them).
- `do.modules=0`, `do.systemless=0`.
- `BLOCK=/dev/block/by-name/boot`, `IS_SLOT_DEVICE=1`,
  `SLOT_SELECT=active`.
- `RAMDISK_COMPRESSION=auto`.
- `PATCH_VBMETA_FLAG=0` so the original boot AVB flags are preserved and
  vbmeta/AVB is never patched or disabled.

After sourcing upstream `tools/ak3-core.sh` (which runs `setup_ak` and resolves
the active boot partition), `nbk-preflight.sh` runs **before** `dump_boot` and
`write_boot` (the first write). It aborts before any write when:

- device identity properties do not match `rosemary`;
- A/B slot handling is not enabled (`IS_SLOT_DEVICE != 1`);
- the resolved slot is missing or is not `_a`/`_b`;
- `BLOCK` is unresolved or its basename is not `boot<slot>` (for example an
  unslotted `boot` fallback, `vendor_boot`, or `init_boot` layout);
- the resolved boot partition path does not exist;
- `Image.gz-dtb` is missing, empty, or does not start with gzip magic `1f 8b`;
- unexpected partition payloads (`dtbo`, `dtb`, `vendor_dlkm`, `system_dlkm`,
  `recovery_dtbo`, etc.) are present in `$AKHOME`.

The installer prints an experimental warning, states that it does not create a
backup, prints the resolved boot target, and never reboots automatically.

## Boot-layout evidence

The target layout is based on auditable LineageOS device metadata for
`rosemary`, not on the Android version alone:

- Repository: `LineageOS/android_device_xiaomi_rosemary`
- Branch `lineage-24.0`, commit `5f6de9f809b13816687e946b0ff67b236ba3b5a3`
- `BoardConfig.mk` (SHA-256 `0ad223739d92dcdc63c33ea670c2b69433f02fd41931fa5d2590bf838af9d59c`):
  `AB_OTA_UPDATER := true`, `BOARD_USES_RECOVERY_AS_BOOT := true`,
  `BOARD_BOOT_HEADER_VERSION := 2`, `BOARD_INCLUDE_DTB_IN_BOOTIMG := true`,
  `BOARD_KERNEL_IMAGE_NAME := Image.gz`,
  `BOARD_KERNEL_SEPARATED_DTBO := true`,
  `BOARD_BOOTIMAGE_PARTITION_SIZE := 67108864`, `BOARD_AVB_ENABLE := true`.
- `rootdir/etc/fstab.mt6785` (SHA-256 `37d7392dfad833e88fe4293844e2ae5182b53bea6927cbaa81ba3e1f18a0073f`):
  `/dev/block/by-name/boot ... first_stage_mount,nofail,slotselect`;
  `/dev/block/by-name/dtbo` is a separate partition; no `vendor_boot` or
  `init_boot` fstab entry is present.

The compiled payload target is `Image.gz-dtb`, which the source's
`arch/arm64/Makefile` builds from `vmlinux scripts dtbs Image.gz`; DTBs
`mt6785.dtb` and `rosemary.dtb` are built from
`arch/arm64/boot/dts/mediatek/Makefile`. If `Image.gz-dtb` contains no
appended DTB bytes it equals `Image.gz`; this is recorded in `BUILD_INFO.txt`
(`payload_equals_image_gz`) and the payload is still required to pass ARM64
Image header and gzip integrity validation. The existing boot image's DTB
section (from `BOARD_INCLUDE_DTB_IN_BOOTIMG`) is preserved by AK3 repack, and
the separate `dtbo` partition is not touched.

This evidence proves the packaging target from source metadata; it does **not**
prove that the kernel boots or that hardware works on a phone.

## Generated dist files

`package.py build` produces in `--dist-dir`:

- `NBKERNEL-rosemary-5.10-<release>-recovery.zip`
- `Image`, `Image.gz`, `Image.gz-dtb`
- `dtbs/rosemary.dtb`, `dtbs/mt6785.dtb` (validated FDT headers)
- `kernel.config`, `System.map`
- `BUILD_INFO.txt` with source commit, kernel version/release, defconfig,
  toolchain, exact build commands, timestamps, AK3 pin, hashes, and truthful
  status labels
- `SHA256SUMS` covering every other file in `dist/` (including logs/metadata
  present at packaging time)
- copied build logs and metadata (`build.log`, baseline logs/config,
  `toolchain-info.txt`, `source-info.txt`, etc.) when present

Every build validates: ARM64 Image magic at offset `0x38`, gzip integrity and
optional trailing FDT validity, FDT magic/totalsize/offsets for both DTBs,
pinned AK3 file hashes, static installer/preflight rules, banner/version
content, clean archive root layout, forbidden entries, ZIP CRC via
`ZipFile.testzip()`, and SHA-256 manifest coverage.

## Local reproduction (host only)

Fetch template and run installer/packaging tests:

```sh
bash packaging/scripts/fetch-anykernel3.sh /tmp/nbk-ak3
bash packaging/tests/run_tests.sh
```

The tests use a synthetic dummy ARM64 header/FDT fixture only for packaging
logic tests and explicitly label it as not a real kernel. With real build
outputs in a directory containing the files listed above:

```sh
python3 packaging/scripts/package.py build \
  --build-dir /path/to/build-output \
  --ak3-dir /tmp/nbk-ak3 \
  --overlay-dir packaging/anykernel \
  --dist-dir /path/to/dist \
  --source-commit 2c84baa27eb6131c0314d4494f57980c12c0c5e8 \
  --kernel-release 5.10.214-NBKERNEL \
  --kernel-version 5.10.214 \
  --defconfig arch/arm64/configs/rosemary_defconfig \
  --compiler "<clang --version first line>" \
  --cross-compile "LLVM=1 LLVM_IAS=1 (clang --target=aarch64-linux-gnu via scripts/Makefile.clang)" \
  --toolchain-details "<toolchain summary>" \
  --build-command "<exact build commands>" \
  --build-timestamp <ISO-8601 UTC timestamp> \
  --ak3-commit 41f04bdb4ee30a44e429c2c1131d5e8bb32b15f1 \
  --ak3-tarball-sha256 792b37fec7d1221570a4f1deb777a2d2cb8261596b1465a70bd7abfb30e268a2
```

Then verify independently:

```sh
python3 packaging/scripts/package.py validate-zip \
  /path/to/dist/NBKERNEL-rosemary-5.10-5.10.214-NBKERNEL-recovery.zip \
  --expected-payload-sha256 <Image.gz-dtb sha256> \
  --expected-release 5.10.214-NBKERNEL
python3 packaging/scripts/package.py verify-checksums --dir /path/to/dist --file SHA256SUMS
(cd /path/to/dist && sha256sum -c SHA256SUMS)
```

## Host-side tests (`packaging/tests/run_tests.sh`)

The test suite uses mocked `getprop`, mocked partition paths in a temporary
directory, and stubbed AK3 `dump_boot`/`write_boot` functions. It never reads
or writes a phone partition. It currently passes 72 assertions covering:

- shell/Python syntax checks;
- happy-path active slot `_a` and `_b` resolution reaching the stubbed
  `dump_boot`/`write_boot` calls;
- wrong device identity, empty identity, missing partition, missing path,
  unslotted layout, slot/path mismatch, unsupported `_c` slot, and missing
  slot — all abort with no `dump_boot`/`write_boot` call;
- missing payload, non-gzip payload, and unexpected `dtbo` payload — all abort
  before writes;
- banner base branding, Telegram omitted when unset, valid URL/handle
  accepted, invalid injection/shell-metacharacter/http values rejected;
- pinned AnyKernel3 tarball fetch/verification;
- synthetic package build/dist layout, ZIP integrity, root layout, payload
  checksum verification, `SHA256SUMS` verification, and `NOT TESTED` labels;
- invalid ZIP structures (enclosing directory, missing `LICENSE`, missing
  payload, speculative `dtbo.img`, placeholder, injected banner line) and
  failed checksum cases.

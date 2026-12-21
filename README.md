# NBKERNEL

Maintainer: nbnadjm
Device: Xiaomi Redmi Note 10S (rosemary), MediaTek MT6785
Target: Linux 5.10 (pinned `5.10.214`)
Status: **COMPILED — NOT DEVICE VALIDATED** (`DEVICE BOOT TEST: NOT TESTED`, `HARDWARE VALIDATION: NOT TESTED`, `KERNELSU RUNTIME: NOT TESTED`). Do not label any artifact "READY TO FLASH".

NBKERNEL adapts a genuine Linux 5.10 kernel for rosemary while preserving existing drivers/features and documenting every compatibility change. Built artifacts include Android compatibility configuration (Binder/BinderFS/ashmem/TMPFS/EXT4/fscrypt/fsverity/dm-verity/dm-crypt/modules/kprobes/netfilter/crypto), official KernelSU v3.3.2 integration, and a mandatory verified boot backup before installer writes.

## Safety and release policy

- CI only builds/tests on GitHub-hosted runners and uploads artifacts. It never flashes, reboots, sideloads, or modifies any phone/partition.
- Compilation and host package tests do not prove boot, Android 17/hardware runtime, vendor-module loading, or KernelSU runtime. Those remain `NOT TESTED` until owner-led device evidence exists.
- Release status without real phone tests remains `COMPILED — NOT DEVICE VALIDATED`; never "READY TO FLASH".
- Keep a verified matching stock boot image/recovery rollback path. The installer writes a raw boot backup to persistent storage and aborts before writing if backup cannot be created and SHA-256 verified.
- Preserve upstream copyright/license notices. Do not commit proprietary blobs, keys, tokens, ROM/boot images, or private device data.
- Work stays on `opencode/rosemary-5.10-work`; no force-push, no history rewrite, no automatic merge to `main`, no automatic GitHub Release/Telegram.

## Required documentation

- [Mandatory compatibility and release plan](docs/NBKERNEL_ANDROID_COMPATIBILITY_AND_RELEASE.md)
- [Arabic session report](docs/CHAT_REPORT.md)
- [Android compatibility](docs/ANDROID_COMPATIBILITY.md)
- [Device tree / DTB / DTBO audit](docs/DEVICE_TREE_AUDIT.md)
- [Official KernelSU integration](docs/KERNELSU_INTEGRATION.md)
- [Hardware support audit](docs/HARDWARE_SUPPORT.md)
- [Boot image analysis](docs/BOOT_IMAGE_ANALYSIS.md)
- [Build and validation record](docs/BUILD_VALIDATION.md)
- [Backup and restore](docs/BACKUP_AND_RESTORE.md)
- [Installation guide](docs/FLASHING_GUIDE.md)
- [Release checklist](docs/RELEASE_CHECKLIST.md)
- [Known issues](docs/KNOWN_ISSUES.md)
- [Sources and licenses](docs/SOURCES.md) / [SOURCES.md](SOURCES.md) / [manifest/sources.json](manifest/sources.json)
- [Changelog](docs/CHANGELOG.md)

Historical phase documents retained for provenance: [`docs/FLASHING_AND_RESTORE.md`](docs/FLASHING_AND_RESTORE.md), [`docs/BUILD_AND_VALIDATION.md`](docs/BUILD_AND_VALIDATION.md), [`docs/ROSEMARY_COMPATIBILITY.md`](docs/ROSEMARY_COMPATIBILITY.md), [`docs/MT6785_REFERENCE_DIFF.md`](docs/MT6785_REFERENCE_DIFF.md). Where they conflict with the current docs above, the current documents and latest CI evidence take precedence.

## Build and validation

Workflow: [`.github/workflows/build-5.10.yml`](.github/workflows/build-5.10.yml) (manual dispatch or push changing workflow/manifest/packaging/kernel).

1. **packaging-tests**: host tests (87 checks) for ZIP/packaging/branding, installer preflight/device rejection, mandatory backup order/failure, effective config (including `CONFIG_MTK_SCP` rejection), reviewed weak-export patch guards, pinned KernelSU provenance, and boot v2/DTBO/FDT structural parsing.
2. **build-legacy**: verifies pinned kernel commit `2c84baa27eb6131c0314d4494f57980c12c0c5e8`, records compiler/env, fetches official KernelSU `v3.3.2@fdd2012b...` with full history/tarball hash verification, builds clean baseline `5.10.214-Genesis`, applies reviewed `packaging/patches/0001-mtk-weak-stub-export-guards.patch` to `mtk_stubs.c`, integrates KernelSU hooks (idempotence checked), merges `packaging/configs/rosemary-android.config` (with `# CONFIG_MTK_SCP is not set`) + `CONFIG_LOCALVERSION="-NBKERNEL"`, validates effective config, rebuilds `5.10.214-NBKERNEL`, asserts KernelSU/preinit/symbols and DTB/Image/boot layout evidence.
3. **package-recovery**: fetches pinned AnyKernel3 `41f04bdb...`, builds recovery ZIP from exact outputs, revalidates config/KernelSU metadata/ZIP/checksums/layout, uploads recovery ZIP + logs + `BUILD_INFO.txt`.
4. **validation-summary**: publishes PASS/FAIL/NOT TESTED table and artifact.

Local host tests (no phone, requires network unless fixture dirs supplied):

```sh
bash packaging/tests/run_tests.sh
# optional offline fixtures:
# NBK_TEST_AK3_DIR=/path/to/ak3 NBK_TEST_KSU_DIR=/path/to/KernelSU bash packaging/tests/run_tests.sh
```

## Installer behavior (only when owner chooses, after reading docs)

- Recovery ZIP `NBKERNEL-rosemary-5.10-5.10.214-NBKERNEL-recovery.zip` is rosemary-only, A/B active-slot (`boot_a`/`boot_b`) only, fail-closed.
- Preflight checks device identity, slot/partition layout, gzip payload and rejects unexpected dtbo/DLKM payloads before any write.
- Backup directory selected/verified before unpacking; raw active boot image copied/verified after `dump_boot` and before `write_boot` with `.img`, `.sha256`, `.txt` outputs; any failure aborts before boot write.
- No ramdisk patches, no dtbo/vbmeta/userdata/DLKM writes; `PATCH_VBMETA_FLAG=0`. No KernelSU manager APK is bundled.
- Read [`docs/FLASHING_GUIDE.md`](docs/FLASHING_GUIDE.md) and [`docs/BACKUP_AND_RESTORE.md`](docs/BACKUP_AND_RESTORE.md) before any owner testing.

## Outputs

CI artifacts: `NBKERNEL-5.10-build-<run>`, `NBKERNEL-rosemary-5.10-recovery-<run>`, `NBKERNEL-5.10-packaging-tests-<run>`, `NBKERNEL-5.10-package-log-<run>`, `NBKERNEL-5.10-validation-summary-<run>`. Latest run URL, ZIP size/SHA-256 and results are recorded in `docs/CHAT_REPORT.md` and `docs/BUILD_VALIDATION.md` after completion. Download artifacts from the Actions run page (GitHub login may be required); verify `SHA256SUMS` / `BUILD_INFO.txt` before any use.

Maintainer branding: nbnadjm. Optional `NBKERNEL_TELEGRAM_CHANNEL` (public `https://t.me/...` or `@handle`) adds a banner line; unset omits it; invalid values fail packaging. No Telegram messages are sent automatically.

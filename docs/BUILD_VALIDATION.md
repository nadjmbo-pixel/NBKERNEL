# Build & Validation Record

Status truth: **COMPILED — NOT DEVICE VALIDATED**. Device boot, hardware, Android 17/KernelSU runtime, vendor module loading and real recovery backup/restore are `NOT TESTED`.

## Pipeline (`.github/workflows/build-5.10.yml`)

Pinned sources/tools: kernel `Youffx/android_kernel_xiaomi_mt6785_5.10@2c84baa27eb6131c0314d4494f57980c12c0c5e8` (5.10.214), Android Clang r522817 (`LLVM=1 LLVM_IAS=1`, `ARCH=arm64`, `O=out`, `LOCALVERSION=""`), AnyKernel3 `41f04bdb...` (tarball SHA-256 `792b37fe...`), official KernelSU `v3.3.2@fdd2012b811825045f757d6dc502707558f140f7` with full history/commit count 2767/tarball SHA-256, `ubuntu-22.04` runner. Compiler, runner OS/arch, tool versions, fragment hash and KernelSU pins are recorded in `toolchain-info.txt` / `env-info.txt`.

Jobs:

1. **packaging-tests** — runs `packaging/tests/run_tests.sh` (host only, no phone): shell/Python syntax; mock AnyKernel3 installation flow for rosemary slot `_a/_b`; wrong/empty device rejection; missing partition/slot/layout/payload/format rejection; unexpected dtbo payload rejection; **backup ordering test** (`dump_boot` -> verified backup -> `write_boot`); unwritable backup directory rejection before `dump_boot`; empty dumped boot rejection after `dump_boot` and before `write_boot`; effective-config validator (including rejecting `CONFIG_MTK_SCP`/`CONFIG_RPMSG_MTK_SCP`); reviewed MTK weak-export patch guard check; pinned KernelSU source provenance/version/license validation and wrong-commit rejection; unpinned kernel-tree rejection; synthetic boot v2 + DTBO + FDT parser positive/negative tests; synthetic AnyKernel3 ZIP build/validate; tampered ZIP/banner/checksum rejection; banner/Telegram safety tests. All 87 tests must pass.
2. **build-legacy** — verifies pinned source commit and gitlink, records env/toolchain, fetches/verifies pinned KernelSU, builds **clean baseline** `5.10.214-Genesis` first, then applies the reviewed patch `packaging/patches/0001-mtk-weak-stub-export-guards.patch` (SHA-256 `02d9cf0d5acbec2cdda442b1a59c85bc65fcea45742f9375f3c2799f1a30a1ca`) with `git apply --check`/`git apply` and logs diff/hash to `build-output/mtk-export-guard.log`, integrates KernelSU hooks (checked twice for idempotence), merges `packaging/configs/rosemary-android.config` (which explicitly disables `CONFIG_MTK_SCP`) + `CONFIG_LOCALVERSION="-NBKERNEL"`, runs `olddefconfig`, validates effective config (`package.py validate-config`), rebuilds `5.10.214-NBKERNEL`. Asserts KernelSU log lines/version 32767/manager package/preinit runner/symbols/strings and DTB/Image/boot-fixture structural layout. Uploads `NBKERNEL-5.10-build-<run>`.
3. **package-recovery** — downloads exact build outputs, revalidates effective config and KernelSU evidence, fetches/validates pinned AnyKernel3, builds and validates the recovery ZIP/dist (`package.py build`), explicit re-verification (`validate-zip`, `verify-checksums`, `sha256sum -c`, `unzip -t`, ZIP entry listing, `BUILD_INFO.txt` KernelSU + NOT TESTED labels, `nbk-backup.sh` presence). Uploads `NBKERNEL-rosemary-5.10-recovery-<run>` and `package.log`.
4. **validation-summary** — writes PASS/FAIL/NOT TESTED table to job summary and artifact, with explicit NOT TESTED rows for phone boot, Android 17/hardware, KernelSU runtime, vendor 4.19 modules, real backup/restore. Release status is `COMPILED - NOT DEVICE VALIDATED` when CI passes, never "READY TO FLASH".

## What CI proves and does not prove

- Proves: pinned sources fetched, baseline then NBKERNEL compile, effective config contains required Android/KernelSU symbols and keeps `CONFIG_MTK_SCP`/`CONFIG_RPMSG_MTK_SCP` disabled, reviewed weak-export guard patch applies cleanly and avoids duplicate `__crc_*` exports under `CONFIG_MODVERSIONS=y`, KernelSU source/hook/version/preinit/symbol evidence, built ARM64 image/DTB structural validity, ZIP/installer static and host mock behavior including device rejection and backup-before-write logic, deterministic checksums.
- Does **not** prove: booting on rosemary, display/touch/GPU/camera/audio/modem/Wi-Fi/BT/USB/storage/sensors/charging/thermal/suspend, Android 17 userspace/Binder runtime, KernelSU manager/runtime, F2FS/fscrypt/dm-verity mount, vendor module ABI loading, actual magiskboot repack on device, or real backup/restore. These are `NOT TESTED`.
- The AnyKernel3 template tools shipped upstream are 32-bit ARM ELF and are not executed directly on x86_64 CI; host tests use a mock AK3 flow and `package.py` has a Python boot v2/DTBO/FDT structural parser + synthetic fixtures.

## Latest CI runs

- New phase run: see `docs/CHAT_REPORT.md` and Actions run for commit `2ae3b96` (and final docs/manifest commit); results/artifacts/ZIP size/SHA-256 are recorded there after completion.
- Prior phase baseline/package evidence (historical, no KSU/Binder/backup): Actions run `50836331748`, commit `024ff85`, artifacts `NBKERNEL-rosemary-5.10-recovery-4` etc. Its ZIP is historical and not approved for installation under the new plan.

Always verify downloaded artifacts against `SHA256SUMS` and `BUILD_INFO.txt`; never treat a build artifact as "READY TO FLASH".

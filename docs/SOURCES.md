# NBKERNEL source inventory (docs copy; mirrored at repository root `SOURCES.md` and `manifest/sources.json`)

Reviewed: 2026-12-21. These are pinned upstreams; copyright/license remains with their authors. No proprietary blobs, firmware images, KernelSU manager APK, or upstream trees are committed to this repository.

## Kernel source repositories

| Purpose | Repository | Ref | Observed commit | Status |
|---|---|---|---|---|
| MT6785 Linux 5.10 (active) | https://github.com/Youffx/android_kernel_xiaomi_mt6785_5.10 | legacy | `2c84baa27eb6131c0314d4494f57980c12c0c5e8` | Pinned; Linux 5.10.214 (`COPYING`: GPL-2.0 WITH Linux-syscall-note); per-file vendor notice audit pending |
| MT6785 Linux 5.10 GKI | https://github.com/Youffx/android_kernel_xiaomi_mt6785_5.10 | gki | `2b2df54cc5d2cc77cf3c4d9c152301c4a6f0f102` | Alternative; not active |
| Rosemary device reference | https://github.com/Youffx/kernel_xiaomi_rosemary | main | `79def611adf250e663835762febb1e2d76897b83` | Reference only; not active |

## Youffx/Youffx tooling audit (master)

| Path | Purpose | NBKERNEL decision |
|---|---|---|
| `.github/workflows/gki2.yml` | 5.10 legacy + GKI build recipe | Archived as `upstream-reference/Youffx-gki2-reference.yml.txt`; not executable. NBKERNEL has its own build-only workflow. |
| `.github/workflows/5_10.yml` | Pushes kernel history to another repo using PAT + force-push | Excluded (unsafe migration workflow). |
| `configs/builds.json` | Multiple Rosemary build profiles | Reviewed, not copied as active config. |
| `scripts/smart_resolve.py` | Heuristic merge-conflict resolver | Not copied/run. |
| `builder/reporter.py` | Telegram build progress reporter | Not copied (requires bot credentials). |
| `sukisu/*.patch` | SukiSU patches for Linux 4.19 | Excluded from 5.10 port. |
| `Cloud/*` | ROM porting/flashing notes | Excluded. |
| General workflows | Multi-branch automation | Not imported wholesale. |

## Pinned packaging / integration sources

| Purpose | Repository / source | Ref / commit | Verification / role |
|---|---|---|---|
| AnyKernel3 recovery template | https://github.com/osm0sis/AnyKernel3 | `41f04bdb4ee30a44e429c2c1131d5e8bb32b15f1` | Fetched in CI by `fetch-anykernel3.sh`; tarball SHA-256 `792b37fec7d1221570a4f1deb777a2d2cb8261596b1465a70bd7abfb30e268a2`; upstream LICENSE in ZIP (`df6f65da47d459fdf2a2ef0eadb34f37d838befc91352b64a84f35507bea95cd`); `update-binary` (`cf3ebe7183d5e3f25e9215cde7ef9dd956e836232a70f2a671891ab4889c7e7d`) and `tools/ak3-core.sh` (`0544478d92865e2f16aab00676de475af8bbbb0abecea738716f4aea3f484c9b`) verified; tools binaries retain own upstream provenance/licenses. |
| Official KernelSU | https://github.com/tiann/KernelSU (`https://github.com/tiann/KernelSU.git`) | Tag `v3.3.2`, commit `fdd2012b811825045f757d6dc502707558f140f7`, full-history commits `2767` -> version `32767` | Fetched in CI with full git history by `fetch-kernelsu.sh`; tarball (codeload at pinned commit) SHA-256 `c0353b8e77ac24b80dc8cc6ef2c6f3210b3b753d25dd54a769ffd27650578a05`; root `LICENSE` `3972dc9744f6499f0f9b2dbf76696f2ae7ad8af9b23dde66d6af86c9dfb36986`; `kernel/LICENSE` GPL-3.0 `8177f97513213526df2cf6184d8ff986c675afb514d4e68a404010521b880643`; `kernel/Kconfig` `411ed68b...`, `kernel/Kbuild` `e113447f...`, `kernel/setup.sh` `7bacc8eb...`, `kernel/Makefile` `8d636c15...`. Reviewed integration mirrors `setup.sh`; see `docs/KERNELSU_INTEGRATION.md`. |
| Android Clang toolchain | https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86 `refs/heads/main/clang-r522817.tar.gz` | `clang-r522817` (Clang 18.0.1 reported in CI) | Downloaded in CI; archive SHA-256 recorded in build artifact `toolchain-info.txt`; `LLVM=1 LLVM_IAS=1`. |
| NBKERNEL reviewed MTK weak-export patch | `packaging/patches/0001-mtk-weak-stub-export-guards.patch` (repository-local) | SHA-256 `02d9cf0d5acbec2cdda442b1a59c85bc65fcea45742f9375f3c2799f1a30a1ca` | Applied in CI after clean baseline with `git apply --check`/`git apply`; guards weak `EXPORT_SYMBOL` stubs in `drivers/misc/mediatek/mtk_stubs.c` when `SND_SOC_MEDIATEK`, `MTK_TRUSTED_MEMORY_SUBSYSTEM` or `MTK_CLKBUF_V1` real providers are built-in; file remains GPL-2.0 per its SPDX header. |
| Rosemary boot-layout metadata | https://github.com/LineageOS/android_device_xiaomi_rosemary | `lineage-24.0`, `5f6de9f809b13816687e946b0ff67b236ba3b5a3` | Read-only evidence: A/B slots, recovery-as-boot, boot v2, separate dtbo, boot 64 MiB. |

## Supplied firmware evidence (owner-provided, never committed)

| Item | Evidence |
|---|---|
| ROM archive | `HyperOS_Rosemary_OS4.0.8.XBNMIXM.D02_hybrid_Recovery.zip` (owner link `https://pixeldrain.com/u/ehTLYPRF`); parsed/extracted locally only under `/tmp`, not in repo |
| `boot.img` | 67,108,864 bytes, SHA-256 `db3bae0657adb85edabf517e77ed586b3839d889ee45997260ab9bc9d288c65f`; W4xOne TWRP/hybrid recovery-as-boot, boot v2, page 2048, header 1660; kernel/ramdisk/dtb section hashes in `docs/BOOT_IMAGE_ANALYSIS.md` |
| `dtbo.img` | 8,388,608 bytes, SHA-256 `557087d0a6aa056cbc2e0283a06764dea71764298c5d763633b620efc5515c6e`; DTBO table entry FDT SHA-256 `278566f972847449c1db20d01270c5c80c7521885f8a3beaea23a29bb3c90b44` = built 5.10 `rosemary.dtb` |
| Stock embedded 4.19 config / ramdisk / vendor | Analyzed locally for Android config, fstab, ueventd, vintf, `/vendor/lib/modules` vermagic `4.19.191-perf-g83a4fd2b1ed4`; no blobs committed |

## Verified observations

- Pinned kernel `2c84...` is Linux 5.10.214, defconfig `rosemary_defconfig` with `CONFIG_LOCALVERSION="-Genesis"`; `COPYING` is GPL-2.0 WITH Linux-syscall-note; MTK/DTS headers carry SPDX GPL-2.0 and MediaTek notices.
- Pinned 5.10 baseline disabled Binder/BinderFS/ashmem/TMPFS/EXT4/fscrypt/fsverity/modules/kprobes/quota/FUSE/overlay/PSI/CGROUP_FREEZER/CGROUP_BPF/netfilter/crypto options; NBKERNEL merges `packaging/configs/rosemary-android.config` after baseline and validates effective config; see `docs/ANDROID_COMPATIBILITY.md`.
- Built 5.10 `rosemary.dtb` (50,448 bytes) is bit-identical to stock `dtbo.img` entry/stock boot appended overlay; built `mt6785.dtb` differs from stock boot base FDT; built `Image.gz-dtb` has no appended DTBs because 5.10 lacks `CONFIG_BUILD_ARM64_APPENDED_DTB_IMAGE*` Kconfig symbols.
- Removed `sukisu/*.patch` remains excluded; official KernelSU v3.3.2 is integrated via pinned hooks and verified in CI (compile evidence only; runtime NOT TESTED).
- Mitigation for `CONFIG_MODVERSIONS=y` duplicate weak/real exports: CI applies the reviewed `mtk_stubs.c` guard patch above and disables mainline `CONFIG_MTK_SCP` (not supported on MT6785, duplicates legacy `scp_ipi_send`); legacy `CONFIG_MTK_TINYSYS_SCP_SUPPORT=y` is retained and no driver is deleted. See `docs/ANDROID_COMPATIBILITY.md` and `docs/KNOWN_ISSUES.md`.
- Prior run `50836331748` (commit `024ff85`, before compatibility phase) built baseline/then NBKERNEL and old ZIP; its artifacts are historical and not approved for installation under the new plan. Current compatibility run results are recorded in `docs/CHAT_REPORT.md` and `docs/BUILD_VALIDATION.md`.

## Pending

- Owner-led device boot/hardware/Android 17/KernelSU runtime/module/backup-restore validation remains `NOT TESTED`.
- Pristine matching stock HyperOS boot image verification remains pending (supplied boot is TWRP/hybrid recovery-as-boot).
- Full per-file/vendor license and notice review of pinned kernel and packaging binaries remains pending.
- 5.10 ABI compatibility for stock 4.19 vendor modules is not claimed; do not copy vendor blobs/modules.

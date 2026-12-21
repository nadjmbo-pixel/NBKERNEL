# NBKERNEL source inventory

Reviewed: 2026-12-21. These are candidate upstreams, not ownership or permission to redistribute code.

## Kernel source repositories

| Purpose | Repository | Ref | Observed commit | Status |
|---|---|---|---|---|
| MT6785 Linux 5.10 | https://github.com/Youffx/android_kernel_xiaomi_mt6785_5.10 | legacy | 2c84baa27eb6131c0314d4494f57980c12c0c5e8 | Primary build candidate; audit required |
| MT6785 Linux 5.10 GKI | https://github.com/Youffx/android_kernel_xiaomi_mt6785_5.10 | gki | 2b2df54cc5d2cc77cf3c4d9c152301c4a6f0f102 | Alternative GKI candidate |
| Rosemary device reference | https://github.com/Youffx/kernel_xiaomi_rosemary | main | 79def611adf250e663835762febb1e2d76897b83 | Device reference; kernel base unverified |

## Youffx/Youffx tooling audit

Repository: https://github.com/Youffx/Youffx (master)

| Path | Purpose | NBKERNEL decision |
|---|---|---|
| .github/workflows/gki2.yml | 5.10 legacy + GKI build recipe | Archived as upstream-reference/Youffx-gki2-reference.yml.txt; not executable. NBKERNEL has its own build-only workflow. |
| .github/workflows/5_10.yml | Pushes a kernel source history to another repository using a PAT and force-push | Excluded. It is a repository migration workflow, not a kernel build workflow; unsafe to reuse as-is. |
| configs/builds.json | Multiple Rosemary build profiles | Reviewed; profiles point to kernel_xiaomi_rosemary branches and KernelSU setup variants. Not copied as active config because they are not verified 5.10 configurations. |
| scripts/smart_resolve.py | Heuristic merge-conflict resolver | Not copied or run. It can rewrite conflict regions automatically; test separately before considering use. |
| builder/reporter.py | Telegram build progress reporter | Not copied. It requires bot credentials and is not needed for reproducible build; avoid adding unnecessary secret-handling code. |
| sukisu/*.patch | SukiSU compatibility patches specifically documented for Linux 4.19 | Excluded from 5.10 port. Their README explicitly says 5.10+ does not need those 4.19 patches; never apply them to 5.10. |
| Cloud/* | ROM porting notes and MTK utility installer | Excluded from kernel build. Contains ROM/partition/flash procedures and is not a kernel driver source. |
| .github/workflows/build.yml, cherry.yml, gen.yml, run.yml | General/multi-branch build and automation workflows | Not imported wholesale; inspect individually for source branch, secrets, release, and device compatibility before adapting. |

## Historical repository observations
- MT6785 5.10 repository exposes base, gki, and legacy branches.
- legacy contains arch/arm64/configs/rosemary_defconfig.
- gki contains rosemary_gki_defconfig.
- The separate rosemary tree has multiple branches and rosemary_defconfig; its default branch is not assumed to be Linux 5.10.
- GitHub license metadata reports Other/NOASSERTION for candidate kernel repositories. Inspect actual COPYING/LICENSE/NOTICE files and history.

## Transfer policy
Large upstream kernel trees are fetched at pinned commits during CI instead of duplicating complete Git histories here. Any later source import must preserve original notices and be justified by compatibility audit.

## Additional pinned sources for packaging

| Purpose | Repository | Ref | Observed commit | Evidence / role |
|---|---|---|---|---|
| AnyKernel3 recovery template | https://github.com/osm0sis/AnyKernel3 | master | `41f04bdb4ee30a44e429c2c1131d5e8bb32b15f1` | Fetched reproducibly in CI via `packaging/scripts/fetch-anykernel3.sh`; tarball SHA-256 `792b37fec7d1221570a4f1deb777a2d2cb8261596b1465a70bd7abfb30e268a2`. Upstream `LICENSE` retained verbatim in ZIP (`df6f65da47d459fdf2a2ef0eadb34f37d838befc91352b64a84f35507bea95cd`). Upstream files are not committed; `package.py` verifies pinned hashes. |
| Rosemary boot-layout metadata | https://github.com/LineageOS/android_device_xiaomi_rosemary | lineage-24.0 | `5f6de9f809b13816687e946b0ff67b236ba3b5a3` | `BoardConfig.mk` (SHA-256 `0ad223739d92dcdc63c33ea670c2b69433f02fd41931fa5d2590bf838af9d59c`) and `rootdir/etc/fstab.mt6785` (SHA-256 `37d7392dfad833e88fe4293844e2ae5182b53bea6927cbaa81ba3e1f18a0073f`) are inspected read-only as packaging evidence: A/B slots (`AB_OTA_UPDATER := true`, `slotselect`), recovery-as-boot, boot header v2, `BOARD_INCLUDE_DTB_IN_BOOTIMG := true`, `BOARD_KERNEL_IMAGE_NAME := Image.gz`, separate `dtbo`, boot partition size `67108864`. No stock HyperOS boot image was supplied/inspected. |

## Verified observations
- MT6785 5.10 legacy pinned commit `2c84baa27eb6131c0314d4494f57980c12c0c5e8` is Linux `5.10.214` (`VERSION=5`, `PATCHLEVEL=10`, `SUBLEVEL=214`), defconfig `arch/arm64/configs/rosemary_defconfig` with `CONFIG_LOCALVERSION="-Genesis"` and `CONFIG_LOCALVERSION_AUTO` not set.
- `arch/arm64/configs/rosemary_defconfig` selects `CONFIG_MTK_PLATFORM="mt6785"`, `CONFIG_ARCH_MTK_PROJECT="rosemary"`, MTK display/touch/camera/audio/GPU/modem/connectivity/USB/UFS/battery/thermal/sensor drivers. It does **not** explicitly enable `CONFIG_ANDROID_BINDER_IPC` or `CONFIG_ASHMEM` (defaults `n`), and has no KernelSU symbols. See `docs/ROSEMARY_COMPATIBILITY.md`.
- Pinned `arch/arm64/boot/dts/mediatek/Makefile` builds `mt6785.dtb` and `rosemary.dtb`; `rosemary.dts` includes `mediatek/rosemary/cust.dtsi` and device-specific touch/fingerprint/camera/audio `.dtsi` files. `Image.gz-dtb` depends on `scripts dtbs Image.gz`.
- Pinned tree `COPYING` states `GPL-2.0 WITH Linux-syscall-note`; inspected MTK/DTS headers use `SPDX-License-Identifier: GPL-2.0` with MediaTek copyright notices. A full per-file/vendor notice audit remains pending.
- Four secondary reference files from `Youffx/Youffx@master:.github/mt6785/` were diffed against the pinned 5.10 files and rejected; see `docs/MT6785_REFERENCE_DIFF.md`. No reference kernel file was copied.
- Do not apply `sukisu/*.patch` (4.19-specific) to Linux 5.10. Pinned 5.10 source contains no KernelSU integration/hooks.
- CI run `50836331748` (run #4, commit `024ff85`) built baseline `5.10.214-Genesis` and branded `5.10.214-NBKERNEL` on `ubuntu-22.04` with Android Clang r522817, `LLVM=1 LLVM_IAS=1`; the baseline vs branded `kernel.config` diff was exactly the single `CONFIG_LOCALVERSION` line. Effective config confirms `# CONFIG_ANDROID_BINDER_IPC is not set`, `# CONFIG_ASHMEM is not set`, `# CONFIG_MODULES is not set`. `Image.gz-dtb` had 0 appended DTB bytes; see `docs/BUILD_AND_VALIDATION.md` for hashes and artifacts.

## Pending
- Full per-file/vendor license and notice review of the pinned kernel tree and upstream packaging binaries.
- Inspect an exact matching stock HyperOS/Android boot image (supplied by maintainer) to confirm boot header/ramdisk/DTB format and recovery compatibility; no such image was inspected yet.
- Resolve Android Binder/ashmem configuration review (`CONFIG_ANDROID_BINDER_IPC` / `CONFIG_ASHMEM` absent from defconfig) and any other requirements for the maintainer's ROM/userspace.
- Runtime device validation (boot, display, touch, camera, audio, GPU, modem/Wi-Fi/BT, USB, storage, sensors, charging, thermal, suspend, battery) remains with maintainer-led testing and a verified rollback path. Compilation and host-side package tests do not prove boot or hardware support.
- KernelSU integration is not present; the package does not provide or preserve KernelSU root.

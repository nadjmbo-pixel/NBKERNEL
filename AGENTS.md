# OpenCode instructions — NBKERNEL

Read this file and SOURCES.md before making changes.

## Mission
Port and validate a genuine Linux 5.10 kernel for Xiaomi Redmi Note 10S (rosemary, MediaTek MT6785). This is a real kernel port, not a cosmetic version-string change. The eventual local version should identify as NBKERNEL, maintained by nbnadjm.

## Device baseline
- Device: Xiaomi Redmi Note 10S; codename rosemary; SoC MediaTek MT6785.
- Known working kernel: Linux 4.19.325-Dominance-lineage.
- Maintainer-reported environment: Android 17 / HyperOS OS4.0.8.0.XBNMIXM; KernelSU root.
- First target: Linux 5.10. Do not jump to 6.1 or 6.6.

## Mandatory rules
1. Never flash, fastboot flash, sideload, reboot to bootloader, or write any phone partition. Build and inspect artifacts only.
2. Never delete or overwrite the known-working 4.19 kernel or recovery files.
3. Compile success is not proof of boot or hardware support.
4. Never fabricate drivers, device-tree nodes, configs, test results, or provenance.
5. Do not remove hardware features to make a build pass. Audit display, touch, camera, audio, GPU/Mali, modem/connectivity, storage, sensors, charging, battery, thermal, and power support.
6. Preserve upstream copyright headers and notices. Check actual license files before copying or redistributing. GitHub metadata currently says Other/NOASSERTION; this is not permission to relicense or bulk-copy.
7. Never commit secrets, signing keys, proprietary vendor blobs, or private device data.
8. Keep changes small, documented, and reversible. Use separate commits.
9. Do not silently change project name, owner, or default branch.
10. CI may build the kernel and produce a device-specific recovery-flashable ZIP as a downloadable artifact only when every gate in FLASHABLE_ZIP_RUNBOOK.md passes. Never flash or modify a phone, auto-publish a Release, or send automatic Telegram messages.

## Candidate sources
- Primary MT6785 Linux 5.10: https://github.com/Youffx/android_kernel_xiaomi_mt6785_5.10
  - Branch legacy, commit 2c84baa27eb6131c0314d4494f57980c12c0c5e8.
  - arch/arm64/configs/rosemary_defconfig exists.
- Alternative GKI: same repository, branch gki, commit 2b2df54cc5d2cc77cf3c4d9c152301c4a6f0f102.
  - rosemary_gki_defconfig exists; do not assume GKI and legacy are interchangeable.
- Device reference: https://github.com/Youffx/kernel_xiaomi_rosemary
  - main at observed commit 79def611adf250e663835762febb1e2d76897b83.
  - Contains rosemary_defconfig, but kernel base must be verified before use.
- CI reference: https://github.com/Youffx/Youffx/blob/master/.github/workflows/gki2.yml. Reference only; do not blindly copy its release, Telegram, or packaging behavior.

## Required engineering sequence
### 1. Inventory
Fetch pinned trees in CI or a temporary workspace. Record commits, kernel version, compiler, and licenses. Inspect Makefile, rosemary_defconfig, DTS/DTB, MediaTek platform directories, and build scripts. Compare 5.10 with the known 4.19 rosemary source. Do not copy the entire 4.19 tree into 5.10.

### 2. Compatibility audit
Create a driver matrix with subsystem, 5.10 source path, 4.19 reference path, required adaptation, license, status, and test evidence. Audit MTK platform/clock/reset/PMIC; display/panel/DSI/touch; Mali GPU/vendor interfaces; camera/ISP/sensors; audio/codec; modem/Wi-Fi/Bluetooth/USB; storage/filesystems; battery/charging/thermal/power; Android binder/ashmem equivalents; KernelSU hooks.

### 3. Build baseline
Start with the verified MT6785 5.10 legacy branch and rosemary_defconfig. Build the unmodified baseline first. Fix root causes, not symptoms. Only after a clean baseline introduce NBKERNEL local-version branding. Pin a compiler after verifying source requirements.

### 4. Validation
Validate image/DTB outputs and config. Check module ABI and symbols where relevant. Clearly distinguish compile checks from runtime checks. Runtime boot and hardware validation require maintainer-led testing and a safe rollback plan; never perform those actions.

## First task
Inspect current repository and pinned upstream metadata. Verify the candidate 5.10 legacy branch contains expected rosemary config and MT6785 support. Produce an audit report before driver migration. Do not bulk-copy files.


## Additional audit of Youffx/Youffx
The upstream gki2 workflow is archived for reference at upstream-reference/Youffx-gki2-reference.yml.txt and must not be enabled as-is: it creates flash ZIPs/releases and Telegram notifications. NBKERNEL must build its own audited AnyKernel3 package under FLASHABLE_ZIP_RUNBOOK.md; CI may upload the validated recovery ZIP as an artifact but must not publish Releases or send Telegram messages automatically.

Do not import the upstream 5_10.yml: it force-pushes repository history using a personal access token and is not a build workflow. Do not apply sukisu 4.19 patches to Linux 5.10. Do not use Cloud ROM flashing/partition instructions as kernel build steps. See SOURCES.md for the full audit and reasons for excluded tooling.


## Flashable recovery package

Read FLASHABLE_ZIP_RUNBOOK.md completely before implementing packaging. The intended primary install package is a device-checked AnyKernel3 recovery ZIP, built from the exact successful rosemary kernel build. Generate it only after the actual boot-image format, partition target, slot behavior, and recovery compatibility are evidenced. If those facts are unknown, block ZIP generation rather than guessing.

Do not call an AnyKernel3 recovery ZIP a Magisk module or KernelSU module. Treat Magisk's module installer, KernelSU's LKM flow, and replacing a device kernel image as distinct mechanisms. Provide raw Image and a documented image-patching route only when the exact matching firmware image and supported procedure are verified.

Brand the installer with maintainer nbnadjm. The Telegram channel URL is not configured; use the optional public NBKERNEL_TELEGRAM_CHANNEL build variable and omit the line when unset. Never invent a channel or use a bot username as a channel without maintainer confirmation.

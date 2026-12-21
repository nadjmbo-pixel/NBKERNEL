# NBKERNEL Flashable ZIP Runbook
## Xiaomi Redmi Note 10S (rosemary) · MT6785 · Linux 5.10

> **Execution directive:** This is an implementation specification. OpenCode must inspect the real kernel tree, implement the package pipeline, run the build and package checks, and commit working changes. Do not stop after creating documentation or a ZIP-shaped placeholder.

## 1. Project identity

- Repository: https://github.com/nadjmbo-pixel/NBKERNEL
- Target branch for kernel work: `opencode/rosemary-5.10-work` (create from the latest approved documentation branch unless the maintainer specifies another branch).
- Device: Xiaomi Redmi Note 10S
- Device codename: `rosemary`
- SoC: MediaTek MT6785
- Kernel source: pinned Linux 5.10 submodule in `kernel/`
- Maintainer name/handle already recorded in this repository: `nbnadjm`
- Telegram channel URL: **not yet configured**. Do not guess it or substitute a bot username. Read an optional public build variable named `NBKERNEL_TELEGRAM_CHANNEL`; when empty, omit the Telegram line from the installer banner. This is a public branding value, not a secret.

## 2. Required outputs

The goal is to produce a real recovery-installable kernel package after all technical gates below pass.

Required deliverables:

1. `NBKERNEL-rosemary-5.10-<version>-recovery.zip` — a device-checked recovery installer based on the upstream AnyKernel3 project.
2. The exact built kernel image (for example `Image` or the source tree's verified compressed variant) as a separate artifact.
3. Only the DTB/DTBO files proven to be required for this device and this boot-image layout. Do not add speculative images.
4. `SHA256SUMS` covering every distributed binary/package.
5. `BUILD_INFO.txt` recording source commit, kernel release string, defconfig, toolchain, build command, package-template commit, and build timestamp.
6. Installation, backup, and restore instructions in the repository.

The ZIP must contain installer files at the archive root, not inside an extra enclosing directory. It must pass `unzip -t`, archive-layout checks, device-check checks, and checksum verification.

Upload the recovery ZIP, raw kernel image, logs, build metadata, and checksums as GitHub Actions artifacts. Do not automatically create a public GitHub Release or send Telegram messages. Release publishing is a separate maintainer decision.

## 3. Important installer distinctions — never mislabel packages

### A. Recovery ZIP (main deliverable)

Use the official AnyKernel3 project as the starting point:

- Upstream: https://github.com/osm0sis/AnyKernel3
- Upstream README: https://github.com/osm0sis/AnyKernel3/blob/master/README.md

Inspect its current license, scripts, supported functions, and history. Pin an exact reviewed commit; do not build from an unpinned moving branch. Preserve copyright and license notices. Do not copy random forks or device-specific scripts without reviewing their provenance.

AnyKernel3 is a recovery-flashable kernel ZIP template. Configure its device check for `rosemary`, and configure the target partition only after proving the correct layout for this handset and firmware family. Do not assume `boot`, `vendor_boot`, `init_boot`, A/B slots, or partition paths from the Android version alone.

Use AnyKernel3's supported image/ramdisk handling rather than writing a custom `dd` installer. Preserve the existing ramdisk and root modifications wherever the verified AK3 flow allows it. Do not rewrite unrelated partitions. Do not patch vbmeta, disable AVB, change encryption, or wipe data.

### B. Magisk — distinguish a module ZIP from a kernel installer

Official Magisk module documentation:
https://github.com/topjohnwu/Magisk/blob/master/docs/guides.md

A Magisk module ZIP is installed as a module under `/data/adb/modules`. It is **not automatically a kernel-partition installer**. Do not rename an AnyKernel3 ZIP as a Magisk module, and do not create a fake module that claims to replace the running kernel.

The recovery ZIP may be used in a recovery environment that supports its installer format. AnyKernel3's documented Magisk-root preservation behavior may help retain Magisk during a kernel replacement, but it does not mean the Magisk app's “Install module” action can install the AnyKernel3 kernel ZIP.

For a Magisk-app workflow, provide the raw kernel image and a separate, carefully documented boot-image patch/repack path only if the exact device boot-image format and partition layout have been established. Use a matching firmware/ROM boot image supplied by the maintainer or extracted from the exact target build. Never invent or bundle an unrelated boot image. If safe automation cannot be proven, document the supported manual method and do not generate a misleading installer.

### C. KernelSU — verify the actual integration and supported installation mode

Official references:
- Installation: https://kernelsu.org/guide/installation.html
- Non-GKI integration: https://kernelsu.org/guide/how-to-integrate-for-non-gki.html

This project targets a MediaTek MT6785 legacy 5.10 tree; do not assume generic GKI instructions apply. Inspect the actual source to determine whether KernelSU is integrated, which implementation/version is present, and whether the target configuration supports it.

KernelSU's current documentation distinguishes LKM installation from replacing/integrating a kernel image. For LKM, the manager patches the image containing the generic ramdisk (often `boot.img` or `init_boot.img`, depending on the real partition layout). Do not infer the target from Android's displayed version. For a self-built non-GKI kernel, follow the non-GKI integration documentation and verify the actual source integration.

Do not claim that the recovery ZIP can be installed directly through the KernelSU module installer unless the current official method and this device's exact workflow prove that claim. The primary package remains the recovery ZIP; raw Image and a verified image-patching guide are supplementary outputs.

## 4. Mandatory device and boot-image audit before packaging

Inspect source and reliable device-specific evidence. Record the exact evidence and file paths for each decision.

1. Confirm `rosemary` identity and MT6785 target from the source's defconfig, DTS/DTB, and trusted device metadata.
2. Inspect the source's actual build outputs and determine whether the installer needs `Image`, `Image.gz`, `Image.gz-dtb`, a separate DTB, or another format. Do not guess based on a different MTK device.
3. Establish the real boot chain and partition layout from matching rosemary firmware/recovery fstab, device tree, boot image metadata, or other auditable device-specific evidence.
4. Determine whether the device uses A/B slots, which slot policy is safe, and whether kernel payload belongs in `boot` or another image. Confirm whether `vendor_boot` or `init_boot` is relevant; do not choose from Android version alone.
5. Identify the exact block target using the pinned AnyKernel3 implementation and validated rosemary data. `block=auto` is permitted only after verifying that its detection resolves correctly on this device and the supported recoveries.
6. Verify ramdisk compression and boot-image format using a matching image if one is available. Never silently discard or replace ramdisk content.
7. Determine whether required modules must be packaged. Include only modules built from the exact same kernel configuration/build and only when the ROM layout and module destinations are verified.
8. Check AVB, encryption, anti-rollback, and recovery compatibility. Do not disable security mechanisms as a shortcut.
9. If any critical target/format/partition fact is not established, mark packaging **BLOCKED**, record exactly what evidence is missing, and do not emit a potentially destructive ZIP.

Do not obtain these facts by flashing, rebooting, or modifying the maintainer's phone. Source inspection, read-only metadata, and maintainer-supplied matching firmware images are acceptable inputs.

## 5. Installer safety requirements

The installer must:

- Abort before any write unless the device identifiers match `rosemary` using verified property/device checks.
- Reject unknown or ambiguous device identity, unsupported partition layout, unexpected image format, or missing required payload.
- Print a clear warning that this is an experimental Linux 5.10 kernel and that boot compatibility has not been established by compilation alone.
- Show a concise branded banner:
  - `NBKERNEL`
  - `Xiaomi Redmi Note 10S · rosemary`
  - `Linux 5.10`
  - `Maintainer: nbnadjm`
  - `Telegram: <configured public channel>` only when `NBKERNEL_TELEGRAM_CHANNEL` is supplied and validated as a public Telegram URL/handle.
- Show device-check, backup/preflight, installation, completion, and failure messages using the recovery UI mechanism supported by the pinned AnyKernel3 revision.
- Fail closed: on a failed check, stop and do not write anything.
- Preserve unrelated partitions and user data.
- Never automatically reboot the phone.
- Never contain auto-flash commands, background device operations, or code that contacts a server.
- Include a clear restore path and explain that the user must retain a verified matching stock boot image/recovery method before testing.

Do not claim that a backup was made unless the script actually created and verified it. Prefer an explicit user backup instruction over a risky or unverified backup routine.

## 6. Branding configuration

Use repository-backed, non-secret configuration. Keep the maintainer identity consistent with `README.md` and `AGENTS.md`.

- Default maintainer: `nbnadjm`
- Optional public Telegram value: `NBKERNEL_TELEGRAM_CHANNEL`
- Do not add Telegram tokens, bot tokens, PATs, or credentials.
- Do not use `@devnb_bot` as a channel unless the maintainer explicitly confirms it is the public channel to display.
- A missing Telegram value must not fail a kernel build. The banner simply omits the channel line.
- Escape/validate user-controlled banner text so it cannot inject shell commands or installer directives.

## 7. Build and package automation

Extend the existing build-only GitHub Actions workflow rather than copying unrelated upstream release workflows.

Requirements:

- Build the pinned `kernel/` submodule and exact rosemary defconfig.
- Do a clean baseline build first; apply branding only after baseline success.
- Build the verified image/DTB targets from the real Makefile.
- Package only artifacts from the successful current build; never use stale files from a previous run.
- Fetch the pinned AnyKernel3 template in a reproducible way and record its exact commit and license.
- Generate the ZIP from a clean staging directory.
- Include only necessary installer files and verified kernel payloads; remove template demo payloads and unrelated device assets.
- Run shell syntax/static checks, ZIP integrity checks, expected-file checks, device-name checks, and SHA-256 verification.
- Test installer decision logic with mocked properties/partition metadata on the CI host. These tests must prove that a non-rosemary identity, missing partition, or unknown layout aborts before a write operation.
- Save complete build/package logs, generated config, compiler version, source commit, AK3 commit, and checksums.
- Upload outputs as GitHub Actions artifacts with an unambiguous name and retention period.
- No phone connection is required.
- No flashing, fastboot, sideloading, partition writes, or automatic reboot.
- No automatic Release publication, Telegram message, force-push, PAT, or unrelated deployment.

Do not make the package job run if the kernel build failed or if any safety gate is unresolved. A failed package job is preferable to publishing an unsafe ZIP.

## 8. Validation and release status

A successful compile proves only that the kernel compiled. Static installer tests prove only the tested packaging logic. Neither proves that the kernel boots or that display, touch, camera, audio, GPU, Wi-Fi/Bluetooth, modem, storage, sensors, charging, thermal, suspend, and battery functions work.

Use truthful labels:

- `BUILD SUCCESS` — kernel compilation completed.
- `PACKAGE CHECKS PASSED` — archive structure and host-side installer tests passed.
- `DEVICE BOOT TEST: NOT TESTED` — unless the maintainer independently completes a real test and reports evidence.
- `HARDWARE VALIDATION: NOT TESTED` — until individually tested.

Do not describe the ZIP as stable, universally compatible, or safe for all rosemary ROMs. Document the exact ROM/firmware basis, recovery tested (if any), partition assumptions, and limitations.

## 9. Required repository files

Create/update these files based on actual implementation:

- `packaging/anykernel/` — audited and pinned recovery installer template/customization.
- `packaging/README.md` — package structure and local reproduction.
- `packaging/BRANDING.md` — maintainer/channel configuration.
- `docs/FLASHING_AND_RESTORE.md` — careful installation, mandatory backup, failure recovery, and limitations.
- `docs/BUILD_AND_VALIDATION.md` — exact build/package commands and results.
- `docs/ROSEMARY_COMPATIBILITY.md` — evidence-backed hardware/boot-layout matrix.
- `.github/workflows/` — build and package artifact workflow.
- `README.md` — link to this runbook and clearly label the package as experimental.

Do not add empty template rows or claim verification without logs/evidence.

## 10. Git workflow and completion report

- Work on a dedicated branch, not directly on `main`.
- Preserve all maintainer changes and inspect `git status` and `git diff` before every commit.
- Use small commits with descriptive messages.
- Never force-push or rewrite history.
- Do not merge to `main` without explicit maintainer approval.

At completion, report the exact branch and commit hashes, kernel build result, package test result, ZIP path and size, SHA-256, source and AK3 pinned commits, installer target evidence, and unresolved blockers. Explicitly state that no phone was flashed or modified.

**Definition of done:** a real kernel build exists, a recovery ZIP is created from that exact build only if every device/partition safety gate passes, package tests pass, artifacts and checksums are uploaded, branding is present, and installation/restore documentation matches the actual implementation. If critical device evidence is unavailable, the correct result is a documented blocker and no flashable ZIP—not a guessed installer.

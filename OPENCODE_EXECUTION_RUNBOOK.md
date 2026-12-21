# OpenCode execution runbook — NBKERNEL rosemary / MT6785 / Linux 5.10

> **Execution directive:** Start working in this repository immediately. This document is an operational task, not a request to write another plan. Inspect the checkout, run the commands, modify code/config/workflows where justified, execute available checks, and commit real changes. Do not stop after summarizing or creating documentation.

## 0. Project identity and non-negotiable safety

- Repository: https://github.com/nadjmbo-pixel/NBKERNEL
- Maintainer: nbnadjm
- Device: Xiaomi Redmi Note 10S, codename `rosemary`
- SoC: MediaTek MT6785
- Target kernel: Linux 5.10
- Known working reference: Linux 4.19.325-Dominance-lineage
- Android baseline reported by maintainer: Android 17 / HyperOS OS4.0.8.0.XBNMIXM.
- Project goal: a genuine, buildable rosemary Linux 5.10 kernel with hardware support preserved. NBKERNEL is a local-version branding only; never falsify the upstream kernel version.

**Absolute prohibitions**
1. Never flash, fastboot flash, sideload, reboot the phone, write partitions, or run commands against a connected phone that modify it.
2. Never replace, delete, or damage the working 4.19 kernel, boot image, recovery, or rollback path.
3. A flashable recovery ZIP may be created only under FLASHABLE_ZIP_RUNBOOK.md, after the actual rosemary image format, partition target, slot behavior, and recovery compatibility are verified. Never flash a device or run auto-flash actions.
4. Never force-push, rewrite history, push to an unrelated repository, or use personal access tokens embedded in scripts/workflows.
5. Never commit credentials, signing keys, proprietary vendor blobs, private device data, or unverified binaries.
6. Never remove hardware features/drivers simply to make compilation pass.
7. Never invent DTS nodes, GPIOs, regulator/voltage values, clocks, interrupts, firmware names, hardware support, test results, or provenance.
8. A successful compile is not evidence that the kernel boots or that every device feature works.
9. CI may compile the kernel and upload validated build/package artifacts, including a device-checked AnyKernel3 recovery ZIP. Never perform device operations, auto-publish Releases, send Telegram messages, or write partitions.
10. Do not change repository owner, name, default branch, or project identity.

If an instruction elsewhere conflicts with this section, this section wins.

## 1. Sources and exact revisions

### Primary Linux 5.10 source

- Repository: https://github.com/Youffx/android_kernel_xiaomi_mt6785_5.10
- Branch reviewed: `legacy`
- Pinned commit: `2c84baa27eb6131c0314d4494f57980c12c0c5e8`
- Expected device config: `arch/arm64/configs/rosemary_defconfig`
- Integrated in this repository as Git submodule: `kernel/`
- Submodule URL is recorded in `.gitmodules`.

Initialize it before doing kernel work:

```sh
git submodule sync --recursive
git submodule update --init --recursive
git -C kernel status --short --branch
git -C kernel rev-parse HEAD
```

Verify the exact pinned commit. Do not silently move the submodule to a newer upstream revision. If a newer revision is demonstrably needed, document the reason, compare commits, and propose the update as a separate reviewed change.

### Secondary MT6785 reference and build-tools source

- Repository: https://github.com/Youffx/Youffx
- Branch reviewed: `master`
- Use it as a source of reference data and selectively reusable build helpers, not as the primary kernel tree.
- Relevant reference files inspected:
  - `.github/mt6785/mt6785.dts`
  - `.github/mt6785/mtk_cpufreq_opp_pv_table.h`
  - `.github/mt6785/mtk_cpufreq_opp_table.h`
  - `.github/mt6785/mtk_unified_power_data_mt6785.h`
- The primary 5.10 tree already contains corresponding MT6785 files. The versions differ. Do not overwrite the 5.10 files blindly. Produce focused diffs, inspect callers and board context, and adopt only changes whose hardware correctness and licensing can be established.
- The reference repository also contains workflows, scripts, packaging, and ROM/partition automation. Inspect individually; do not copy the repository wholesale.

### Device-specific reference

- Repository: https://github.com/Youffx/kernel_xiaomi_rosemary
- Observed reference commit: `79def611adf250e663835762febb1e2d76897b83`
- Use only to understand rosemary board configuration and historical device support. Verify its kernel base and licensing before considering any code. It is not automatically a 5.10 source.

### Alternative GKI candidate

- Same primary repository, branch `gki`, observed commit `2b2df54cc5d2cc77cf3c4d9c152301c4a6f0f102`.
- Contains `rosemary_gki_defconfig`.
- Do not mix legacy and GKI source/config/ABI assumptions. Stay on the pinned legacy target unless a documented engineering review justifies a separate GKI experiment.

## 2. Start-of-task checks

Run from the repository root:

```sh
pwd
git status --short --branch
git log -5 --oneline --decorate
git submodule status --recursive
git -C kernel rev-parse HEAD
test -f kernel/Makefile
test -f kernel/arch/arm64/configs/rosemary_defconfig
```

If `kernel/` is not initialized, initialize the submodule. If this environment cannot fetch submodules, report the exact error and continue with metadata/static repository checks; do not pretend the source is locally present.

Before editing, read:
- `AGENTS.md`
- `README.md`
- `SOURCES.md`
- `IMPORT_AUDIT.md`
- this runbook.

Do not overwrite unrelated user changes. If the working tree is dirty, inspect and preserve them. Work on a dedicated branch such as `opencode/rosemary-5.10-work`; do not rewrite `main`.

## 3. Phase A — source, licensing, and build inventory

Do actual inspection and record evidence.

1. Confirm `kernel/Makefile` reports a Linux 5.10 version. Record exact version string and commit.
2. Inspect root `COPYING`, `LICENSES/` if present, `README`, `NOTICE`, and per-file SPDX headers. Kernel root licensing does not automatically settle every vendor file's license.
3. Inspect the full `rosemary_defconfig`. Save the generated effective `.config` after running `make olddefconfig`.
4. Inventory DTS/DTSI files and determine which board DTS is actually selected by the build. Trace includes; do not assume a standalone MT6785 DTS is the complete rosemary board description.
5. Inventory relevant MTK drivers and their Kconfig/Makefile dependencies.
6. Inspect build scripts and workflow steps. Record toolchain, environment variables, image target, DTB/DTBO handling, modules, and output paths.
7. Record all source URLs, immutable commit IDs, file paths, SPDX/license findings, and any uncertainty in `SOURCES.md` or a dedicated report.

Suggested commands (adapt only when the tree's actual layout requires it):

```sh
git -C kernel status --short
git -C kernel show -s --format=fuller HEAD
grep -nE '^(VERSION|PATCHLEVEL|SUBLEVEL|EXTRAVERSION) *=' kernel/Makefile
grep -nE 'CONFIG_(ARCH_MEDIATEK|MACH_MT|MTK|ARM64|LOCALVERSION)' kernel/arch/arm64/configs/rosemary_defconfig
find kernel/arch/arm64/boot/dts -type f \( -name '*.dts' -o -name '*.dtsi' \) | sort
find kernel/drivers -ipath '*mediatek*' -type d | sort
grep -RIn 'SPDX-License-Identifier' kernel/arch/arm64/boot/dts/mediatek kernel/drivers/misc/mediatek 2>/dev/null | head -200
```

## 4. Phase B — compatibility matrix (required deliverable)

Create/update `docs/ROSEMARY_COMPATIBILITY.md` with a table. Every row must cite concrete source paths and evidence. Use only these statuses:

- `present`: implementation exists in the pinned 5.10 source and is selected/configured.
- `needs-port`: relevant implementation exists only in another kernel/API and a real port is required.
- `missing`: no implementation found after a documented search.
- `incompatible`: a verified ABI/API/hardware conflict exists.
- `license-blocked`: license or redistribution permission is unresolved.
- `not-yet-tested`: source appears present but has not been compiled or runtime-tested.

Audit at least:

| Subsystem | Minimum inspection |
|---|---|
| SoC/platform | MT6785 platform code, SoC identification, SoC-specific init |
| Device tree | rosemary board DTS/DTSI, includes, chosen DTB target |
| Clocks/resets | clock providers, reset controllers, dependencies |
| Pin control | pinctrl, GPIO, interrupt mappings |
| PMIC/regulators | regulator drivers, voltage constraints, power rails |
| CPU frequency | OPP tables, cpufreq driver, thermal limits |
| UPower/thermal | unified power data, cooling, thermal zones |
| Display | DSI, panel, framebuffer/DRM path, backlight |
| Touch/input | touchscreen, keys, input configuration |
| GPU | Mali driver, kernel/userspace interface, firmware references |
| Camera/media | camera/ISP, sensors, media dependencies |
| Audio | ASoC machine, codecs, DSP, routing |
| Connectivity | modem interfaces, Wi-Fi, Bluetooth, GPS, NFC if present |
| USB | USB controller, Type-C/role/charging detection |
| Storage | eMMC/UFS actually used, MMC, partitions, filesystems |
| Battery/charging | fuel gauge, charger, battery profile, charging policy |
| Sensors | accelerometer, gyro, proximity, light, fingerprint if applicable |
| Android interfaces | binder, ashmem or replacement, sync/fence, ion/dma-buf as applicable |
| Security/root | SELinux-related kernel config, KernelSU integration/hooks if intentionally supported |
| Modules/ABI | module loading, symbol versions, vermagic, required vendor modules |

For every subsystem include:
- 5.10 source path(s);
- config symbols and whether enabled;
- relevant reference 4.19/device source path if used;
- adaptation required;
- licensing status;
- validation command/result;
- remaining risk.

Do not mark a subsystem supported just because a directory exists.

## 5. Phase C — compare the secondary MT6785 reference

For each of the four MT6785 files listed in section 1:

1. Compare the reference file with its corresponding file in `kernel/`.
2. Use a focused unified diff; do not replace entire files.
3. Explain every meaningful difference: board applicability, data origin, table version, call sites, and expected impact.
4. Check license headers and original attribution.
5. Only apply a patch when the data is verified for this exact MT6785 rosemary hardware and compatible with the 5.10 implementation.
6. Keep rejected changes documented with a reason.

Never change CPU OPP, voltage, thermal, battery, regulator, or power-model values based on guesswork or a different device. If validation data is unavailable, preserve the current 5.10 upstream values and record the uncertainty.

## 6. Phase D — selective tooling from Youffx/Youffx

Review tooling one file at a time. Add only the minimal, reproducible, license-compatible helper needed by NBKERNEL.

Explicitly exclude:
- `Cloud/` ROM, recovery, partition, and flashing scripts;
- `5_10.yml` or any workflow that force-pushes or pushes kernel history to another repository;
- workflows that publish releases, flashable ZIPs, or send Telegram messages;
- embedded credentials, PATs, tokens, signing keys, or secret-dependent behavior;
- `sukisu/*.patch` documented for Linux 4.19; do not apply them to 5.10;
- scripts that automatically rewrite merge conflicts unless independently tested and explicitly approved;
- prebuilt or proprietary binaries without clear license and provenance.

For each accepted helper document upstream path, pinned commit, license, local path, reason it is needed, and test. Do not duplicate a tool if standard kernel build tools already do the job.

## 7. Phase E — build pipeline

The repository's GitHub Actions workflow must build the imported submodule source, not download a moving branch or unrelated kernel tree.

Requirements:
- trigger on manual dispatch and relevant repository changes;
- pin compiler/toolchain versions and action versions where practical;
- use the exact rosemary defconfig;
- run `olddefconfig` and save the resulting `.config`;
- build the correct Image/Image.gz and DTB/DTBO outputs only after identifying the source's actual targets;
- preserve build logs and compiler version;
- produce SHA-256 checksums for artifacts;
- upload build logs, configuration, checksums, and a validated recovery ZIP as artifacts only;
- use least permissions; read-only permissions unless a specific write is essential;
- no secrets required for a normal build;
- no Release creation, Telegram notification, deployment, force push, phone flashing, sideloading, or partition write;

Do not invent a compiler version. Inspect the kernel's documented toolchain requirements and test a supported compiler. If the build fails, preserve the complete logs and fix root causes. Do not remove drivers/configs to hide errors.

## 8. Phase F — baseline build and validation

First build the pinned upstream baseline without feature changes. Use a reproducible command sequence and record it. Example shape only; adjust targets after inspecting the Makefile:

```sh
export ARCH=arm64
export SUBARCH=arm64
export O="$PWD/out/rosemary"
make -C kernel O="$O" rosemary_defconfig
make -C kernel O="$O" olddefconfig
make -C kernel O="$O" -j"$(nproc)" <verified-image-target>
```

Do not blindly paste an unverified target. Determine it from the tree and workflow.

Validation checklist:
- [ ] pinned source commit confirmed;
- [ ] defconfig exists and is selected;
- [ ] generated `.config` saved;
- [ ] no accidental config removals;
- [ ] build target confirmed from source;
- [ ] compiler identity/version recorded;
- [ ] build result and exit code recorded;
- [ ] Image and relevant DTB/DTBO existence and sizes checked;
- [ ] SHA-256 checksums generated;
- [ ] module ABI/symbol checks run if modules are built;
- [ ] recovery ZIP passes the gates in FLASHABLE_ZIP_RUNBOOK.md, or ZIP generation is blocked with the missing evidence documented;
- [ ] no phone partitions or device state touched.

Runtime boot, display, touch, camera, audio, GPU, connectivity, sensors, charging, thermal, suspend, and battery testing must remain marked **not tested** unless the maintainer independently performs and reports those tests. Do not perform them.

## 9. Phase G — project branding

Only after a clean baseline:
- Set a truthful local version suffix such as `-NBKERNEL` using the kernel's supported configuration mechanism.
- Keep the upstream Linux version number intact.
- Do not claim a release version or stable status without evidence.
- Preserve upstream build identity and source attribution.

## 10. Required repository outputs

Create/update these real files based on inspection, not placeholders:

- `docs/ROSEMARY_COMPATIBILITY.md` — populated compatibility matrix.
- `docs/BUILD_AND_VALIDATION.md` — exact reproducible build commands, toolchain, outputs, checks, results, and blockers.
- `docs/MT6785_REFERENCE_DIFF.md` — focused comparison of the secondary source's MT6785 files and adoption decisions.
- `SOURCES.md` — pinned revisions, licensing/provenance, accepted/rejected tools.
- `.github/workflows/...` — kernel build plus safe package-artifact workflow using the imported submodule;
- `FLASHABLE_ZIP_RUNBOOK.md` — canonical recovery ZIP, Magisk/KernelSU distinction, branding, and safety requirements;
- `docs/FLASHING_AND_RESTORE.md` — verified installation and restore instructions;
- `README.md` — concise truthful status and links to the above.

Do not mark work complete while these reports contain unverified claims or empty template rows. If a phase cannot be completed, state precisely what is blocked and what evidence is missing.

## 11. Git workflow and completion report

- Use a new branch, e.g. `opencode/rosemary-5.10-work`.
- Make small commits with descriptive messages.
- Never force-push.
- Do not merge to `main` without explicit maintainer approval.
- Preserve pre-existing user work and inspect `git diff` before committing.

At the end, report:
1. branch and commit hashes;
2. actual files added/changed;
3. source commit and submodule status;
4. compatibility matrix counts by status;
5. exact build command, compiler version, and result;
6. artifact paths and checksums, if generated;
7. unresolved licensing/technical blockers;
8. explicit statement that no phone flashing or partition writes occurred;
9. explicit statement that compile success does not establish boot compatibility.

**Definition of done:** real source/config/workflow changes exist, the compatibility matrix is evidence-based, the workflow builds the pinned kernel submodule, and a baseline build has succeeded or failed with reproducible diagnostics. A recovery ZIP must be generated from that successful build only when every gate in FLASHABLE_ZIP_RUNBOOK.md passes; otherwise the blocker and missing evidence must be recorded and no ZIP emitted. A plan, README, or submodule link alone is not completion.

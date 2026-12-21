# NBKERNEL

Maintainer: nbnadjm
Device: Xiaomi Redmi Note 10S (rosemary), MediaTek MT6785
Target: Linux 5.10
Status: experimental port; CI build + packaging passed in run 50836331748; device boot/hardware NOT TESTED

NBKERNEL aims to adapt a genuine Linux 5.10 kernel for rosemary while preserving hardware support. The eventual kernel local version should display NBKERNEL (for example, 5.10.x-NBKERNEL), without falsifying the upstream Linux version.

## Safety
- CI builds the kernel and may upload a validated, device-checked recovery ZIP as an artifact. It never flashes or modifies a phone.
- A successful compile is not proof of boot or hardware compatibility.
- Preserve the known-working Linux 4.19 kernel and recovery path.
- Do not remove drivers just to make compilation pass.
- Preserve upstream copyright and license notices.
- Do not commit proprietary blobs, keys, tokens, or private device data.

See AGENTS.md for mandatory OpenCode instructions, SOURCES.md for upstream provenance, and manifest/sources.json for pinned sources.

## Build
Open Actions and run the NBKERNEL build workflow. After the kernel build and device-specific packaging gates pass, the recovery ZIP and diagnostic files are uploaded as workflow artifacts. No phone is flashed and no public Release is created automatically.

## OpenCode execution

OpenCode must follow [`OPENCODE_EXECUTION_RUNBOOK.md`](OPENCODE_EXECUTION_RUNBOOK.md) as the operational source of truth. It requires actual repository inspection, compatibility auditing, build-only CI work, and evidence-backed commits; documentation-only completion is not accepted.


## Flashable package (experimental)

The primary install package is an experimental, device-checked AnyKernel3 recovery ZIP built from the exact successful Linux 5.10 build: `NBKERNEL-rosemary-5.10-5.10.214-NBKERNEL-recovery.zip`. It is **not boot-tested on any phone**, and compilation/package checks do not prove boot or hardware compatibility.

- **Read before installing:** [`docs/FLASHING_AND_RESTORE.md`](docs/FLASHING_AND_RESTORE.md) — mandatory stock boot backup, recovery install flow, restore/rollback, and Magisk/KernelSU distinctions.
- **Build and validation record:** [`docs/BUILD_AND_VALIDATION.md`](docs/BUILD_AND_VALIDATION.md)
- **تقرير جلسة العمل الكامل (بالعربية):** [`docs/CHAT_REPORT.md`](docs/CHAT_REPORT.md)
- **Hardware/software compatibility audit:** [`docs/ROSEMARY_COMPATIBILITY.md`](docs/ROSEMARY_COMPATIBILITY.md)
- **Secondary MT6785 reference diff (rejected changes):** [`docs/MT6785_REFERENCE_DIFF.md`](docs/MT6785_REFERENCE_DIFF.md)
- **Packaging implementation and local reproduction:** [`packaging/README.md`](packaging/README.md)
- **Branding and optional Telegram configuration:** [`packaging/BRANDING.md`](packaging/BRANDING.md)

Read [`FLASHABLE_ZIP_RUNBOOK.md`](FLASHABLE_ZIP_RUNBOOK.md) for the implementation requirements and [`OPENCODE_EXECUTION_RUNBOOK.md`](OPENCODE_EXECUTION_RUNBOOK.md) for the full kernel development task. Magisk module ZIPs and KernelSU image/LKM installation are different mechanisms; do not mislabel the recovery ZIP. The pinned Linux 5.10 source has no KernelSU integration.

Maintainer branding: nbnadjm. The Telegram channel is not yet configured; the build accepts the optional public repository variable `NBKERNEL_TELEGRAM_CHANNEL` and omits that banner line when unset. Invalid non-empty values fail packaging.

## Actions artifacts and safety status

The workflow `.github/workflows/build-5.10.yml` runs host packaging/installer tests, builds the unmodified pinned baseline first, applies `CONFIG_LOCALVERSION="-NBKERNEL"` only after the baseline succeeds, and packages the recovery ZIP only after both jobs pass. It uploads artifacts only (no automatic Release, no Telegram messages, no phone operations):

- `NBKERNEL-rosemary-5.10-recovery-<run_number>` — recovery ZIP, raw `Image`/`Image.gz`/`Image.gz-dtb`, validated `dtbs/mt6785.dtb` + `dtbs/rosemary.dtb`, config, `System.map`, `BUILD_INFO.txt`, `SHA256SUMS`, logs.
- `NBKERNEL-5.10-build-<run_number>` — build outputs and baseline/branding logs.
- `NBKERNEL-5.10-packaging-tests-<run_number>` and `NBKERNEL-5.10-package-log-<run_number>` — test and package logs.

Latest successful run: [Actions run 50836331748](https://github.com/nadjmbo-pixel/NBKERNEL/actions/runs/50836331748) (run #4, commit `024ff85`) produced artifacts named `NBKERNEL-rosemary-5.10-recovery-4`, `NBKERNEL-5.10-build-4`, `NBKERNEL-5.10-packaging-tests-4`, and `NBKERNEL-5.10-package-log-4`. The recovery ZIP inside is `NBKERNEL-rosemary-5.10-5.10.214-NBKERNEL-recovery.zip` (16,922,954 bytes; SHA-256 `bf2c77d84b0d75a27aa8fd2f9c550a3d3c21985be2333cdcd26143dcad69c41d`). Download artifacts from the Actions run page (GitHub login may be required). No phone was flashed, rebooted, sideloaded, or modified while building or packaging.

Truthful status: `BUILD SUCCESS` / `PACKAGE CHECKS PASSED` (run 50836331748) — `DEVICE BOOT TEST: NOT TESTED` — `HARDWARE VALIDATION: NOT TESTED`.

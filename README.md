# NBKERNEL

Maintainer: nbnadjm  
Device: Xiaomi Redmi Note 10S (rosemary), MediaTek MT6785  
Target: Linux 5.10  
Status: experimental port and build preparation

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


## Flashable package

The primary install package is an experimental, device-checked AnyKernel3 recovery ZIP. Read FLASHABLE_ZIP_RUNBOOK.md for the implementation requirements and OPENCODE_EXECUTION_RUNBOOK.md for the full kernel development task. Magisk module ZIPs and KernelSU image/LKM installation are different mechanisms; do not mislabel the recovery ZIP.

Maintainer branding: nbnadjm. The Telegram channel is not yet configured; the build accepts the optional public variable NBKERNEL_TELEGRAM_CHANNEL and omits that banner line when unset.

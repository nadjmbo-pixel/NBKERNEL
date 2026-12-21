# NBKERNEL

Maintainer: nbnadjm  
Device: Xiaomi Redmi Note 10S (rosemary), MediaTek MT6785  
Target: Linux 5.10  
Status: experimental port and build preparation

NBKERNEL aims to adapt a genuine Linux 5.10 kernel for rosemary while preserving hardware support. The eventual kernel local version should display NBKERNEL (for example, 5.10.x-NBKERNEL), without falsifying the upstream Linux version.

## Safety
- CI builds and uploads diagnostic artifacts only. It never flashes or modifies a phone.
- A successful compile is not proof of boot or hardware compatibility.
- Preserve the known-working Linux 4.19 kernel and recovery path.
- Do not remove drivers just to make compilation pass.
- Preserve upstream copyright and license notices.
- Do not commit proprietary blobs, keys, tokens, or private device data.

See AGENTS.md for mandatory OpenCode instructions, SOURCES.md for upstream provenance, and manifest/sources.json for pinned sources.

## Build
Open Actions, select “NBKERNEL 5.10 - build only”, then Run workflow. Artifacts are diagnostic only, not flashable packages.

## OpenCode execution

OpenCode must follow [`OPENCODE_EXECUTION_RUNBOOK.md`](OPENCODE_EXECUTION_RUNBOOK.md) as the operational source of truth. It requires actual repository inspection, compatibility auditing, build-only CI work, and evidence-backed commits; documentation-only completion is not accepted.

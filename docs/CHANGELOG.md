# Changelog

## Android compatibility / KernelSU / recoverable backup phase (current)

- **feat(config):** added evidence-backed `packaging/configs/rosemary-android.config` (97 symbols, all verified present in pinned 5.10 Kconfig) covering Binder/BinderFS/ashmem/TMPFS, EXT4/fscrypt/fsverity/FUSE/overlay/quota, dm-verity/dm-crypt/dynamic partitions, modules/modversions/kprobes/kallsyms, PSI/cgroups/wakelocks, netfilter/VPN/tethering crypto and stock USB gadget functions. `CPU_IDLE` deliberately left off and documented.
- **feat(kernelsu):** added `packaging/scripts/fetch-kernelsu.sh` and `integrate-kernelsu.py` pinning official `tiann/KernelSU` `v3.3.2` (`fdd2012b811825045f757d6dc502707558f140f7`, 2767 commits -> version 32767), full-history clone, tarball/file hashes, kernel original driver hashes, idempotent `setup.sh`-equivalent hooks, preinit via `HEADERS_INSTALL`, and build evidence assertions.
- **feat(installer):** added mandatory recoverable raw boot backup (`nbk-backup.sh`) selected before `dump_boot`, verified SHA-256/size after `dump_boot` and before `write_boot`, with `.sha256`/`.txt` sidecars; fail-closed abort before any write if no persistent writable directory or backup verification fails.
- **feat(validation):** `package.py` now validates effective kernel config (`validate-config`), boot v2/DTBO/FDT structural layout (`validate-boot`), backup helper static rules, KernelSU metadata in `BUILD_INFO.txt`; host tests expanded from 72 to 85 checks (backup ordering/failure, config, KernelSU provenance rejection, boot v2/DTBO/FDT parser).
- **feat(ci):** workflow records compiler/env, fetches/verifies pinned KernelSU, builds clean baseline first, integrates hooks (twice for idempotence), merges config + NBKERNEL localversion, asserts effective config/KernelSU/preinit/symbols/strings, validates built DTBs/Image and synthetic boot v2+DTBO fixture from real outputs, revalidates ZIP/checksums/KernelSU metadata, and publishes PASS/FAIL/NOT TESTED validation summary artifact.
- **docs:** added required release documentation set (`ANDROID_COMPATIBILITY`, `DEVICE_TREE_AUDIT`, `KERNELSU_INTEGRATION`, `HARDWARE_SUPPORT`, `BOOT_IMAGE_ANALYSIS`, `BUILD_VALIDATION`, `BACKUP_AND_RESTORE`, `FLASHING_GUIDE`, `RELEASE_CHECKLIST`, `KNOWN_ISSUES`, `SOURCES`, `CHANGELOG`) and updated `README.md`, `docs/CHAT_REPORT.md`, `manifest/sources.json`, `SOURCES.md`.

## Prior phase (historical)

- `f1a0245` — pinned AnyKernel3 recovery packaging and CI validation.
- `e699db8` — packaging, restore, coverage, and reference-diff records.
- `e1a80a8` — verified LLVM toolchain and CI failure diagnostics.
- `024ff85` — suppressed scm-derived `+` suffix; built baseline `5.10.214-Genesis` and branded `5.10.214-NBKERNEL`; 72 host tests; historical ZIP in Actions run 50836331748 (not approved for installation under the new plan).
- `228d188` — recorded successful Actions build and checksums.
- `ed825ed` — added Arabic session report.
- `d9d89f6` — added mandatory Android compatibility and release plan (`docs/NBKERNEL_ANDROID_COMPATIBILITY_AND_RELEASE.md`).
- `2ae3b96` — integrated KernelSU, Android config, boot backup and CI validation (current phase implementation).

# Changelog

## Android compatibility / KernelSU / recoverable backup phase (current)

- **feat(config):** added evidence-backed `packaging/configs/rosemary-android.config` (101 enabled symbols plus explicit `# CONFIG_MTK_SCP is not set`, all verified present in pinned 5.10 Kconfig) covering Binder/BinderFS/ashmem/TMPFS, EXT4/fscrypt/fsverity/FUSE/overlay/quota, dm-verity/dm-crypt/dynamic partitions, modules/modversions/kprobes/kallsyms, PSI/cgroups/wakelocks, netfilter/VPN/tethering crypto and stock USB gadget functions. `CPU_IDLE` deliberately left off and documented.
- **fix(modules):** added reviewed `packaging/patches/0001-mtk-weak-stub-export-guards.patch` (SHA-256 `02d9cf0d5acbec2cdda442b1a59c85bc65fcea45742f9375f3c2799f1a30a1ca`), applied to `drivers/misc/mediatek/mtk_stubs.c` after the clean baseline build, to guard weak exports that duplicate real drivers enabled by the Android config (`SND_SOC_MEDIATEK`, `MTK_TRUSTED_MEMORY_SUBSYSTEM`, `MTK_CLKBUF_V1`) and caused duplicate `__crc_*` link failures with `CONFIG_MODVERSIONS=y`. Disabled mainline `CONFIG_MTK_SCP` (unsupported on MT6785, duplicate `scp_ipi_send` vs legacy `CONFIG_MTK_TINYSYS_SCP_SUPPORT=y`; also auto-disables `RPMSG_MTK_SCP`/`VIDEO_MEDIATEK_VCODEC_SCP`). `validate-config` now rejects re-enabling `CONFIG_MTK_SCP`/`CONFIG_RPMSG_MTK_SCP`.
- **feat(kernelsu):** added `packaging/scripts/fetch-kernelsu.sh` and `integrate-kernelsu.py` pinning official `tiann/KernelSU` `v3.3.2` (`fdd2012b811825045f757d6dc502707558f140f7`, 2767 commits -> version 32767), full-history clone, tarball/file hashes, kernel original driver hashes, idempotent `setup.sh`-equivalent hooks, preinit via `HEADERS_INSTALL`, and build evidence assertions.
- **feat(installer):** added mandatory recoverable raw boot backup (`nbk-backup.sh`) selected before `dump_boot`, verified SHA-256/size after `dump_boot` and before `write_boot`, with `.sha256`/`.txt` sidecars; fail-closed abort before any write if no persistent writable directory or backup verification fails.
- **feat(validation):** `package.py` now validates effective kernel config (`validate-config`, including rejecting `CONFIG_MTK_SCP`/`CONFIG_RPMSG_MTK_SCP`), boot v2/DTBO/FDT structural layout (`validate-boot`), backup helper static rules, KernelSU metadata in `BUILD_INFO.txt`; host tests expanded from 72 to 87 checks (backup ordering/failure, config, patch guards, KernelSU provenance rejection, boot v2/DTBO/FDT parser).
- **feat(ci):** workflow records compiler/env, fetches/verifies pinned KernelSU, builds clean baseline first, applies the reviewed MTK weak-export patch (`git apply --check`/`apply` and logs diff/hash), integrates hooks (twice for idempotence), merges config + NBKERNEL localversion, asserts effective config/KernelSU/preinit/symbols/strings, validates built DTBs/Image and synthetic boot v2+DTBO fixture from real outputs, revalidates ZIP/checksums/KernelSU metadata, and publishes PASS/FAIL/NOT TESTED validation summary artifact.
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
- `eea7d66` — enabled `NETDEVICES`/`NET_CORE`/`ARM64_CRYPTO` dependencies in the fragment and improved CI diagnostics.
- `b01f45f` — compact, relevant CI failure diagnostics via workflow annotations.
- `bf84441` — resolved MTK weak-export duplicates for `CONFIG_MODULES`/`CONFIG_MODVERSIONS` (reviewed `mtk_stubs.c` patch, disable mainline `CONFIG_MTK_SCP`, validation + tests 87).

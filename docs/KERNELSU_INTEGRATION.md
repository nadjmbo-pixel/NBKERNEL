# Official KernelSU Integration — Linux 5.10 / rosemary

Status: compiled/integration evidence is produced by CI; **KernelSU runtime on phone is NOT TESTED**.

## Pinned official source

| Item | Value |
|---|---|
| Repository | `https://github.com/tiann/KernelSU` |
| Tag | `v3.3.2` |
| Commit | `fdd2012b811825045f757d6dc502707558f140f7` |
| Full-history commit count (`git rev-list --count HEAD`) | `2767` |
| KernelSU version (`30000 + 2767`) | `32767` |
| Tarball (codeload at pinned commit) SHA-256 | `c0353b8e77ac24b80dc8cc6ef2c6f3210b3b753d25dd54a769ffd27650578a05` |
| Root `LICENSE` SHA-256 | `3972dc9744f6499f0f9b2dbf76696f2ae7ad8af9b23dde66d6af86c9dfb36986` |
| `kernel/LICENSE` (GPL-3.0) SHA-256 | `8177f97513213526df2cf6184d8ff986c675afb514d4e68a404010521b880643` |
| `kernel/Kconfig` SHA-256 | `411ed68b70d4757fd8ee8cd74769942ae92dda4699d78247ed1f526506cdca73` |
| `kernel/Kbuild` SHA-256 | `e113447fa89586263af1f445a544b519e1c125259066d728699b9697dd0c0660` |
| `kernel/setup.sh` SHA-256 | `7bacc8eb765e43f00bc751c41d72e727ba8dcbf22b9cdfad5849ebbcc8af0c1e` |
| `kernel/Makefile` SHA-256 | `8d636c15ef6aa4e13abe4192a9c89d7d4c5b217cc81f88922b0578f43e5265f2` |

No alternative KernelSU fork, SukiSU, Magisk, or 4.19 SukiSU patch is used. `sukisu/*.patch` remains rejected. KernelSU upstream license GPL-3.0 is recorded; the kernel remains GPL-2.0 WITH Linux-syscall-note.

## Reproducible integration

1. `packaging/scripts/fetch-kernelsu.sh KernelSU` clones the official repository **with full history** at `$GITHUB_WORKSPACE/KernelSU` (a sibling of the kernel checkout, separate git root), checks out the pinned commit, verifies tag `v3.3.2`, commit count `2767`, pinned file SHA-256 values and the pinned codeload tarball SHA-256.
2. After the clean baseline build succeeds, CI applies the reviewed `packaging/patches/0001-mtk-weak-stub-export-guards.patch` (unrelated to KernelSU source; resolves duplicate MTK weak-export/`__crc_*` collisions under `CONFIG_MODVERSIONS=y`; see `docs/ANDROID_COMPATIBILITY.md`), then runs `packaging/scripts/integrate-kernelsu.py --kernel-dir kernel --ksu-dir KernelSU` to verify the kernel's pinned `drivers/Makefile` (`a60c5bed...`) and `drivers/Kconfig` (`05cfb764...`), verify kernel and KernelSU are separate git roots, and apply the reviewed equivalent of upstream `kernel/setup.sh`:
   - symlink `kernel/drivers/kernelsu` -> absolute `KernelSU/kernel`;
   - append `obj-$(CONFIG_KSU) += kernelsu/` to `kernel/drivers/Makefile`;
   - insert `source "drivers/kernelsu/Kconfig"` before the single `endmenu` in `kernel/drivers/Kconfig`.
   The script runs a second time with `--check-only` in CI to prove deterministic idempotence and pins the resulting driver file hashes (`77bbd7fd...`, `13162056...`).
3. Config merging enables `CONFIG_KSU=y` with dependencies `CONFIG_KPROBES=y`, `CONFIG_EXT4_FS=y`, `CONFIG_MODULES=y`; `CONFIG_KSU_DEBUG`, `CONFIG_KSU_DISABLE_MANAGER`, `CONFIG_KSU_DISABLE_POLICY` remain off. Manager package defaults to `me.weishu.kernelsu` with expected signature size `0x033b` and hash `c371061b19d8c7d7d6133c6a9bafe198fa944e50c1b31c9d8daa8d7f1fc2d2d6` from pinned `kernel/Kbuild`.
4. `CONFIG_HEADERS_INSTALL=y` causes `prepare: headers` so `out/usr/include/linux/unistd.h` exists and the upstream Kbuild compiles and embeds `preinit/runner.elf` (otherwise Kbuild prints `preinit disabled` and defines `-DKSU_NO_PREINIT`).

## CI verification gates

The build job fails unless all of the following are true:

- `packaging/scripts/integrate-kernelsu.py` validation passes and the second `--check-only` run passes.
- Build log contains `-- KernelSU: Git repo detected at`, `-- KernelSU version: 32767`, `-- KernelSU Manager package name: me.weishu.kernelsu`, and does **not** contain `KSU_GIT_VERSION not defined` or `preinit disabled`.
- `CONFIG_KSU=y` is asserted by `package.py validate-config`.
- `out/usr/include/linux/unistd.h` and `out/drivers/kernelsu/preinit/runner.elf` exist.
- `out/System.map` contains `kernelsu_init`/`kernelsu_init_early`/`ksu_*` symbols and built `Image` strings contain `welcome to KernelSU version` and `me.weishu.kernelsu`.
- Evidence is saved in `kernelsu-build-evidence.txt` and recorded in `BUILD_INFO.txt` (`kernelsu_repository`, `kernelsu_tag`, `kernelsu_commit`, `kernelsu_commit_count`, `kernelsu_version`, hashes, manager package).

## Owner runtime verification procedure (not performed by CI/agent)

1. Keep the verified boot backup and a working recovery/rollback path; see `docs/BACKUP_AND_RESTORE.md`.
2. Boot the kernel and confirm `uname -r` reports `5.10.214-NBKERNEL` and dmesg/logcat shows KernelSU initialization (`welcome to KernelSU version 32767`).
3. Install the matching official KernelSU manager (`me.weishu.kernelsu`, v3.3.2-compatible) manually on the phone; it is not shipped in the ZIP.
4. Test manager detection and a simple root operation, record logs, and report failures without flashing other partitions.
5. If anything fails, restore the boot backup. KernelSU runtime remains `NOT TESTED` until owner-led phone evidence exists.

## Limitations

- Upstream KernelSU v3.3.2 states GKI 2.0/Linux 5.10+ is supported; this legacy MTK 5.10.214 tree is not GKI, so source compatibility had to be proven by CI; compile success is not runtime proof.
- No manager APK or KernelSU module is bundled; do not install random modules from unknown sources.

# Android Compatibility — rosemary / Linux 5.10

Status: **COMPILED — NOT DEVICE VALIDATED** (see `docs/BUILD_VALIDATION.md` for the latest CI run).
No phone boot, Android 17 userspace, hardware, or vendor-module runtime test has been performed.

## Evidence used

The pinned kernel source (`Youffx/android_kernel_xiaomi_mt6785_5.10@2c84baa27eb6131c0314d4494f57980c12c0c5e8`, Linux 5.10.214) was compared against the maintainer-supplied matching ROM archive `HyperOS_Rosemary_OS4.0.8.XBNMIXM.D02_hybrid_Recovery.zip` (analyzed locally, not committed). Evidence extracted locally:

- Stock 4.19 embedded kernel config (`stock_config_419`): **CONFIG_ANDROID_BINDER_IPC=y**, **ANDROID_BINDERFS=y**, **ANDROID_BINDER_DEVICES="binder,hwbinder,vndbinder"**, **ASHMEM=y**, **EXT4_FS=y** (+ ext2/ACL/security/encryption), **F2FS_FS=y**, **FS_ENCRYPTION=y** (+ inline crypt), **FS_VERITY=y** (+ builtin signatures), **MD=y**, **DM_VERITY=y/fec**, **DM_CRYPT=y**, **MODULES=y**, **MODVERSIONS=y**, **KPROBES=y**, **KPROBE_EVENTS=y**, **KALLSYMS_ALL=y**, **PSI=y**, **CGROUP_FREEZER=y**, **CGROUP_BPF=y**, **QUOTA=y**, **FUSE_FS=y**, **OVERLAY_FS=y**, **PM_WAKELOCKS=y (limit 100, GC)**, core UNIX/PACKET/BRIDGE/XFRM/netfilter/iptables options, crypto AES/XTS/CTS/CBC/ECB/CTR/HMAC/SHA512, and Android USB gadget functions.
- Stock ramdisk (`stock_ramdisk.cpio`): fstab.mt6785 uses A/B `slotselect`, logical `system`/`vendor`/`product`/`mi_ext` via dynamic partitions, `/metadata` ext4, `/data` f2fs with inline encryption flags; `ueventd` references `/dev/ashmem*`; vintf HIDL memory/ashmem entries; binderfs plus binder/hwbinder/vndbinder devices.
- Stock vendor image (`vendor.img`, EROFS, extracted locally): `/vendor/lib/modules` with `modules.load`/`modules.dep` and modules whose vermagic is `4.19.191-perf-g83a4fd2b1ed4 ...`; see `docs/HARDWARE_SUPPORT.md`.

The pinned 5.10 baseline effective config (prior run 50836331748) had Binder/BinderFS/ashmem/TMPFS/EXT4/fscrypt/fsverity/modules/kprobes/quota/FUSE/overlay/PSI/CGROUP_FREEZER/CGROUP_BPF/UNIX/PACKET/BRIDGE/netfilter/crypto options **disabled or absent**, while F2FS, inline-encryption backing support, SELinux, seccomp, BPF, suspend, cpufreq/schedutil, zram/swap, USB configfs functions and most MTK drivers were already enabled.

## Changes applied

`packaging/configs/rosemary-android.config` (101 enabled `CONFIG_...` assignments plus one explicit disable, `# CONFIG_MTK_SCP is not set`; 102 symbol entries total, each verified to exist in the pinned 5.10 Kconfig tree) is merged after the clean baseline build with `scripts/kconfig/merge_config.sh -m -O out out/.config` and `make olddefconfig`, then `CONFIG_LOCALVERSION="-NBKERNEL"` is set and the kernel is rebuilt. Before that rebuild, CI applies the reviewed patch `packaging/patches/0001-mtk-weak-stub-export-guards.patch` (SHA-256 `02d9cf0d5acbec2cdda442b1a59c85bc65fcea45742f9375f3c2799f1a30a1ca`) to the kernel checkout and logs the result to `build-output/mtk-export-guard.log`. The effective config is checked by `python3 packaging/scripts/package.py validate-config` in CI, including that `CONFIG_MTK_SCP` and `CONFIG_RPMSG_MTK_SCP` stay disabled.

**Module/export collision fix (`CONFIG_MODVERSIONS=y`):** the pinned MTK tree ships weak `EXPORT_SYMBOL` stubs in `drivers/misc/mediatek/mtk_stubs.c` for symbols that also have real exported implementations in drivers enabled by the Android config. With `CONFIG_MODVERSIONS=y` (and `CONFIG_LTO_CLANG=y`) the duplicate exports produced duplicate `__crc_*` symbols at `LD vmlinux.o` and would also fail modpost duplicate-export checks. The reviewed patch guards only those weak stubs with `IS_ENABLED`:
- `register_3way_semaphore_notifier` / `unregister_3way_semaphore_notifier` only when `!IS_ENABLED(CONFIG_SND_SOC_MEDIATEK)` (real implementation in `sound/soc/mediatek/common/mtk-afe-external.c`);
- `dmabuf_to_secure_handle` only when `!IS_ENABLED(CONFIG_MTK_TRUSTED_MEMORY_SUBSYSTEM)` (real implementation in `drivers/dma-buf/heaps/mtk_sec_heap.c`);
- `clk_buf_voter_ctrl_by_id` only when `!IS_ENABLED(CONFIG_MTK_CLKBUF) || !IS_ENABLED(CONFIG_MTK_CLKBUF_V1)` (real implementation in `drivers/misc/mediatek/clkbuf/v1/src/mtk-srclken-rc-hw.c`).

In addition, mainline remoteproc `CONFIG_MTK_SCP` is explicitly disabled. It supports only `mediatek,mt8183-scp`/`mediatek,mt8192-scp`, while rosemary's `mt6785.dts` uses the vendor `compatible="mediatek,scp"` and the legacy `CONFIG_MTK_TINYSYS_SCP_SUPPORT=y` stack; building both exported conflicting `scp_ipi_send` symbols (weak mainline vs strong `drivers/misc/mediatek/scp/rv/scp_wrapper_ipi.c`). Stock 4.19 did not enable `CONFIG_MTK_SCP`. Local kconfiglib simulation against the prior effective config shows disabling it changes only `CONFIG_MTK_SCP=y→n`, `CONFIG_RPMSG_MTK_SCP=y→n` and `CONFIG_VIDEO_MEDIATEK_VCODEC_SCP=y→n` (the latter two are dependency-selected), while all 84 required `=y` symbols remain `y` and no new `=m` symbols appear.

Key groups enabled (all matching stock 4.19 values and 5.10 dependencies):

- **Android IPC/shared memory:** `ANDROID_BINDER_IPC=y`, `ANDROID_BINDERFS=y`, `ANDROID_BINDER_DEVICES="binder,hwbinder,vndbinder"`, `ASHMEM=y` (5.10 `ASHMEM` depends on `SHMEM` under `STAGING && ANDROID`, both already `y`), `TMPFS=y` (selects `MEMFD_CREATE=y`).
- **Filesystems/encryption/verity:** `EXT4_FS=y`, ext2/ACL/security, `FS_ENCRYPTION=y`, `FS_ENCRYPTION_INLINE_CRYPT=y` (5.10 has no per-fs `EXT4_FS_ENCRYPTION`/`F2FS_FS_ENCRYPTION`/`F2FS_FS_VERITY` symbols; inline crypt depends on already-enabled `BLK_INLINE_ENCRYPTION=y`), `FS_VERITY=y`, `FS_VERITY_BUILTIN_SIGNATURES=y`, `FUSE_FS=y`, `OVERLAY_FS=y`, `QUOTA/QFMT_V2/QUOTA_TREE/QUOTA_NETLINK_INTERFACE=y`.
- **Dynamic partitions/verity:** `MD=y`, `BLK_DEV_DM=y`, `DM_VERITY=y`, `DM_VERITY_FEC=y`, `DM_CRYPT=y`, `DM_DEFAULT_KEY=y`, `DM_SNAPSHOT=y`, `DM_UEVENT=y`.
- **Modules/kprobes/symbols:** `MODULES=y`, `MODULE_UNLOAD=y`, `MODVERSIONS=y`, `MODULE_SRCVERSION_ALL=y` (stock 4.19 matched), `KPROBES=y`, `KPROBE_EVENTS=y`, `KALLSYMS_ALL=y` + `DEBUG_KERNEL=y` (KernelSU symbol resolution), `HEADERS_INSTALL=y` (exports UAPI headers to `usr/include` for the official KernelSU preinit runner).
- **Android process/wakelock features:** `PSI=y`, `CGROUP_FREEZER=y`, `CGROUP_BPF=y`, `PM_WAKELOCKS=y/LIMIT=100/GC=y`.
- **Connectivity/VPN/tethering/netfilter/crypto:** NETDEVICES + NET_CORE (both `y` in stock 4.19; needed for VETH/TUN and networking core), UNIX, PACKET, BRIDGE, XFRM/ESP/NET_KEY, VETH, TUN, NET_SCHED/NET_CLS_ACT, NF_CONNTRACK/XTABLES/NF_NAT, IPv4/IPv6 iptables filter/mangle/nat + common XT matches, ARM64_CRYPTO + AES/XTS/CTS/CBC/ECB/CTR/HMAC/SHA512 and ARM64 AES CE (ARM64_CRYPTO and NETDEVICES/NET_CORE all `y` in stock 4.19; without them Kconfig silently dropped VETH/TUN/CRYPTO_AES_ARM64* and CI config validation failed), `BLK_DEV_LOOP=y`, stock USB gadget `F_ACC/F_AUDIO_SRC/F_MIDI`.
- **Official KernelSU:** `CONFIG_KSU=y` after reviewed pinned integration (see `docs/KERNELSU_INTEGRATION.md`). `KSU_DEBUG`, `KSU_DISABLE_MANAGER`, `KSU_DISABLE_POLICY` remain unset/default `n`.

## Deliberate exclusions / risks

- **CPU_IDLE stays `n`**: stock 4.19 used MediaTek cpuidle (`ARM_MTK_CPUIDLE=y`), which does not exist in the pinned 5.10 tree. The MTK LPM files exist under `drivers/misc/mediatek/lpm` but are not wired to the 5.10 DTS PSCI idle states, and enabling mainline `ARM_PSCI_CPUIDLE` on this MTK port is untested. Enabling it blindly could change suspend/idle and compilation paths; documented in `docs/KNOWN_ISSUES.md`.
- **Mainline `CONFIG_MTK_SCP` stays disabled** in favour of the legacy `CONFIG_MTK_TINYSYS_SCP_SUPPORT=y` stack retained from `rosemary_defconfig`. This avoids a duplicate `scp_ipi_send`/`__crc_scp_ipi_send` link failure; any MT6785 feature that would depend on the mainline remoteproc driver (which does not list MT6785 compatible strings) remains unvalidated and `NOT TESTED`.
- **DEVTMPFS, SECURITYFS, SECURITY_PATH, NF_TABLES, MODULE_SIG** remain off to match the stock 4.19 config values (baseline already had SELinux/seccomp/BPF).
- Existing baseline extras (`USER_NS`, `CGROUP_DEVICE`, `CGROUP_PIDS`, `IPC_NS`, `ANDROID_VENDOR_HOOKS`) were not removed.
- **Vendor 4.19 modules are not made compatible by enabling `MODULES`/`MODVERSIONS`.** Their vermagic and symbol CRCs belong to a different kernel generation; runtime loading is `NOT TESTED` and expected to require 5.10-built modules.
- Device boot, Binder userspace, F2FS/fscrypt mount, dynamic partitions and hardware remain **NOT TESTED** on hardware.

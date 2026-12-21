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

`packaging/configs/rosemary-android.config` (99 CONFIG symbols, each verified to exist in the pinned 5.10 Kconfig tree) is merged after the clean baseline build with `scripts/kconfig/merge_config.sh -m -O out out/.config` and `make olddefconfig`, then `CONFIG_LOCALVERSION="-NBKERNEL"` is set and the kernel is rebuilt. The effective config is checked by `python3 packaging/scripts/package.py validate-config` in CI.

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
- **DEVTMPFS, SECURITYFS, SECURITY_PATH, NF_TABLES, MODULE_SIG** remain off to match the stock 4.19 config values (baseline already had SELinux/seccomp/BPF).
- Existing baseline extras (`USER_NS`, `CGROUP_DEVICE`, `CGROUP_PIDS`, `IPC_NS`, `ANDROID_VENDOR_HOOKS`) were not removed.
- **Vendor 4.19 modules are not made compatible by enabling `MODULES`/`MODVERSIONS`.** Their vermagic and symbol CRCs belong to a different kernel generation; runtime loading is `NOT TESTED` and expected to require 5.10-built modules.
- Device boot, Binder userspace, F2FS/fscrypt mount, dynamic partitions and hardware remain **NOT TESTED** on hardware.

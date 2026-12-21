# Hardware Support Audit — rosemary (MT6785)

Status: **NOT DEVICE TESTED**. This file records configuration/driver evidence and risks; it does not claim any hardware works on Linux 5.10.

## Source and stock evidence

- Pinned kernel `2c84baa27eb6131c0314d4494f57980c12c0c5e8` contains MediaTek MT6785 drivers and `rosemary_defconfig` selects MTK platform `mt6785`, project `rosemary`, display/touch/camera/audio/GPU/modem/connectivity/USB/UFS/battery/thermal/sensor drivers. Existing drivers were preserved; no driver was removed to make compilation pass.
- Stock 4.19 ramdisk has **0 `.ko` files**; hardware drivers in the stock kernel are largely built-in.
- Stock vendor EROFS image (`vendor.img`, 740,474,880 bytes, extracted locally from owner-supplied super) contains `/vendor/lib/modules` with `modules.load`, `modules.dep`, `modules.alias`, `modules.softdep` and modules including `connfem.ko`, `ccci_plat.ko`, `ccci.ko`, `udc_lib.ko`, `wmt_drv.ko`, `mali.ko`, `fpsgo.ko`, `bt_drv_connac1x.ko`, etc.
- Raw vendor image strings show vermagic values such as `4.19.191-perf-g83a4fd2b1ed4 SMP preempt mod_unload ...` (one with `modversions aarch64`). These modules were built for a 4.19.191 kernel, not 5.10.214.

## Compatibility assessment

| Area | Evidence/config | Status / risk |
|---|---|---|
| CPU/MT6785 platform | `ARCH_MEDIATEK=y`, `MACH_MT6785=y`, MTK platform drivers in pinned source | Compiled; runtime **NOT TESTED** |
| CPU idle/suspend | Stock used `ARM_MTK_CPUIDLE=y`; 5.10 has no such symbol; `CONFIG_CPU_IDLE` kept `n`; MTK LPM present but not wired to PSCI DTS idle states | High risk for idle/suspend power; **NOT TESTED** |
| Binder / shared memory | Enabled `ANDROID_BINDER_IPC`, `BINDERFS`, `ASHMEM`, `TMPFS` per stock/ramdisk evidence | Compiled/config verified in CI; Android runtime **NOT TESTED** |
| Storage | F2FS, UFS/MTK storage, inline encryption backing already in baseline; EXT4/dm-verity/fscrypt/verity/loop added | Compiled; mount/decryption **NOT TESTED** |
| Dynamic partitions / AVB | `MD`, `DM_VERITY/FEC`, `DM_CRYPT`, `DM_SNAPSHOT` enabled; vbmeta untouched; boot AVB flags preserved | Runtime **NOT TESTED** |
| Display/GPU/touch/camera/audio/modem/Wi-Fi/BT/USB/sensors/charging/thermal | MTK in-tree drivers preserved; stock USB gadget functions enabled | **NOT TESTED** |
| Loadable vendor modules | `MODULES`, `MODULE_UNLOAD`, `MODVERSIONS`, `MODULE_SRCVERSION_ALL` enabled to match stock 4.19; no `.ko` shipped in ZIP | **Not ABI-compatible by evidence**: 4.19.191 vermagic/CRCs vs 5.10.214; loading stock vendor modules is not assumed and is **NOT TESTED** |
| DTB/DTBO | `rosemary.dtb` matches stock dtbo entry; `mt6785.dtb` differs from stock boot base FDT; payload has no appended DTBs | Boot DTB selection unproven; **NOT TESTED** |
| MTK SCP / coprocessor | Legacy `CONFIG_MTK_TINYSYS_SCP_SUPPORT=y` retained; mainline `CONFIG_MTK_SCP` disabled (only mt8183/mt8192 and collides with legacy `scp_ipi_send` under `MODVERSIONS`); weak stub exports guarded by reviewed patch | Coprocessor/audio/video SCP runtime **NOT TESTED** |
| KernelSU | Official v3.3.2 integrated and build-verified in CI | Runtime/manager **NOT TESTED** |

## Implications for owner testing

1. First boot must be treated as unvalidated and recoverable via verified boot backup/recovery.
2. If Android boots but Wi-Fi/camera/GPU/etc fail, record `dmesg`, `logcat`, and module load errors; do not assume 4.19 vendor `.ko` files will load on 5.10.
3. Do not flash proprietary blobs or vendor modules from unknown sources. Any future module packaging would require 5.10-built modules, license/provenance review, and explicit owner approval.
4. Hardware support remains `NOT TESTED` until owner-led device evidence is recorded.

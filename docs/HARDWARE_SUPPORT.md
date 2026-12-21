# Hardware Support Audit — rosemary (MT6785)

Status: **NOT DEVICE TESTED**. This file records configuration/driver evidence and risks; it does not claim any hardware works on Linux 5.10.

## Source and stock evidence

- Pinned kernel `2c84baa27eb6131c0314d4494f57980c12c0c5e8` contains MediaTek MT6785 drivers and `rosemary_defconfig` selects MTK platform `mt6785`, project `rosemary`, display/touch/camera/audio/GPU/modem/connectivity/USB/UFS/battery/thermal/sensor drivers. Existing drivers were preserved; no driver was removed to make compilation pass.
- Stock 4.19 ramdisk has **0 `.ko` files**; hardware drivers in the stock kernel are largely built-in.
- Stock vendor EROFS image (`vendor.img`, 740,474,880 bytes, extracted locally from owner-supplied super) contains `/vendor/lib/modules` with `modules.load`, `modules.dep`, `modules.alias`, `modules.softdep` and modules including `connfem.ko`, `ccci_plat.ko`, `ccci.ko`, `udc_lib.ko`, `wmt_drv.ko`, `mali.ko`, `fpsgo.ko`, `bt_drv_connac1x.ko`, etc.
- Raw vendor image strings show vermagic values such as `4.19.191-perf-g83a4fd2b1ed4 SMP preempt mod_unload ...` (one with `modversions aarch64`). These modules were built for a 4.19.191 kernel, not 5.10.214.

## Compatibility assessment

Status vocabulary: **COMPILED (CI)** = builds and static/config evidence exist only; **NOT TESTED** = no phone evidence (the default for all runtime behavior); **PASS/FAIL (device)** are reserved for owner-run phone evidence, none of which exists yet.

| Component | Source / driver evidence (pinned 5.10 tree) | Config evidence (baseline + fragment) | Status / risk |
|---|---|---|---|
| CPU / MT6785 platform | `drivers/misc/mediatek/` platform code, `arch/arm64/configs/rosemary_defconfig` selects platform `mt6785`, project `rosemary` | `ARCH_MEDIATEK=y`, `MACH_MT6785=y`, `MTK_PLATFORM="mt6785"`, `ARCH_MTK_PROJECT="rosemary"` | **COMPILED (CI)**; runtime **NOT TESTED** |
| CPU frequency / OPP / scheduler | `drivers/misc/mediatek/base/power/cpufreq_v1/src/mach/mt6785/`, `drivers/cpufreq/`; pinned 5.10 OPP/static-power tables preserved unchanged | `CPU_FREQ=y`, `CPU_FREQ_DEFAULT_GOV_SCHEDUTIL=y`, `MTK_CPUFREQ_SUGOV_EXT=y`, `MTK_PTPOD=y`, `MTK_STATIC_POWER=y`, `MTK_UNIFY_POWER=y`, `MTK_PBM=y` | **COMPILED (CI)**; **NOT TESTED** (voltage/frequency/thermal behavior unverified) |
| CPU idle / suspend-resume | Stock used `ARM_MTK_CPUIDLE=y` (absent in 5.10); MTK LPM under `drivers/misc/mediatek/lpm` not wired to 5.10 PSCI idle states | `SUSPEND=y`, `PM_SLEEP=y`; `CONFIG_CPU_IDLE=n` deliberately | **High risk** for idle/suspend power; **NOT TESTED** |
| Display / panel / DSI | `drivers/gpu/drm/mediatek/` (V2 DRM/DSI), `arch/arm64/boot/dts/mediatek/mt6785.dts`, `cust_rosemary` display DTSI | `DRM_MEDIATEK=y`, `DRM_MEDIATEK_V2=y` | **COMPILED (CI)**; boot/panel probe **NOT TESTED** |
| Touchscreen | MTK touch driver/DTS (`mediatek/touchscreen.dtsi`, `cust.dtsi`) in pinned tree | selected by `rosemary_defconfig` (preserved) | **COMPILED (CI)**; **NOT TESTED** |
| GPU (Mali) | `drivers/gpu/mediatek/gpu_mali/mali_valhall/mali-r32p1/` and `mali_bifrost/mali-r25p0/`; no vendor GPU firmware blobs bundled | `MTK_GPU_SUPPORT=y`, `MTK_GPU_VERSION="mali valhall r32p1"`, `MTK_GPU_COMMON_DVFS_SUPPORT=y` | **COMPILED (CI)**; firmware/userspace/DVFS **NOT TESTED** |
| Camera | `drivers/misc/mediatek/imgsensor/`, MTK ISP6S camera drivers, `cust_rosemary_camera.dtsi` | `MTK_CAMERA_ISP_SUPPORT=y`, `MTK_CAMERA_ISP_VER="isp6s"`, ISP6S blocks (`RSC/WPE/DPE/MFB/FD/DIP`), `MTK_CAM_CAL=y` | **COMPILED (CI)**; sensor/ISP/HAL **NOT TESTED** |
| Audio / speaker / mic | `sound/soc/mediatek/mt6785`, codecs `mt6359`, `aw87xxx`, `cust_aw87xxx_audio.dtsi` | `SND_SOC=y`, `SND_SOC_MT6785=y`, `SND_SOC_MT6785_MT6359=y`, `SND_SOC_MTK_AUDIO_DSP=y`, `SND_SOC_AW87XXX=y`, `MTK_AUDIODSP_SUPPORT=y`, `MTK_AUDIO_IPI=y` | **COMPILED (CI)**; routing/codec/DSP **NOT TESTED** |
| Modem / cellular / data | MTK modem/CCCI drivers in pinned tree (preserved) | selected by `rosemary_defconfig`; stock 4.19 vendor modules include `ccci.ko` (ABI-incompatible) | **COMPILED (CI)**; calls/data **NOT TESTED** |
| Wi-Fi | `drivers/misc/mediatek/connectivity/` (MT6785 platform), WMT | `MTK_COMBO_WIFI=y`, `MTK_DHCPV6C_WIFI=y` | **COMPILED (CI)**; firmware/connectivity **NOT TESTED** |
| Bluetooth | `drivers/misc/mediatek/btif/`, `drivers/bluetooth/btmtksdio.c`, `btmtkuart.c`; connectivity combo | `MTK_COMBO_BT=y`, `MTK_BTIF=y`, `SND_SOC_MTK_BTCVSD=y` | **COMPILED (CI)**; firmware/coexistence **NOT TESTED** |
| USB / gadget | MTK USB HDRC/OTG, USB configfs; stock gadget functions added | `USB_MTK_HDRC=y`, `USB_MTK_OTG=y`, `USB_CONFIGFS_F_ACC=y`, `USB_CONFIGFS_F_AUDIO_SRC=y`, `USB_CONFIGFS_F_MIDI=y` | **COMPILED (CI)**; enumeration/modes **NOT TESTED** |
| Internal storage / UFS | `drivers/scsi/ufs/ufs-mediatek*`, F2FS/EXT4, inline encryption | `SCSI_UFSHCD=y`, `SCSI_UFS_MEDIATEK=y`, `SCSI_UFS_CRYPTO=y`, F2FS/EXT4/fscrypt/dm-verity enabled | **COMPILED (CI)**; mount/decryption/UFS **NOT TESTED** |
| Dynamic partitions / AVB | DM verity/crypt targets; vbmeta untouched by installer | `MD=y`, `BLK_DEV_DM=y`, `DM_VERITY=y`, `DM_VERITY_FEC=y`, `DM_CRYPT=y`, `DM_SNAPSHOT=y` | **COMPILED (CI)**; logical partition/AVB boot **NOT TESTED** |
| Sensors / fingerprint | `drivers/misc/mediatek/sensors/` (sensor hub/fusion), fingerprint DTS `cust_mt6785_fingerprint.dtsi` | `MTK_SENSOR_SUPPORT=y`, `CUSTOM_KERNEL_SENSORHUB=y`, `CUSTOM_KERNEL_SENSOR_FUSION=y`, `MTK_FINGERPRINT_SUPPORT=y`, `FPC_FINGERPRINT=y`, `GOODIX_FINGERPRINT=y`, `IIO=y` | **COMPILED (CI)**; sensor/fingerprint runtime **NOT TESTED** |
| Charging / battery | `drivers/power/supply/mtk_battery*.c`, `mtk_charger*.c`, MT6360/MT6359P/max1721x, battery/thermal protection preserved | `MTK_CHARGER=y`, `MTK_CHARGER_TYPE_DETECT=y`, `CHARGER_MT6360=y`, `BATTERY_MT6359P=y`, `BATTERY_MAX1721X=y` (no protection disabled) | **COMPILED (CI)**; charging/fuel-gauge/throttling **NOT TESTED** |
| Thermal | `drivers/misc/mediatek/thermal/`, `drivers/thermal/mediatek/`, thermal DTS | `MTK_THERMAL=y`, `MTK_LEGACY_THERMAL=y`, `THERMAL=y`; protections preserved | **COMPILED (CI)**; zones/cooling **NOT TESTED** |
| Memory / ZRAM / swap | Stub/zram/zsmalloc/swap in baseline; low-memory behavior unverified | `ZRAM=y`, `ZSMALLOC=y`, `SWAP=y` | **COMPILED (CI)**; runtime/performance **NOT TESTED** |
| Binder / shared memory | `drivers/android/binder.c`, `binderfs.c`, `drivers/staging/android/ashmem.c`, shmem/tmpfs | `ANDROID_BINDER_IPC=y`, `BINDERFS=y`, `ASHMEM=y`, `TMPFS=y`; stock/ramdisk evidence matched | **COMPILED (CI)**; Android runtime **NOT TESTED** |
| Loadable vendor modules | Stock vendor EROFS `/vendor/lib/modules/*.ko` have vermagic `4.19.191-perf-g83a4fd2b1ed4` | `MODULES=y`, `MODULE_UNLOAD=y`, `MODVERSIONS=y`, `MODULE_SRCVERSION_ALL=y` (matches stock 4.19); no `.ko` shipped in ZIP | **FAIL (ABI by evidence)**: 4.19 modules not compatible with 5.10; loading **NOT TESTED** and not assumed |
| DTB / DTBO | `rosemary.dtb` matches stock dtbo entry; `mt6785.dtb` differs from stock boot base FDT; payload has no appended DTBs | no append/override payload in ZIP; vbmeta/dtbo untouched | Boot DTB selection unproven; **NOT TESTED** |
| MTK SCP / coprocessor | Legacy `drivers/misc/mediatek/scp/rv/` retained; mainline `drivers/remoteproc/mtk_scp*` disabled (mt8183/mt8192 only, duplicate `scp_ipi_send`) | `MTK_TINYSYS_SCP_SUPPORT=y`; `# CONFIG_MTK_SCP is not set`; weak-stub exports guarded by reviewed patch | **COMPILED (CI)**; coprocessor/SCP runtime **NOT TESTED** |
| KernelSU | Official v3.3.2 pinned/integrated hooks via CI | `CONFIG_KSU=y`, manager default `me.weishu.kernelsu`, preinit runner enabled via `HEADERS_INSTALL=y` | **COMPILED (CI)**; manager/root runtime **NOT TESTED** |

## Implications for owner testing

1. First boot must be treated as unvalidated and recoverable via verified boot backup/recovery.
2. If Android boots but Wi-Fi/camera/GPU/etc fail, record `dmesg`, `logcat`, and module load errors; do not assume 4.19 vendor `.ko` files will load on 5.10.
3. Do not flash proprietary blobs or vendor modules from unknown sources. Any future module packaging would require 5.10-built modules, license/provenance review, and explicit owner approval.
4. Hardware support remains `NOT TESTED` until owner-led device evidence is recorded.

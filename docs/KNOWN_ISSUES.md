# Known Issues and Open Risks

All items below remain open unless marked otherwise. Overall status: **COMPILED — NOT DEVICE VALIDATED**.

1. **No phone validation at all:** boot, display, touch, GPU/Mali, camera, audio, modem, Wi-Fi/Bluetooth, USB, UFS/storage, sensors, charging, battery, thermal, suspend/idle and Android 17 runtime are `NOT TESTED`.
2. **Supplied boot image is not proven pristine stock:** owner-supplied `boot.img` is W4xOne TWRP/hybrid recovery-as-boot (4.19.325-hyperkernel_01820261209), though matching ROM layout. A pristine matching HyperOS stock boot image still needs owner verification for rollback certainty.
3. **DTB/DTBO boot path unproven:** built 5.10 `rosemary.dtb` matches stock dtbo entry/FDT[1], but built `mt6785.dtb` differs from stock boot FDT[0]; built `Image.gz-dtb` has no appended DTBs because 5.10 lacks `CONFIG_BUILD_ARM64_APPENDED_DTB_IMAGE` Kconfig symbols. Installer preserves boot header dtb section and ramdisk; whether bootloader selects compatible DTB is unproven.
4. **Vendor 4.19 modules cannot be assumed loadable on 5.10:** stock vendor EROFS `/vendor/lib/modules/*.ko` have vermagic `4.19.191-perf-...` and symbol CRCs from 4.19; enabling `CONFIG_MODULES`/`MODVERSIONS` matches stock config but does not change ABI. Loading vendor modules/runtime is `NOT TESTED` and expected to fail unless 5.10-compatible modules exist.
5. **CPU idle/suspend:** `CONFIG_CPU_IDLE` stays `n` because stock MTK cpuidle symbol does not exist in pinned 5.10 and LPM/PSCI idle integration is unverified. Power/suspend behavior risk.
6. **KernelSU runtime untested:** official v3.3.2 builds with version 32767/preinit runner/symbols in CI, but manager APK is not bundled and phone detection/root is `NOT TESTED`. Legacy MTK 5.10.214 is not GKI; runtime compatibility unknown.
7. **Backup/restore not phone-tested:** backup ordering/hash verification and fail-closed abort are host-tested; real recovery busybox/sdcard behavior and restore are `NOT TESTED`. Installing from ephemeral `/tmp`/sideload without persistent storage aborts.
8. **TWRP/hybrid recovery-as-boot assumptions:** AK3 repacks boot v2 with preserved ramdisk/dtb; `PATCH_VBMETA_FLAG=0` avoids vbmeta changes; flashing replaces the recovery-as-boot kernel/ramdisk-preserved image. Real behavior unproven.
9. **AnyKernel3 tools are 32-bit ARM:** CI cannot execute them on x86_64; structural validation uses Python parser/fixtures and host mocks, not real on-device magiskboot repack.
10. **Config differences from stock remain documented:** DEVTMPFS/SECURITYFS/SECURITY_PATH/NF_TABLES/MODULE_SIG stay off matching stock; baseline extras USER_NS/CGROUP_DEVICE/CGROUP_PIDS/IPC_NS retained. No random configs added.
11. **License/notice audit:** upstream kernel and packaging binaries retain their own notices; full per-file vendor/MTK notice review remains pending. No proprietary blobs/modules committed.
12. **No OTA/Release/Telegram/merge:** no GitHub Release created, no Telegram message sent, no merge to `main`, no phone flashed/rebooted by agent/CI.

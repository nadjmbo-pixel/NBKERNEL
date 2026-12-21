# Device Tree / DTB / DTBO Audit

Status: structural audit and builds complete in CI; hardware boot/DTB selection **NOT TESTED**.

## Supplied firmware evidence (owner-provided, not committed)

Archive: `HyperOS_Rosemary_OS4.0.8.XBNMIXM.D02_hybrid_Recovery.zip` (`https://pixeldrain.com/u/ehTLYPRF`). Only hashes/structural facts are recorded; proprietary images are never committed.

- `dtbo.img` (8,388,608 bytes, SHA-256 `557087d0a6aa056cbc2e0283a06764dea71764298c5d763633b620efc5515c6e`): big-endian DTBO table magic `0xd7b7ab1e`, total_size 50,512, header 32, entry 32, count 1, entry offset 64; entry 0 size 50,448, id 0, revision 0, FDT SHA-256 `278566f972847449c1db20d01270c5c80c7521885f8a3beaea23a29bb3c90b44`.
- `boot.img` (67,108,864 bytes, SHA-256 `db3bae0657adb85edabf517e77ed586b3839d889ee45997260ab9bc9d288c65f`): Android boot header v2, page 2048, header_size 1660, os_version `0x18000189`, cmdline `bootopt=64S3,32N2,64N2 buildvariant=userdebug`. This image is the supplied **W4xOne TWRP/hybrid recovery-as-boot** image (`Linux 4.19.325-hyperkernel_01820261209`, ramdisk props `twrp_rosemary`, recovery.fstab/init.recovery.*). It is **not proven to be a pristine HyperOS stock boot image**.
- Header `dtb` section (168,449 bytes, SHA-256 `a9dbc919fbe655985d3b4ef7b71d46d4a111d7bc164d5d8503d0097c11a183d1`) is a DTBO table containing one FDT (168,385 bytes, SHA-256 `149276262a1b7f387c7266aac3ae0e3e77d26fe8b64f1830fc55136366eb96ea`, root compatible `mediatek,MT6785`).
- Kernel section (16,670,459 bytes, gzip) decompresses to ARM64 Image (33,740,816 bytes) followed by two appended FDTs: base FDT 168,385 bytes (`14927626...`) and overlay FDT 50,448 bytes (`278566f9...` = 5.10-built `rosemary.dtb` and stock `dtbo.img` entry).

## Pinned 5.10 device tree behavior

- `arch/arm64/boot/dts/mediatek/Makefile` builds `mt6785.dtb` (base DTS `mt6785.dts`) and `rosemary.dtb` (`rosemary.dts` = `/plugin/;` DTBO overlay with device-specific dtsi includes).
- `rosemary.dtb` built from the pinned 5.10 tree is 50,448 bytes, SHA-256 `278566f972847449c1db20d01270c5c80c7521885f8a3beaea23a29bb3c90b44` — **bit-identical** to the stock `dtbo.img` entry and stock kernel's appended overlay FDT.
- `mt6785.dtb` built from pinned 5.10 (prior run size 169,964 bytes, SHA-256 `ff35bf317754f7b3b83c6a31999cf00f3a02b5477f5646f8d7bf62c2f3824e8e`) is **not identical** to stock boot FDT[0] (168,385 bytes, `14927626...`). Driver/DT bindings changed between 4.19 and 5.10; hardware behavior is unproven.
- 5.10 `arch/arm64/boot/Makefile` still references `CONFIG_BUILD_ARM64_APPENDED_DTB_IMAGE_NAMES` for `DTB_NAMES`, but the pinned 5.10 tree has **no Kconfig symbol** for `BUILD_ARM64_APPENDED_DTB_IMAGE*` (stock 4.19 had `CONFIG_BUILD_ARM64_APPENDED_DTB_IMAGE=y`, names `"mediatek/mt6785"`, overlay names `"mediatek/rosemary"`). Non-existent Kconfig symbols are not injected. Consequently the built `Image.gz-dtb` has 0 appended DTBs and equals `Image.gz`.
- Pinned 5.10 `mt6785.dts` CPU nodes use PSCI with idle-states; `CONFIG_CPU_IDLE` remains disabled in the NBKERNEL fragment (documented known issue).

## Boot image handling decision

- The ZIP ships **only** `Image.gz-dtb` (no `dtb`, `dtbo.img`, `recovery_dtbo`, DLKM payloads or ramdisk patches). AnyKernel3/magiskboot repack replaces the kernel while preserving the existing boot image ramdisk, header fields and existing `dtb` section; `dtbo` partition is separate and never written.
- Because the new kernel has no appended DTBs while the stock-TWRP hybrid boot carried FDTs both in the header `dtb` section and appended after the kernel, the bootloader/kernel DTB selection path is **unproven** on this phone. Do not claim DTB/boot compatibility without device evidence.
- CI structurally validates built DTBs, ARM64 Image/gzip payload, and a synthetic boot v2 + DTBO table fixture built from the real `rosemary.dtb` and payload using `package.py validate-boot`; host tests cover parser rejection cases. Real magiskboot repack and phone boot remain `NOT TESTED`.

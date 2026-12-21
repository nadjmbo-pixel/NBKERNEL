# Release Checklist

Release status must remain **COMPILED — NOT DEVICE VALIDATED** until real device evidence exists. Never label the ZIP "READY TO FLASH", never auto-create a GitHub Release, never auto-merge to `main`, never force-push.

## Completed / automated gates

- [x] Work on `opencode/rosemary-5.10-work` only; small commits; no force-push/history rewrite; no auto-merge to `main`.
- [x] Preserve NBKERNEL name/branding, existing drivers/features, prior reports/history; no proprietary blobs/keys committed.
- [x] Pinned kernel source/toolchain recorded in CI (`5.10.214`, Android Clang r522817, `LLVM=1 LLVM_IAS=1`).
- [x] Clean baseline `5.10.214-Genesis` built before NBKERNEL changes.
- [x] Evidence-backed Android config fragment merged and effective config validated: Binder/BinderFS/ashmem/TMPFS/EXT4/fscrypt/verity/dm-verity/dm-crypt/modules/modversions/kprobes/quota/FUSE/overlay/PSI/cgroup/wakelocks/netfilter/crypto/KSU=y.
- [x] Official KernelSU v3.3.2 pinned tag/commit/full history/tarball/license hashes verified; reviewed `mtk_stubs.c` weak-export guard patch applied after clean baseline; mainline `CONFIG_MTK_SCP` disabled in favour of the legacy MT6785 SCP stack; hooks applied idempotently; version 32767, manager package, preinit runner and symbols verified in build.
- [x] Built DTB/Image/boot v2 + DTBO/FDT synthetic layout validated structurally; host parser positive/negative tests pass.
- [x] Host packaging/installer tests pass: 87 checks including patch guard/config checks, device/slot/layout/payload rejection, mandatory backup after `dump_boot` and before `write_boot`, fail-closed backup errors, ZIP tamper/checksum rejection.
- [x] Recovery ZIP fail-closed for rosemary-only/A-B active slot only; no extra partition payloads; preserves ramdisk/existing boot DTB; vbmeta untouched; backup `.img`/`.sha256`/`.txt` required before replacement.
- [x] CI displays PASS/FAIL/NOT TESTED and uploads recovery ZIP, build outputs, logs, checksums and validation summary.
- [x] All required docs present under `docs/` and linked from `README.md`; source/license pins recorded in `SOURCES.md`/`manifest/sources.json`.

## NOT TESTED / owner-required before any stronger claim

- [ ] Device boot on rosemary with this exact ZIP/kernel (no evidence yet).
- [ ] Android 17 userspace/Binder/ashmem, F2FS/fscrypt/dm-verity/logical partitions mount.
- [ ] Display, touch, GPU/Mali, camera, audio, modem/calls, Wi-Fi/BT, USB, sensors, charging, battery, thermal, suspend/idle (`CPU_IDLE` off).
- [ ] Official KernelSU manager/root runtime on phone; matching manager APK installed manually by owner.
- [ ] Vendor 4.19.191 module ABI loading on 5.10 (expected incompatible; not claimed).
- [ ] Real recovery backup creation/verification and restore rollback on phone.
- [ ] Pristine stock HyperOS boot image verified (supplied boot is W4xOne TWRP/hybrid recovery-as-boot).
- [ ] True magiskboot repack/boot DTB selection path on hardware.

## Final gate

CI PASS means only `COMPILED — NOT DEVICE VALIDATED` / `PACKAGE CHECKS PASSED` / `DEVICE BOOT TEST: NOT TESTED` / `HARDWARE VALIDATION: NOT TESTED` / `KERNELSU RUNTIME: NOT TESTED`. Any release text implying boot/hardware/KernelSU works must wait for owner device evidence and explicit approval.

# NBKERNEL 5.10 build, packaging, and validation record

Updated: 2026-12-21

## Truthful status vocabulary

- `BUILD SUCCESS` — kernel compilation completed; it does **not** prove boot.
- `PACKAGE CHECKS PASSED` — archive structure and host-side installer tests
  passed; it does **not** prove phone/recovery behavior.
- `DEVICE BOOT TEST: NOT TESTED`
- `HARDWARE VALIDATION: NOT TESTED`

No phone flashing, fastboot, sideloading, reboot-to-bootloader, or partition
write was performed. All kernel builds and packaging run on GitHub Actions
`ubuntu-22.04` hosts; host packaging tests also run locally on the phone-side
workspace without touching any device.

## Pinned inputs

| Input | Pin | Notes |
|---|---|---|
| Kernel source | `Youffx/android_kernel_xiaomi_mt6785_5.10` @ `2c84baa27eb6131c0314d4494f57980c12c0c5e8` (branch `legacy`) | Git submodule `kernel/` gitlink equals this commit; workflow checks `git rev-parse HEAD` equals gitlink and pin |
| Kernel version | Linux `5.10.214` | From pinned top-level `Makefile` (`VERSION`/`PATCHLEVEL`/`SUBLEVEL`), verified in workflow |
| Defconfig | `arch/arm64/configs/rosemary_defconfig` | `CONFIG_MTK_PLATFORM="mt6785"`, `CONFIG_ARCH_MTK_PROJECT="rosemary"`, `CONFIG_LOCALVERSION="-Genesis"` |
| Baseline | Unmodified pinned source + `rosemary_defconfig` | Built and verified first, release expected `5.10.214-Genesis` |
| Branding | `CONFIG_LOCALVERSION="-NBKERNEL"` via `scripts/config --file out/.config --set-str LOCALVERSION "-NBKERNEL"` after baseline success | Release expected `5.10.214-NBKERNEL`; upstream version not falsified |
| Compiler | Android Clang `r522817` from `android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+archive/refs/heads/main/clang-r522817.tar.gz` | Installed fresh on runner; archive SHA-256 recorded in `toolchain-info.txt` |
| Cross tools | Android Clang `r522817` bundle with `LLVM=1 LLVM_IAS=1` | `LLVM=1` selects `clang`, `ld.lld`, `llvm-ar`, `llvm-nm`, `llvm-objcopy`, `llvm-objdump`, `llvm-readelf`, `llvm-strip` from the prebuilt toolchain; `LLVM_IAS=1` selects Clang integrated assembler; `scripts/Makefile.clang` sets `--target=aarch64-linux-gnu` for `ARCH=arm64`; host tools use host `gcc` |
| AnyKernel3 template | `osm0sis/AnyKernel3` @ `41f04bdb4ee30a44e429c2c1131d5e8bb32b15f1` | Tarball fetched via `packaging/scripts/fetch-anykernel3.sh`; SHA-256 `792b37fec7d1221570a4f1deb777a2d2cb8261596b1465a70bd7abfb30e268a2` verified before extraction |
| Boot-layout evidence | `LineageOS/android_device_xiaomi_rosemary` @ `5f6de9f809b13816687e946b0ff67b236ba3b5a3` (`lineage-24.0`) | `BoardConfig.mk` SHA-256 `0ad223739d92dcdc63c33ea670c2b69433f02fd41931fa5d2590bf838af9d59c`; `rootdir/etc/fstab.mt6785` SHA-256 `37d7392dfad833e88fe4293844e2ae5182b53bea6927cbaa81ba3e1f18a0073f` |

## Exact build recipe (workflow `.github/workflows/build-5.10.yml`)

Environment/tool setup: `ubuntu-22.04`, dependencies `bc bison build-essential
curl flex git libelf-dev liblz4-tool libncurses-dev libssl-dev lzop python3
rsync unzip zip zlib1g-dev`, Android Clang `r522817` added to `PATH`.

Compute arguments used for every kernel make invocation:

```sh
MAKE_ARGS=(O=out ARCH=arm64 LLVM=1 LLVM_IAS=1)
```

The pinned tree (`scripts/Makefile.clang`) selects `--target=aarch64-linux-gnu`
for `ARCH=arm64` when `CROSS_COMPILE` is empty; `LLVM=1` selects the LLVM
binutils (`ld.lld`, `llvm-ar`, `llvm-nm`, `llvm-objcopy`, etc.) and
`LLVM_IAS=1` forces Clang integrated assembler. This matches the previously
successful pin in this repository; the earlier failed attempt used a
mixed GNU-binutils experiment and was removed.

### 1. Unmodified baseline first

```sh
export LOCALVERSION=
make O=out ARCH=arm64 LLVM=1 LLVM_IAS=1 rosemary_defconfig
make O=out ARCH=arm64 LLVM=1 LLVM_IAS=1 olddefconfig
make O=out ARCH=arm64 LLVM=1 LLVM_IAS=1 -j$(nproc) Image.gz-dtb
```

The workflow then saves `baseline.config`, `baseline.kernel.release`,
`baseline-config.log`, `baseline-build.log`, checks that
`CONFIG_LOCALVERSION="-Genesis"` and release `5.10.214-Genesis`, checks that
`Image`, `Image.gz`, `Image.gz-dtb`, `mt6785.dtb`, and `rosemary.dtb` exist
non-empty, and records their SHA-256 hashes. If the baseline fails, the
branding step does not run.

### 2. NBKERNEL localversion after baseline success

```sh
export LOCALVERSION=
scripts/config --file out/.config --set-str LOCALVERSION "-NBKERNEL"
make O=out ARCH=arm64 LLVM=1 LLVM_IAS=1 olddefconfig
make O=out ARCH=arm64 LLVM=1 LLVM_IAS=1 -j$(nproc) Image.gz-dtb
```

`LOCALVERSION=` is exported as an empty environment variable so the pinned
`scripts/setlocalversion` does not append its scm-derived `+` suffix when the
detached checkout is not at a tagged commit (the first CI attempt with the new
workflow failed its strict baseline release assertion for that reason). The workflow verifies
`CONFIG_LOCALVERSION="-NBKERNEL"`, release `5.10.214-NBKERNEL`, required output files, embeds `Linux version
5.10.214-NBKERNEL` in `Image` (checked with `strings`/`grep`), records whether
`Image.gz-dtb` byte-equals `Image.gz`, saves `kernel.config`, `System.map`,
`kernel.release`, `build.log`, `toolchain-info.txt`, `source-info.txt`,
`build-timestamp.txt`, `build-command.txt`, and output SHA-256s.

### 3. Package recovery ZIP from this exact build only

The `package-recovery` job runs only if `packaging-tests` and `build-legacy`
both succeeded. It downloads `NBKERNEL-5.10-build-<run_number>`, fetches and
verifies pinned AnyKernel3, and runs:

```sh
python3 packaging/scripts/package.py build \
  --build-dir "<downloaded build-output dir>" \
  --ak3-dir ak3 \
  --overlay-dir packaging/anykernel \
  --dist-dir dist \
  --workdir "$RUNNER_TEMP" \
  --source-commit 2c84baa27eb6131c0314d4494f57980c12c0c5e8 \
  --kernel-release 5.10.214-NBKERNEL \
  --kernel-version 5.10.214 \
  --defconfig arch/arm64/configs/rosemary_defconfig \
  --compiler "$(cat "$build_dir/compiler-version.txt")" \
  --cross-compile "LLVM=1 LLVM_IAS=1 (clang --target=aarch64-linux-gnu via scripts/Makefile.clang)" \
  --toolchain-details "$(tr '\n' ';' < "$build_dir/toolchain-info.txt")" \
  --build-command "$(tr '\n' ';' < "$build_dir/build-command.txt")" \
  --build-timestamp "$(cat "$build_dir/build-timestamp.txt")" \
  --ak3-commit 41f04bdb4ee30a44e429c2c1131d5e8bb32b15f1 \
  --ak3-tarball-sha256 792b37fec7d1221570a4f1deb777a2d2cb8261596b1465a70bd7abfb30e268a2
```

`NBKERNEL_TELEGRAM_CHANNEL` is passed from repository variable
`${{ vars.NBKERNEL_TELEGRAM_CHANNEL }}`; unset/empty omits the Telegram line;
invalid non-empty values fail the package job. Then the job explicitly
re-validates ZIP layout/payload checksum, verifies `SHA256SUMS` with both
`package.py` and `sha256sum -c`, runs `unzip -t`, prints ZIP entries and
`BUILD_INFO.txt`, and uploads:

- `NBKERNEL-rosemary-5.10-recovery-<run_number>` (retention 30 days):
  `dist/**` (recovery ZIP, raw `Image`, `Image.gz`, `Image.gz-dtb`, `dtbs/`,
  `kernel.config`, `System.map`, `BUILD_INFO.txt`, `SHA256SUMS`, build logs and
  metadata) plus `package.log`.
- `NBKERNEL-5.10-build-<run_number>` (always uploaded, retention 14 days):
  build outputs and complete baseline/branding logs/config/toolchain info.
- `NBKERNEL-5.10-packaging-tests-<run_number>` and
  `NBKERNEL-5.10-package-log-<run_number>` (retention 14 days): test/package
  logs.

No workflow step creates a GitHub Release, sends Telegram messages, uses
secrets/PATs, force-pushes, flashes/sideloads/reboots, or writes a partition.

## Host validation already completed

Local host test run on 2026-12-21 with the pinned AnyKernel3 template:

```sh
NBK_TEST_AK3_DIR=/tmp/.../AnyKernel3-41f04bdb4ee30a44e429c2c1131d5e8bb32b15f1 \
  bash packaging/tests/run_tests.sh
```

Result: **PASSED=72 FAILED=0 — ALL HOST PACKAGING/INSTALLER TESTS PASSED**.
These tests use a synthetic dummy ARM64 header/FDT fixture for packaging
logic tests and explicitly do not compile or flash a real kernel. Failure
cases proven to abort before any write call (`dump_boot`/`write_boot` marker
absent): wrong device identity (`secret`), empty identity, missing partition
directory, missing boot path, unslotted boot fallback, slot/path mismatch,
unsupported `_c` slot, missing slot suffix, missing payload, non-gzip payload,
and unexpected `dtbo` payload. Also verified: invalid ZIP structures
(enclosing directory, missing `LICENSE`, missing payload, speculative
`dtbo.img`, placeholder directory, injected banner line), wrong payload
checksum, and tampered `Image` checksum mismatch. Telegram validation accepts
unset, `https://t.me/<5-32>` and `@<5-32>` and rejects newline/shell
metacharacter/http values. Both happy paths (`_a` resolving `boot_a`, `_b`
resolving `boot_b`) reach stubbed AK3 `dump_boot`/`write_boot`; all checks
target mock paths under a temporary directory, never a real device.

## GitHub Actions run result (branch `opencode/rosemary-5.10-work`)

Status when this document was committed: workflow triggered on push to
`opencode/rosemary-5.10-work`; exact run ID, commit, compiler version,
artifact names/sizes, and SHA-256 hashes are appended below after the run
completes.

- Workflow run: **pending first run**
- Baseline build: **pending**
- Branded build: **pending**
- Packaging tests on Actions: **pending**
- Recovery ZIP / dist artifact: **pending**
- Device boot test: **NOT TESTED**
- Hardware validation: **NOT TESTED**
- Phone flashed/modified: **no**

## Observed source facts and open technical blockers

1. Pinned kernel version is Linux `5.10.214`; `rosemary_defconfig` carries
   `CONFIG_LOCALVERSION="-Genesis"` and `CONFIG_LOCALVERSION_AUTO` is not set.
2. Pinned DTS Makefile builds `mt6785.dtb` and `rosemary.dtb` from
   `arch/arm64/boot/dts/mediatek/`; `Image.gz-dtb` depends on `dtbs` and
   `Image.gz`. `CONFIG_BUILD_ARM64_APPENDED_DTB_IMAGE_NAMES` is not set, so
   `Image.gz-dtb` is expected to equal `Image.gz`; the workflow/package script
   record the actual comparison rather than assuming it.
3. `rosemary_defconfig` does **not** explicitly enable
   `CONFIG_ANDROID_BINDER_IPC` or `CONFIG_ASHMEM` (their Kconfig defaults are
   `n`), even though Binder/ashmem driver sources exist. This is a flagged
   Android userspace/boot risk in `docs/ROSEMARY_COMPATIBILITY.md`; it was not
   silently changed in this build-only pass.
4. No KernelSU integration exists in the pinned 5.10 tree; 4.19 SukiSU patches
   were not applied. KernelSU root is not claimed/provided.
5. No runtime boot, display, touch, camera, audio, GPU, modem, Wi-Fi/Bluetooth,
   USB, storage, sensor, charging, thermal, suspend, or battery validation has
   been done. `DEVICE BOOT TEST: NOT TESTED` and `HARDWARE VALIDATION: NOT
   TESTED` must remain until maintainer-led validation is documented.
6. Licensing: kernel `COPYING` is GPL-2.0 WITH Linux-syscall-note; inspected
   MTK/DTS files carry SPDX GPL-2.0; full vendor per-file notice audit is still
   pending. AnyKernel3 upstream `LICENSE` is retained verbatim in the ZIP;
   upstream tools binaries retain their own upstream provenance/licenses.
7. No stock HyperOS firmware boot image was supplied/inspected; boot-layout
   evidence is from LineageOS rosemary device metadata. Installer repacks the
   existing on-device boot image with AK3 to preserve ramdisk/DTB, but runtime
   recovery compatibility is untested.

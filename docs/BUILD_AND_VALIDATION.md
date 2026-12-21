# NBKERNEL 5.10 build, packaging, and validation record

> **Historical phase notice:** Evidence below is from the earlier build (run 50836331748, before Android-compat config/KernelSU/boot backup). Current pipeline/run results are in `docs/BUILD_VALIDATION.md` and `docs/CHAT_REPORT.md`. Current status remains **COMPILED — NOT DEVICE VALIDATED**.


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

Successful run: [Actions run 50836331748](https://github.com/nadjmbo-pixel/NBKERNEL/actions/runs/50836331748)
(run #4 of workflow `NBKERNEL 5.10 - build and validate recovery package`).

- Branch / commit: `opencode/rosemary-5.10-work` at
  `024ff8572851e7a1f475aa17336abc91829db21e`; run created
  `2026-12-21T15:38:53Z`.
- Jobs: `packaging-tests` **success** (9s), `build-legacy` **success**
  (11m 25s), `package-recovery` **success** (9s). No GitHub Release was
  published, no Telegram message was sent, no secret/PAT was used, and no
  phone or partition was accessed or modified.
- Actions packaging tests: **PASSED=72 FAILED=0 — ALL HOST
  PACKAGING/INSTALLER TESTS PASSED** (`NBKERNEL-5.10-packaging-tests-4`).
- Baseline build: pinned source built unmodified with `export LOCALVERSION=`
  and `LLVM=1 LLVM_IAS=1`; strict check passed with release
  `5.10.214-Genesis` (`baseline.kernel.release`, 17 bytes). The full
  `baseline.config` vs `kernel.config` diff is exactly one line:
  `CONFIG_LOCALVERSION="-Genesis"` -> `CONFIG_LOCALVERSION="-NBKERNEL"`.
- Branded build: strict check passed with release `5.10.214-NBKERNEL`
  (`kernel.release`, 18 bytes); `Image` embeds
  `Linux version 5.10.214-NBKERNEL (...) #2 SMP PREEMPT Mon Dec 21 15:50:07 UTC 2026`;
  build timestamp `2026-12-21T15:50:12Z`.
- Environment: `ubuntu-22.04`, Android Clang r522817 bundle
  (`Android (11967740, +pgo, +bolt, +lto, +mlgo, based on r522817) clang version 18.0.1
  (https://android.googlesource.com/toolchain/llvm-project d8003a456d14a3deb8054cdaa529ffbf02d9b262)`),
  LLD 18.0.1, clang archive SHA-256
  `379100f21159561b5c007c85dfc7acf8f0febf87384463adbd7371300d94491e`,
  GNU Make 4.3, Python 3.10.12.
- Source identity: `Youffx/android_kernel_xiaomi_mt6785_5.10` @
  `2c84baa27eb6131c0314d4494f57980c12c0c5e8`;
  `rosemary_defconfig` SHA-256
  `7975a623c21d4d7119f26e5e59bc264f66177a98600b642db76e82a851ad6e23`;
  `COPYING` SHA-256
  `fb5a425bd3b3cd6071a3a9aff9909a859e7c1158d54d32e07658398cd67eb6a0`.
- Build outputs from this exact run:
  - `Image`: 34,880,000 bytes, SHA-256 `03b1c701d0249a20dfb7e5a46add1967ed720f35939af373a787ced5cacf8442`.
  - `Image.gz`: 13,856,562 bytes, SHA-256 `f8ccc8e43f5905a3148385e5b8e13dda7b1d004ef68adad96eb48af842b32dcb`.
  - `Image.gz-dtb`: 13,856,562 bytes, SHA-256 `f8ccc8e43f5905a3148385e5b8e13dda7b1d004ef68adad96eb48af842b32dcb`
    (byte-identical to `Image.gz`; **0 appended DTB bytes**; gzip decompresses to the 34,880,000-byte ARM64 `Image`).
  - `dtbs/mt6785.dtb`: 169,964 bytes, SHA-256 `ff35bf317754f7b3b83c6a31999cf00f3a02b5477f5646f8d7bf62c2f3824e8e`.
  - `dtbs/rosemary.dtb`: 50,448 bytes, SHA-256 `278566f972847449c1db20d01270c5c80c7521885f8a3beaea23a29bb3c90b44`.
  - `System.map`: 3,913,095 bytes, SHA-256 `c21f3ef36591a07d79dfad83888627f24178bece56ccb7bcfa2c03a60dd21083`.
  - `kernel.config`: 162,109 bytes, SHA-256 `952070304db1f989c711e1cd17c918b867cd8728ee77a2d6a8e7396fc5e46ed4`.
- Recovery ZIP: `NBKERNEL-rosemary-5.10-5.10.214-NBKERNEL-recovery.zip`,
  **16,922,954 bytes**, SHA-256
  `bf2c77d84b0d75a27aa8fd2f9c550a3d3c21985be2333cdcd26143dcad69c41d`,
  16 entries, payload SHA-256 `f8ccc8e43f5905a3148385e5b8e13dda7b1d004ef68adad96eb48af842b32dcb`.
  Packaging validated the ZIP before/after copy, verified all **26** checksums
  in `SHA256SUMS` (both `package.py` and `sha256sum -c`), passed `unzip -t`,
  and printed the ZIP layout/`BUILD_INFO.txt` to `package.log`.
- DTB payload note: this build's `Image.gz-dtb` contains **no appended DTB
  bytes** (it is identical to `Image.gz`). The compiled `mt6785.dtb` and
  `rosemary.dtb` are delivered as separate validated dist artifacts, not in
  the recovery ZIP. AnyKernel3 therefore repacks with the existing boot-image
  DTB; kernel/DTB binding compatibility with that existing DTB remains
  **UNTESTED**.
- Earlier CI attempts in this branch failed before packaging: run
  `50827354162` used an unproven mixed GNU-binutils/ccache recipe and failed
  the baseline build; run `50832396284` switched to the verified
  `LLVM=1 LLVM_IAS=1` recipe, built successfully, then failed the strict
  baseline release assertion because `scripts/setlocalversion` appended `+`
  on the untagged checkout. Exporting empty `LOCALVERSION=` fixed that, and
  run `50836331748` passed every gate.

### Actions artifacts (run #4)

GitHub reports the following artifact archive sizes/digests (these digests are
for GitHub's outer artifact ZIP, not the inner recovery ZIP):

| Artifact | Role | GitHub size | GitHub artifact digest | Retention |
|---|---|---|---|---|
| `NBKERNEL-rosemary-5.10-recovery-4` | `dist/**` (recovery ZIP, raw `Image`, `Image.gz`, `Image.gz-dtb`, `dtbs/`, config, `System.map`, `BUILD_INFO.txt`, `SHA256SUMS`, logs/metadata) + `package.log` | 57.1 MB | `sha256:8b82e58567e0086ee0545ededa2f7626193f17efbb196356185419406a0adfc0` | 30 days |
| `NBKERNEL-5.10-build-4` | build outputs, baseline/branding configs/logs, toolchain/source metadata | 40.9 MB | `sha256:b07105cf03371c33ff87c96597872653e31056e40cb29a931e8463a7eadf8511` | 14 days |
| `NBKERNEL-5.10-packaging-tests-4` | Actions packaging test log (`PASSED=72 FAILED=0`) | 1.33 KB | `sha256:30aa9a859370bb60be9f037776827ff33c8664224007d969933331a150fb51a3` | 14 days |
| `NBKERNEL-5.10-package-log-4` | package validation log including `BUILD_INFO.txt` and dist file list | 2.46 KB | `sha256:939c7ecb90e4a565d62f5f757eb355d2c4be5135af6b8e955c5f4077019cc665` | 14 days |

Download artifacts from the Actions run page
(<https://github.com/nadjmbo-pixel/NBKERNEL/actions/runs/50836331748>);
GitHub may require being signed in. The raw kernel was not flashed anywhere.
Final status:

- Workflow run: **SUCCESS** (`50836331748`, run #4)
- Baseline build: **SUCCESS** (`5.10.214-Genesis`, unmodified config)
- Branded build: **SUCCESS** (`5.10.214-NBKERNEL`, config diff = localversion only)
- Packaging tests on Actions: **SUCCESS** (`PASSED=72 FAILED=0`)
- Recovery ZIP / dist artifact: **BUILT + PACKAGE CHECKS PASSED**
- Device boot test: **NOT TESTED**
- Hardware validation: **NOT TESTED**
- Phone flashed/modified: **no**

## Observed source facts and open technical blockers

1. Pinned kernel version is Linux `5.10.214`; `rosemary_defconfig` carries
   `CONFIG_LOCALVERSION="-Genesis"` and `CONFIG_LOCALVERSION_AUTO` is not set.
2. Pinned DTS Makefile builds `mt6785.dtb` and `rosemary.dtb` from
   `arch/arm64/boot/dts/mediatek/`; `Image.gz-dtb` depends on `dtbs` and
   `Image.gz`. `CONFIG_BUILD_ARM64_APPENDED_DTB_IMAGE_NAMES` is not set, and
   run `50836331748` confirmed `Image.gz-dtb` is byte-identical to `Image.gz`
   with **0 appended DTB bytes** (`payload-comparison.txt`).
3. `rosemary_defconfig` does **not** explicitly enable
   `CONFIG_ANDROID_BINDER_IPC` or `CONFIG_ASHMEM`; effective `kernel.config`
   from run `50836331748` confirms `# CONFIG_ANDROID_BINDER_IPC is not set`
   and `# CONFIG_ASHMEM is not set` even though Binder/ashmem driver sources
   exist. It also confirms `# CONFIG_MODULES is not set`. These are flagged
   Android userspace/boot risks in `docs/ROSEMARY_COMPATIBILITY.md`; they were
   not silently changed in this build-only pass.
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

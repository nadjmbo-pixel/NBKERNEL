# OpenCode execution task — import and port NBKERNEL Linux 5.10

You are working inside the user's repository: https://github.com/nadjmbo-pixel/NBKERNEL

## Objective
Actually bring the rosemary/MT6785 Linux 5.10 kernel source, device definitions (DTS/DTSI), defconfig, required drivers and compatible build utilities into this repository, then adapt them for Xiaomi Redmi Note 10S (rosemary). Do not stop after writing a plan or README.

## Pinned upstream kernel source
- Repository: https://github.com/Youffx/android_kernel_xiaomi_mt6785_5.10
- Branch: legacy
- Exact commit: 2c84baa27eb6131c0314d4494f57980c12c0c5e8
- Expected device config: arch/arm64/configs/rosemary_defconfig

## Build/tool reference
- Repository: https://github.com/Youffx/Youffx
- The file upstream-reference/Youffx-gki2-reference.yml.txt is a reference only.
- Inspect the upstream repository's build scripts and workflows individually. Port only generic, necessary, license-compatible build helpers. Do NOT copy its workflow wholesale.
- Never import scripts that force-push, overwrite branches, flash partitions, create flashable ZIPs, publish Releases, send Telegram messages, or modify a connected phone.

## Required execution steps
1. Run the bootstrap command below from the repository root. It downloads the pinned kernel source into .work/upstream-kernel and the build-tools repository into .work/upstream-tools. These are staging inputs, not yet production files.
2. Inspect LICENSE/COPYING and per-directory licensing before copying anything. Preserve copyright notices and original license files. Do not relicense upstream code. If licensing is unclear, leave that component in staging and document the blocker.
3. Inventory and compare all rosemary-relevant content:
   - arch/arm64/boot/dts and vendor/mediatek DTS/DTSI
   - arch/arm64/configs/rosemary_defconfig
   - drivers/soc/mediatek, drivers/clk, drivers/pinctrl, drivers/phy, drivers/usb, drivers/i2c, drivers/spi, drivers/mmc, drivers/regulator, drivers/power, drivers/thermal, drivers/gpu, drivers/input, drivers/media, sound/soc, net/wireless and Bluetooth
   - include/linux, include/uapi, scripts, tools, firmware references and Android-specific interfaces
   - Makefiles/Kconfig and all dependencies required by the rosemary defconfig
4. Copy/import the actual 5.10 source tree into kernel/ (or use a clearly documented git subtree/vendor layout if repository size makes a direct copy impractical). Do not merely copy filenames or create placeholder drivers. Keep source history/provenance documented in SOURCES.md.
5. Resolve device-specific gaps by comparing against https://github.com/Youffx/kernel_xiaomi_rosemary and the device's existing 4.19 sources only as references. Do not copy 4.19 code into 5.10 without a real API/ABI port. Build a driver compatibility matrix with statuses: present, needs-port, missing, incompatible, license-blocked.
6. Port only the missing/required rosemary definitions and drivers that can be legally and technically adapted. Keep vendor ABI requirements explicit. Never invent DTS nodes, GPIOs, regulator values, clocks, interrupts, firmware names, or hardware capabilities.
7. Review build tools and add only safe, necessary helpers under scripts/ or tools/. Preserve upstream attribution. Keep all destructive/irrelevant scripts out.
8. Update the build workflow to build from the imported tree (not re-download an unrelated source), pin compiler/toolchain versions, and upload logs, .config, Image.gz-dtb, and SHA256. Build-only: no flashing.
9. Run static checks and a baseline build if feasible. Report exact commands, commit IDs, compiler version, build result, and remaining blockers. Do not claim boot compatibility from a successful compile.

## Safety constraints
- Never flash, fastboot flash, sideload, write partitions, reboot the phone, or replace the user's working 4.19 kernel.
- Do not create or publish a flashable ZIP.
- Do not force-push or rewrite repository history.
- Do not delete existing user files or overwrite project identity.
- Work on a new branch named opencode/import-rosemary-5.10 if possible; preserve main.
- If the full source import exceeds GitHub size limits, keep the work in a branch and report the exact blocker; do not silently omit drivers.

## Completion criteria
The task is complete only when actual source files are committed, the compatibility matrix is populated from inspection, the workflow targets the imported source, and the build result is verified. A README or plan alone is not completion.

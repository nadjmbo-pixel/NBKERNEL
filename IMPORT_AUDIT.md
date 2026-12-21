# Import audit — 2026-12-21

## Integrated kernel source

The full Linux 5.10 rosemary/MT6785 kernel source is linked as the `kernel` Git submodule.

- Upstream: https://github.com/Youffx/android_kernel_xiaomi_mt6785_5.10
- Branch reviewed: `legacy`
- Pinned commit: `2c84baa27eb6131c0314d4494f57980c12c0c5e8`
- Device config verified in upstream tree: `arch/arm64/configs/rosemary_defconfig`
- Device/SoC target: Xiaomi Redmi Note 10S (rosemary), MediaTek MT6785
- Upstream license root: `COPYING` (GPL-2.0 WITH Linux-syscall-note); individual files may carry additional SPDX licenses.

The submodule keeps the upstream history and license files intact and pins a reproducible revision. Clone with:
```sh
git clone --recurse-submodules https://github.com/nadjmbo-pixel/NBKERNEL.git
```
or initialize later with `git submodule update --init --recursive`.

## Review of Youffx/Youffx

Reference repository: https://github.com/Youffx/Youffx (branch `master`).

The following MT6785 reference files were inspected:

- `.github/mt6785/mt6785.dts` — SPDX GPL-2.0
- `.github/mt6785/mtk_cpufreq_opp_pv_table.h` — SPDX GPL-2.0
- `.github/mt6785/mtk_cpufreq_opp_table.h` — SPDX GPL-2.0
- `.github/mt6785/mtk_unified_power_data_mt6785.h` — SPDX GPL-2.0

These are not blindly copied over the 5.10 tree. The kernel source already contains corresponding MT6785 files at:

- `arch/arm64/boot/dts/mediatek/mt6785.dts`
- `drivers/misc/mediatek/base/power/cpufreq_v1/src/mach/mt6785/mtk_cpufreq_opp_pv_table.h`
- `drivers/misc/mediatek/base/power/cpufreq_v1/src/mach/mt6785/mtk_cpufreq_opp_table.h`
- `drivers/misc/mediatek/base/power/include/upower_v2/mtk_unified_power_data_mt6785.h`

The upstream and reference versions have different blob hashes and, for some files, different lengths. They must be diffed and reviewed in context before any merge. In particular, do not replace the complete SoC DTS with the standalone reference DTS, and do not change voltage/frequency/power tables without validation against the exact rosemary board and its thermal/power design.

## Excluded from import

- `Cloud/` partition, ROM, recovery, and flashing automation.
- Workflows that push to unrelated repositories, use personal access tokens, publish releases, or send Telegram messages.
- 4.19-specific patches (including SukiSU patches) until individually ported and tested for 5.10.
- Proprietary blobs, signing keys, tokens, and unverified binaries.

## Safety and next steps

This change only adds a pinned source submodule and provenance notes. It does not build, flash, or modify any phone partition. Build CI must remain artifact-only. Before adopting any reference table or patch, produce a focused diff, check its license and callers, and run the relevant compile/static checks.

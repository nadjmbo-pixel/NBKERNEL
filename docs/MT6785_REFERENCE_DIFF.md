# MT6785 secondary reference diff and adoption decisions

Reviewed: 2026-12-21

Primary target: `Youffx/android_kernel_xiaomi_mt6785_5.10` branch `legacy`,
commit `2c84baa27eb6131c0314d4494f57980c12c0c5e8` (Linux `5.10.214`).

Secondary reference: `Youffx/Youffx` branch `master`,
`.github/mt6785/` directory (observed `master` content). The four reference
files were compared against the corresponding files extracted from the pinned
5.10 commit using focused `diff -u` output. No reference file was copied into
the kernel tree.

## Summary

| Reference file (Youffx/Youffx `.github/mt6785/`) | Pinned 5.10 file | Lines (5.10 vs reference) | SHA-256 (5.10 / reference) | Difference summary | Decision |
|---|---|---|---|---|---|
| `mt6785.dts` | `arch/arm64/boot/dts/mediatek/mt6785.dts` | 6487 vs 6371 | `9516ec7ca1df2289d7fe4c3e454e72826392c2c40f590863495df4de998897a7` / `49d196a8a90b673b017586fa132e12cace37c5ffc43b13dce1326574999293aa` | 26 diff hunks across hundreds of changed lines: older/newer binding differences, removed 5.10 interconnect/OPP/static-power nodes, compatible string changes | **Rejected** — preserve pinned 5.10 DTS/bindings |
| `mtk_cpufreq_opp_pv_table.h` | `drivers/misc/mediatek/base/power/cpufreq_v1/src/mach/mt6785/mtk_cpufreq_opp_pv_table.h` | 341 vs 341 | `09b3486fcb5b04189fe5dd43a68a41ca90bdd48ffc7a296545bede53bb131d5f` / `b327ece6bccfd24e33a80f95b96ab7a25921769482a816dc48494b657de425c8` | 2 hunks: reference caps top three LL frequencies at 1800 MHz / 88 and top three L frequencies at 1860 MHz / 102 | **Rejected** — preserve pinned 5.10 OPP tables; frequency/voltage caps require hardware characterization |
| `mtk_cpufreq_opp_table.h` | `drivers/misc/mediatek/base/power/cpufreq_v1/src/mach/mt6785/mtk_cpufreq_opp_table.h` | 619 vs 619 | `f58410846188a415304103a508a87ef81c6730b1134156922871e65b01291640` / `6820b277ea0bb363d3d31f473e87e5b39e56a876d03825669d239571ec7308be` | 2 hunks: matching `CPU_DVFS_FREQ*_6785T` AMP macros capped to 1800/1860 MHz | **Rejected** — same reason as PV table |
| `mtk_unified_power_data_mt6785.h` | `drivers/misc/mediatek/base/power/include/upower_v2/mtk_unified_power_data_mt6785.h` | 749 vs 749 | `d0ed8f906b5cd04652899afe31e1b957cfd85bf0f3a3383b427853d8e9378a84` / `e385b1fe5c22650cc6e47d5f4d70bd7c8a57164b4851dc2219cbb55abcb643d3` | 4 hunks: reference duplicates lower-voltage rows in power tables and reformats `.lkg_pwr` whitespace; caps top voltage steps | **Rejected** — preserve pinned 5.10 data; do not rewrite power model from another source |

## License / attribution findings

All four pinned 5.10 files and their reference counterparts begin with:

```c
/* SPDX-License-Identifier: GPL-2.0 */
/*
 * Copyright (c) 2019 MediaTek Inc.
*/
```

No additional license permission was established from the secondary
repository; the reference files carry the same MediaTek copyright/SPDX
header, but copying data tables from another tree still requires hardware
correctness evidence. Since no data was adopted, no new licensing obligation
was introduced by this diff review. The kernel tree root `COPYING` states
`GPL-2.0 WITH Linux-syscall-note`.

## `mt6785.dts` detailed differences and decisions

The pinned 5.10 DTS has 6487 lines; the secondary reference has 6371 lines.
Focused diff hunks show the following meaningful categories:

1. **CPU OPP tables** (`@@ -91,16 +91,16 @@` and `@@ -160,16 +160,16 @@`):
   The reference lowers the two highest-frequency/highest-voltage steps of the
   pinned 5.10 tables to 1800 MHz / 950 mV and 1860 MHz / 1037.5 mV (pinned
   5.10 has 1866/1933/2000 MHz LL steps and 1907/1955/2002 MHz L steps in the
   DTS). This matches the header caps above. Not adopted: the rosemary board
   revision and exact regulator/thermal limits must be characterized, and the
   pinned 5.10 source already declares these values as its target data. Copying
   the lower caps would silently change CPU frequency/voltage behavior.
2. **CPU clock-frequency properties** (`@@ -260` and `@@ -273`): reference
   uses `1860000000` where pinned 5.10 has `2171000000`. Not adopted for the
   same reason; this affects CPUfreq/clock framework behavior.
3. **EINT / GPIO node bindings** (`@@ -744`, `@@ -757`, `@@ -818`):
   reference uses older `mediatek,mtk-eint` compatible, `apirq@1000b000`,
   `mediatek,eint = <&eint>` and keeps `#gpio-cells`; pinned 5.10 uses
   `eint: eint@1000b000`, `mediatek,eint`, `mediatek,total-pin-number` and
   `reg-name`. The pinned 5.10 pinctrl/EINT driver expects the newer binding.
   Not adopted: replacing bindings would risk breaking interrupt/GPIO probing.
4. **RTC / DVFSRC** (`@@ -850`, `@@ -902`): reference omits the MT6359 RTC
   subnode and uses an older single-regulator `mediatek,dvfsrc` node, whereas
   pinned 5.10 has `mediatek,mt6785-dvfsrc` with `dvfsrc-vcore`/`dvfsrc-vscp`
   regulators and interconnect cells. The pinned 5.10 DVFSRC/interconnect
   driver expects the newer layout. Not adopted.
5. **ADSP / ADSP core nodes** (`@@ -2331`, `@@ -2352`): reference uses older
   `adsp_common@10600000`/MTK ADSP binding with different clocks and no
   `#mbox-cells`; pinned 5.10 uses `adspsys@10600000` with `mboxes` and
   `feature_control_bits`. Not adopted; the 5.10 audio DSP driver matches the
   pinned node layout.
6. **Display / MMSYS / DSI / OVL / RDMA / color pipeline compatibles**
   (`@@ -2887`, `@@ -3432`, `@@ -3595`, `@@ -3637`, `@@ -3664`,
   `@@ -5026`, `@@ -5070`, `@@ -5099`): reference uses older strings such as
   `mediatek,disp_pwm0`, `mediatek,mmsys_config`, `mediatek,disp_rsz0`,
   `mediatek,disp_ovl0`, `mediatek,dsi0`; pinned 5.10 uses
   `mediatek,mt6785-disp-*`/`mediatek,mt6785-mmsys`/`mediatek,mt6785-dsi`.
   The 5.10 DRM/KMS and display drivers in this tree expect the pinned
   bindings. Not adopted.
7. **UFS and USB** (`@@ -2943`, `@@ -3337`): reference sets
   `maximum-speed = "high-speed"` where pinned 5.10 has `"super-speed"`, and
   removes UFS UNIPRO/MP clocks. Not adopted; changing speed/clocks without
   hardware validation could regress USB/UFS.
8. **Video codec OPP/interconnect tables** (`@@ -3799`, `@@ -3955`,
   `@@ -6439`): the pinned 5.10 file contains vdec/venc OPP tables,
   interconnect/throughput/bandwidth tables and a `mtk-static-power` node
   whose comments explicitly say the values are estimates based on
   MT6781/MT6873 reference and need this SoC's characterization. The
   reference omits these additions. Not adopted, and the pinned 5.10 values are
   flagged as **unverified estimates**, not validated rosemary data.
9. **Image subsystem / DIP clocks** (`@@ -4041`): pinned 5.10 lists more
   DIP clocks (LARB9, DIP_MSS, MFB_DIP, LARB11, DIP2) than the reference;
   pinned 5.10 matches the newer ISP6S driver. Not adopted.
10. **Battery gauge conditional** (`@@ -4917`): reference adds an empty
    `#if (CONFIG_MTK_GAUGE_VERSION == 30)` / `#endif` pair. No functional data
    difference; not adopted.
11. **Static-power / OPP table removal** (`@@ -6439`): reference removes the
    static-power node and vdec/venc OPP tables present in pinned 5.10.
    Not adopted; removing them could hide/alter power/thermal behavior.

**Overall DTS decision:** keep the pinned 5.10 `mt6785.dts` unchanged. The
secondary reference appears derived from a different/older binding generation;
mixing it into the 5.10 tree would be an unverified regression. The pinned
5.10 additions that are explicitly marked as estimates remain an open
validation risk recorded in `docs/ROSEMARY_COMPATIBILITY.md`.

## CPUfreq headers detailed differences and decisions

### `mtk_cpufreq_opp_pv_table.h`

- LL cluster top three entries:
  - pinned 5.10: `{ 2000, 101 }`, `{ 1933, 97 }`, `{ 1866, 93 }`
  - reference: `{ 1800, 88 }`, `{ 1800, 88 }`, `{ 1800, 88 }`
- L cluster top three entries:
  - pinned 5.10: `{ 2050, 115 }`, `{ 1986, 111 }`, `{ 1923, 106 }`
  - reference: `{ 1860, 102 }`, `{ 1860, 102 }`, `{ 1860, 102 }`

All lower entries and file structure are otherwise identical. The reference
effectively removes the top frequency bins and duplicates the next bin.
**Decision: reject.** No rosemary thermal/voltage characterization justifies
capping the pinned values from another repository; silently lowering
frequencies/voltages is a hardware behavior change and must not be guessed.

### `mtk_cpufreq_opp_table.h`

The matching frequency macros for `6785T` show the same caps:
`CPU_DVFS_FREQ0..2_LL_6785T` 2000/1933/1866 → 1800/1800/1800 MHz and
`CPU_DVFS_FREQ0..2_L_6785T` 2050/1986/1923 → 1860/1860/1860 MHz.
All other macros and lines are identical. **Decision: reject** for consistency
with the PV table.

## `mtk_unified_power_data_mt6785.h` detailed differences

Four hunks:

- The top two rows of one cluster table lose their distinct `cap`/`volt`/
  `dyn_pwr`/`lkg_pwr` entries and duplicate the preceding `404 cap / 98125 uV
  / 147062 dyn_pwr / 68953 lkg_pwr` row.
- The `upower_tbl_cluster_l` table loses its top two voltage rows (`416 cap /
  100625 uV` and `427 cap / 103125 uV`) and duplicates the `404 cap / 98125 uV`
  row; elsewhere whitespace in `.lkg_pwr` arrays is reformatted
  (`{0, 0, 0, 0, 0, 0}` → `{0,0,0,0,0,0}`).
- The L cluster table loses its three top steps (`975/106250`, `999/109375`,
  `1024/111875`) and duplicates the `948 cap / 103750 uV / 671188 dyn_pwr /
  341023 lkg_pwr` row.
- Another L-related table similarly drops the top three voltage steps to the
  `948 / 103750` value.
- No new frequencies or voltage values are invented relative to pinned 5.10;
  the reference only removes/duplicates highest bins plus formatting noise.

**Decision: reject.** Pinned 5.10 data is preserved unchanged. Any change to
UPower/thermal tables must be based on real rosemary measurements and a
separate reviewed change with hardware validation.

## Validation performed

- Focused `diff -u` and line/hash checks on all four file pairs.
- Confirmed SPDX/copyright headers on all four file pairs.
- Confirmed Linux 5.10 pinned source paths and config symbols in the default
  config (`CONFIG_MTK_CPUFREQ_SUGOV_EXT`, `CONFIG_MTK_UNIFY_POWER`,
  `CONFIG_MTK_PBM`, etc.).
- No kernel source file was modified for this comparison.
- No runtime CPU frequency, voltage, thermal, or power measurement was made;
  all such values remain unvalidated on hardware.

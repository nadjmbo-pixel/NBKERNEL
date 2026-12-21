# NBKERNEL source inventory

Reviewed: 2026-12-21. These are candidate upstreams, not ownership or permission to redistribute code.

| Purpose | Repository | Ref | Observed commit | Status |
|---|---|---|---|---|
| MT6785 Linux 5.10 | https://github.com/Youffx/android_kernel_xiaomi_mt6785_5.10 | legacy | 2c84baa27eb6131c0314d4494f57980c12c0c5e8 | Primary build candidate; audit required |
| MT6785 Linux 5.10 GKI | https://github.com/Youffx/android_kernel_xiaomi_mt6785_5.10 | gki | 2b2df54cc5d2cc77cf3c4d9c152301c4a6f0f102 | Alternative GKI candidate |
| Rosemary device reference | https://github.com/Youffx/kernel_xiaomi_rosemary | main | 79def611adf250e663835762febb1e2d76897b83 | Device reference; kernel base unverified |
| CI workflow reference | https://github.com/Youffx/Youffx | master | gki2.yml reviewed | Reference only |

## Verified
- MT6785 5.10 repository exposes base, gki, and legacy branches.
- legacy contains arch/arm64/configs/rosemary_defconfig.
- gki contains rosemary_gki_defconfig.
- The separate rosemary tree has multiple branches and rosemary_defconfig; its default branch is not assumed to be Linux 5.10.
- GitHub license metadata reports Other/NOASSERTION. Inspect actual COPYING/LICENSE/NOTICE files and history before redistribution.

## Transfer policy
The upstream trees are multi-gigabyte repositories. NBKERNEL fetches pinned upstream commits during CI instead of duplicating complete Git histories here. Any later import must preserve original notices and be justified by the compatibility audit.

## Pending
- Confirm exact kernel version from each candidate Makefile.
- Inspect full rosemary_defconfig, DTS/DTB inventory, and MTK driver tree.
- Determine kernel base of each rosemary reference branch.
- Review all applicable license and vendor notices.
- Compare hardware support with the maintainer's actual vendor image.

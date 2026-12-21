# NBKERNEL source inventory

Reviewed: 2026-12-21. These are candidate upstreams, not ownership or permission to redistribute code.

## Kernel source repositories

| Purpose | Repository | Ref | Observed commit | Status |
|---|---|---|---|---|
| MT6785 Linux 5.10 | https://github.com/Youffx/android_kernel_xiaomi_mt6785_5.10 | legacy | 2c84baa27eb6131c0314d4494f57980c12c0c5e8 | Primary build candidate; audit required |
| MT6785 Linux 5.10 GKI | https://github.com/Youffx/android_kernel_xiaomi_mt6785_5.10 | gki | 2b2df54cc5d2cc77cf3c4d9c152301c4a6f0f102 | Alternative GKI candidate |
| Rosemary device reference | https://github.com/Youffx/kernel_xiaomi_rosemary | main | 79def611adf250e663835762febb1e2d76897b83 | Device reference; kernel base unverified |

## Youffx/Youffx tooling audit

Repository: https://github.com/Youffx/Youffx (master)

| Path | Purpose | NBKERNEL decision |
|---|---|---|
| .github/workflows/gki2.yml | 5.10 legacy + GKI build recipe | Archived as upstream-reference/Youffx-gki2-reference.yml.txt; not executable. NBKERNEL has its own build-only workflow. |
| .github/workflows/5_10.yml | Pushes a kernel source history to another repository using a PAT and force-push | Excluded. It is a repository migration workflow, not a kernel build workflow; unsafe to reuse as-is. |
| configs/builds.json | Multiple Rosemary build profiles | Reviewed; profiles point to kernel_xiaomi_rosemary branches and KernelSU setup variants. Not copied as active config because they are not verified 5.10 configurations. |
| scripts/smart_resolve.py | Heuristic merge-conflict resolver | Not copied or run. It can rewrite conflict regions automatically; test separately before considering use. |
| builder/reporter.py | Telegram build progress reporter | Not copied. It requires bot credentials and is not needed for reproducible build; avoid adding unnecessary secret-handling code. |
| sukisu/*.patch | SukiSU compatibility patches specifically documented for Linux 4.19 | Excluded from 5.10 port. Their README explicitly says 5.10+ does not need those 4.19 patches; never apply them to 5.10. |
| Cloud/* | ROM porting notes and MTK utility installer | Excluded from kernel build. Contains ROM/partition/flash procedures and is not a kernel driver source. |
| .github/workflows/build.yml, cherry.yml, gen.yml, run.yml | General/multi-branch build and automation workflows | Not imported wholesale; inspect individually for source branch, secrets, release, and device compatibility before adapting. |

## Verified observations
- MT6785 5.10 repository exposes base, gki, and legacy branches.
- legacy contains arch/arm64/configs/rosemary_defconfig.
- gki contains rosemary_gki_defconfig.
- The separate rosemary tree has multiple branches and rosemary_defconfig; its default branch is not assumed to be Linux 5.10.
- GitHub license metadata reports Other/NOASSERTION for candidate kernel repositories. Inspect actual COPYING/LICENSE/NOTICE files and history.

## Transfer policy
Large upstream kernel trees are fetched at pinned commits during CI instead of duplicating complete Git histories here. Any later source import must preserve original notices and be justified by compatibility audit.

## Pending
- Confirm exact kernel version from each candidate Makefile.
- Inspect full rosemary_defconfig, DTS/DTB inventory, and MTK driver tree.
- Determine kernel base of each rosemary reference branch.
- Review applicable license and vendor notices.
- Compare hardware support with maintainer's actual vendor image.

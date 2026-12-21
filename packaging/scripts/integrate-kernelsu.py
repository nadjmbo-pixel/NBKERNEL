#!/usr/bin/env python3
"""Integrate pinned official KernelSU into the pinned Linux 5.10 kernel tree.

Deterministic, idempotent equivalent of KernelSU kernel/setup.sh for this pinned
checkout. No network access; all inputs must already be pinned and verified.
"""
from __future__ import annotations

import argparse
import hashlib
import os
import subprocess
import sys
from pathlib import Path

KSU_COMMIT = "fdd2012b811825045f757d6dc502707558f140f7"
KSU_TAG = "v3.3.2"
KSU_COMMIT_COUNT = 2767
KSU_VERSION = 30000 + KSU_COMMIT_COUNT
EXPECTED_FILES = {
    "LICENSE": "3972dc9744f6499f0f9b2dbf76696f2ae7ad8af9b23dde66d6af86c9dfb36986",
    "kernel/LICENSE": "8177f97513213526df2cf6184d8ff986c675afb514d4e68a404010521b880643",
    "kernel/Kconfig": "411ed68b70d4757fd8ee8cd74769942ae92dda4699d78247ed1f526506cdca73",
    "kernel/Kbuild": "e113447fa89586263af1f445a544b519e1c125259066d728699b9697dd0c0660",
    "kernel/setup.sh": "7bacc8eb765e43f00bc751c41d72e727ba8dcbf22b9cdfad5849ebbcc8af0c1e",
    "kernel/Makefile": "8d636c15ef6aa4e13abe4192a9c89d7d4c5b217cc81f88922b0578f43e5265f2",
}
DRIVERS_MAKEFILE_SHA = "a60c5bed6ba1432f29253dad18ee6224b93feeea56938d5d8efc6b33207434b0"
DRIVERS_KCONFIG_SHA = "05cfb764bc85471e045a294638d88bbe6887df8631104597c7b77f0055edccd6"
DRIVERS_MAKEFILE_INTEGRATED_SHA = "77bbd7fdb3f0f25af019d984aaef91a9e087a280433dafaffa45e581b7054596"
DRIVERS_KCONFIG_INTEGRATED_SHA = "131620567dcfd8a0367ba22996b7a150cd70daffdcd4b732aa8455ec72f030db"
MAKEFILE_LINE = "obj-$(CONFIG_KSU) += kernelsu/"
KCONFIG_LINE = 'source "drivers/kernelsu/Kconfig"'


def die(msg: str) -> None:
    print(f"ERROR: {msg}", file=sys.stderr)
    raise SystemExit(1)


def sha256_file(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def git_out(repo: Path, *args: str) -> str:
    try:
        return subprocess.check_output(["git", "-C", str(repo), *args], text=True, stderr=subprocess.DEVNULL).strip()
    except Exception as exc:  # noqa: BLE001
        die(f"git command failed in {repo}: {' '.join(args)}: {exc}")
        raise AssertionError


def validate_ksu(ksu_dir: Path) -> None:
    if not ksu_dir.is_dir():
        die(f"KernelSU directory missing: {ksu_dir}")
    head = git_out(ksu_dir, "rev-parse", "HEAD")
    if head != KSU_COMMIT:
        die(f"KernelSU HEAD {head} != pinned {KSU_COMMIT}")
    tag = git_out(ksu_dir, "rev-parse", f"{KSU_TAG}^{{commit}}")
    if tag != KSU_COMMIT:
        die(f"KernelSU tag {KSU_TAG} {tag} != pinned {KSU_COMMIT}")
    count = int(git_out(ksu_dir, "rev-list", "--count", "HEAD"))
    if count != KSU_COMMIT_COUNT:
        die(f"KernelSU commit count {count} != {KSU_COMMIT_COUNT}; full git history is required for version detection")
    root = Path(git_out(ksu_dir, "rev-parse", "--show-toplevel")).resolve()
    if root != ksu_dir.resolve():
        die(f"KernelSU directory {ksu_dir} is not its own git repository root ({root})")
    for rel, expected in EXPECTED_FILES.items():
        p = ksu_dir / rel
        if not p.is_file():
            die(f"KernelSU missing file: {rel}")
        actual = sha256_file(p)
        if actual != expected:
            die(f"KernelSU {rel} SHA256 mismatch: {actual} != {expected}")
    if not (ksu_dir / "kernel").is_dir():
        die("KernelSU kernel/ directory missing")
    print(f"KernelSU source verified: tag={KSU_TAG} commit={head} commits={count} version={KSU_VERSION}")


def validate_kernel_tree(kernel_dir: Path) -> tuple[Path, Path, bool]:
    drivers = kernel_dir / "drivers"
    mk = drivers / "Makefile"
    kc = drivers / "Kconfig"
    if not mk.is_file() or not kc.is_file():
        die(f"invalid kernel tree (drivers/Makefile or drivers/Kconfig missing): {kernel_dir}")
    mk_sha = sha256_file(mk)
    kc_sha = sha256_file(kc)
    if mk_sha == DRIVERS_MAKEFILE_SHA and kc_sha == DRIVERS_KCONFIG_SHA:
        return mk, kc, False
    if mk_sha == DRIVERS_MAKEFILE_INTEGRATED_SHA and kc_sha == DRIVERS_KCONFIG_INTEGRATED_SHA:
        return mk, kc, True
    die(
        "pinned kernel driver files do not match original or reviewed integrated state: "
        f"drivers/Makefile={mk_sha} drivers/Kconfig={kc_sha}"
    )
    raise AssertionError


def validate_separate_git_roots(kernel_dir: Path, ksu_dir: Path) -> None:
    kroot = Path(git_out(kernel_dir, "rev-parse", "--show-toplevel")).resolve()
    sroot = Path(git_out(ksu_dir, "rev-parse", "--show-toplevel")).resolve()
    if kroot == sroot:
        die(f"KernelSU and kernel share the same git root ({sroot}); KernelSU version detection requires a separate repo root")
    if sroot != ksu_dir.resolve():
        die(f"KernelSU git root {sroot} != requested directory {ksu_dir}")


def apply_hooks(kernel_dir: Path, ksu_dir: Path) -> None:
    drivers = kernel_dir / "drivers"
    mk = drivers / "Makefile"
    kc = drivers / "Kconfig"
    link = drivers / "kernelsu"
    target = (ksu_dir / "kernel").resolve()
    if link.is_symlink():
        if link.resolve() != target:
            die(f"drivers/kernelsu symlink points to unexpected target: {os.readlink(link)}")
    elif link.exists():
        die("drivers/kernelsu exists and is not a symlink")
    else:
        os.symlink(str(target), str(link))
    mk_text = mk.read_text(encoding="utf-8")
    lines = mk_text.splitlines()
    if MAKEFILE_LINE not in lines:
        if any("kernelsu" in ln for ln in lines):
            die("drivers/Makefile already contains unexpected kernelsu reference")
        if not mk_text.endswith("\n"):
            mk_text += "\n"
        mk_text += "\n" + MAKEFILE_LINE + "\n"
        mk.write_text(mk_text, encoding="utf-8")
    kc_text = kc.read_text(encoding="utf-8")
    kc_lines = kc_text.splitlines()
    if KCONFIG_LINE not in kc_lines:
        if any("drivers/kernelsu/Kconfig" in ln for ln in kc_lines):
            die("drivers/Kconfig already contains unexpected kernelsu source line")
        if kc_lines.count("endmenu") != 1:
            die(f"drivers/Kconfig must contain exactly one endmenu (found {kc_lines.count('endmenu')})")
        idx = kc_lines.index("endmenu")
        kc_lines.insert(idx, KCONFIG_LINE)
        kc.write_text("\n".join(kc_lines) + "\n", encoding="utf-8")
    # Re-verify final state/idempotence.
    if link.resolve() != target:
        die("drivers/kernelsu symlink verification failed")
    if mk.read_text(encoding="utf-8").splitlines().count(MAKEFILE_LINE) != 1:
        die("drivers/Makefile must contain exactly one KernelSU hook line")
    if kc.read_text(encoding="utf-8").splitlines().count(KCONFIG_LINE) != 1:
        die("drivers/Kconfig must contain exactly one KernelSU source line")
    print(f"KernelSU integrated: drivers/kernelsu -> {target}")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--kernel-dir", default="")
    ap.add_argument("--ksu-dir", required=True)
    ap.add_argument("--check-only", action="store_true")
    ap.add_argument("--validate-ksu-only", action="store_true")
    args = ap.parse_args()
    kernel_dir = Path(args.kernel_dir).resolve() if args.kernel_dir else Path(".")
    ksu_dir = Path(args.ksu_dir).resolve()
    validate_ksu(ksu_dir)
    if args.validate_ksu_only:
        print("KernelSU source-only validation passed")
        return
    _, _, already = validate_kernel_tree(kernel_dir)
    validate_separate_git_roots(kernel_dir, ksu_dir)
    if args.check_only and not already:
        die("KernelSU hooks are not applied in kernel tree")
    if already:
        # Verify exact integrated state and symlink even in idempotent re-run.
        apply_hooks(kernel_dir, ksu_dir)
    elif not args.check_only:
        apply_hooks(kernel_dir, ksu_dir)
    print("KernelSU integration checks passed")


if __name__ == "__main__":
    main()

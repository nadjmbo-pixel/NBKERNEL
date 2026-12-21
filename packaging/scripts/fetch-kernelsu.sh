#!/usr/bin/env bash
# Fetch official KernelSU at the pinned v3.3.2 commit with full git history.
# Full history is required because KernelSU derives its version from
# `git rev-list --count HEAD` (30000 + 2767 = 32767 for this pin).
set -Eeuo pipefail

KSU_REPO="https://github.com/tiann/KernelSU.git"
KSU_TAG="v3.3.2"
KSU_COMMIT="fdd2012b811825045f757d6dc502707558f140f7"
KSU_COMMIT_COUNT="2767"
KSU_TARBALL_SHA256="c0353b8e77ac24b80dc8cc6ef2c6f3210b3b753d25dd54a769ffd27650578a05"
KSU_LICENSE_SHA256="3972dc9744f6499f0f9b2dbf76696f2ae7ad8af9b23dde66d6af86c9dfb36986"
KSU_KERNEL_LICENSE_SHA256="8177f97513213526df2cf6184d8ff986c675afb514d4e68a404010521b880643"
KSU_KCONFIG_SHA256="411ed68b70d4757fd8ee8cd74769942ae92dda4699d78247ed1f526506cdca73"
KSU_KBUILD_SHA256="e113447fa89586263af1f445a544b519e1c125259066d728699b9697dd0c0660"
KSU_SETUP_SHA256="7bacc8eb765e43f00bc751c41d72e727ba8dcbf22b9cdfad5849ebbcc8af0c1e"
KSU_MAKEFILE_SHA256="8d636c15ef6aa4e13abe4192a9c89d7d4c5b217cc81f88922b0578f43e5265f2"

dest="${1:?usage: fetch-kernelsu.sh <destination-dir>}"
if [ -e "$dest" ]; then
  echo "ERROR: destination already exists: $dest" >&2
  exit 1
fi
mkdir -p "$(dirname "$dest")"
git clone --quiet "$KSU_REPO" "$dest"
git -C "$dest" checkout --quiet --detach "$KSU_COMMIT"
actual_commit="$(git -C "$dest" rev-parse HEAD)"
actual_tag="$(git -C "$dest" rev-parse "${KSU_TAG}^{commit}")"
actual_count="$(git -C "$dest" rev-list --count HEAD)"
[ "$actual_commit" = "$KSU_COMMIT" ] || { echo "ERROR: KernelSU commit mismatch: $actual_commit" >&2; exit 1; }
[ "$actual_tag" = "$KSU_COMMIT" ] || { echo "ERROR: KernelSU tag $KSU_TAG does not resolve to pinned commit" >&2; exit 1; }
[ "$actual_count" = "$KSU_COMMIT_COUNT" ] || { echo "ERROR: KernelSU commit count $actual_count != $KSU_COMMIT_COUNT" >&2; exit 1; }
check_sha() {
  local rel="$1" expected="$2" actual
  actual="$(sha256sum "$dest/$rel" | awk '{print $1}')"
  [ "$actual" = "$expected" ] || { echo "ERROR: KernelSU $rel SHA256 mismatch: $actual != $expected" >&2; exit 1; }
}
check_sha LICENSE "$KSU_LICENSE_SHA256"
check_sha kernel/LICENSE "$KSU_KERNEL_LICENSE_SHA256"
check_sha kernel/Kconfig "$KSU_KCONFIG_SHA256"
check_sha kernel/Kbuild "$KSU_KBUILD_SHA256"
check_sha kernel/setup.sh "$KSU_SETUP_SHA256"
check_sha kernel/Makefile "$KSU_MAKEFILE_SHA256"
actual_tar_sha="$(curl -fsSL --retry 3 "https://codeload.github.com/tiann/KernelSU/tar.gz/${KSU_COMMIT}" | sha256sum | awk '{print $1}')"
[ "$actual_tar_sha" = "$KSU_TARBALL_SHA256" ] || { echo "ERROR: KernelSU tarball SHA256 mismatch: $actual_tar_sha != $KSU_TARBALL_SHA256" >&2; exit 1; }
echo "KernelSU verified: tag=$KSU_TAG commit=$actual_commit commits=$actual_count version=$((30000 + actual_count))"
echo "KernelSU tarball SHA256 verified: $actual_tar_sha"

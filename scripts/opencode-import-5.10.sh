#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

KERNEL_URL="https://github.com/Youffx/android_kernel_xiaomi_mt6785_5.10.git"
KERNEL_COMMIT="2c84baa27eb6131c0314d4494f57980c12c0c5e8"
TOOLS_URL="https://github.com/Youffx/Youffx.git"

mkdir -p .work
clone_pinned() {
  local url="$1" dest="$2" commit="$3"
  if [[ -d "$dest/.git" ]]; then
    echo "Found existing checkout: $dest"
    git -C "$dest" fetch --depth=1 origin "$commit"
  else
    git clone --filter=blob:none --no-checkout "$url" "$dest"
    git -C "$dest" fetch --depth=1 origin "$commit"
  fi
  git -C "$dest" checkout --detach "$commit"
}

echo "[1/3] Fetching pinned Linux 5.10 rosemary source..."
clone_pinned "$KERNEL_URL" ".work/upstream-kernel" "$KERNEL_COMMIT"

echo "[2/3] Fetching build-tool reference repository for inspection only..."
if [[ ! -d .work/upstream-tools/.git ]]; then
  git clone --depth=1 "$TOOLS_URL" .work/upstream-tools
else
  git -C .work/upstream-tools fetch --depth=1 origin
  git -C .work/upstream-tools checkout FETCH_HEAD
fi

echo "[3/3] Verifying expected rosemary config and recording provenance..."
test -f .work/upstream-kernel/arch/arm64/configs/rosemary_defconfig || {
  echo "ERROR: rosemary_defconfig not found at pinned commit." >&2
  exit 2
}
mkdir -p .work/reports
{
  echo "kernel_repository=$KERNEL_URL"
  echo "kernel_commit=$(git -C .work/upstream-kernel rev-parse HEAD)"
  echo "kernel_branch=legacy (detached pinned commit)"
  echo "tools_repository=$TOOLS_URL"
  echo "tools_commit=$(git -C .work/upstream-tools rev-parse HEAD)"
  echo "device=rosemary"
  echo "soc=MediaTek MT6785"
  echo "target_linux=5.10"
} | tee .work/reports/upstream-provenance.txt

echo
echo "Staging complete. No production files were overwritten and no phone/partition was touched."
echo "NEXT: Read OPENCODE_IMPORT_TASK.md and continue the source/license audit and actual import."

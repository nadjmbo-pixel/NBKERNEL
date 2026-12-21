#!/usr/bin/env bash
# Fetch and verify the pinned upstream AnyKernel3 template into <dest-dir>.
# Host-only: no device access, no flashing.
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PKG="$ROOT/packaging/scripts/package.py"
COMMIT="41f04bdb4ee30a44e429c2c1131d5e8bb32b15f1"
TARBALL_SHA256="792b37fec7d1221570a4f1deb777a2d2cb8261596b1465a70bd7abfb30e268a2"
URL="https://codeload.github.com/osm0sis/AnyKernel3/tar.gz/$COMMIT"

if [ "$#" -ne 1 ]; then
  echo "usage: $0 <dest-dir>" >&2
  exit 64
fi

DEST="$1"
if [ -e "$DEST" ] && [ -n "$(ls -A "$DEST" 2>/dev/null || true)" ]; then
  echo "ERROR: destination must not exist or must be empty: $DEST" >&2
  exit 1
fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/nbk-ak3-fetch.XXXXXX")"
cleanup() { rm -rf "$WORK"; }
trap cleanup EXIT

curl -fsSL --retry 3 --retry-all-errors "$URL" -o "$WORK/anykernel3.tar.gz"
actual="$(sha256sum "$WORK/anykernel3.tar.gz" | awk '{print $1}')"
if [ "$actual" != "$TARBALL_SHA256" ]; then
  echo "ERROR: AnyKernel3 tarball SHA-256 mismatch: $actual != $TARBALL_SHA256" >&2
  exit 1
fi

tar -xzf "$WORK/anykernel3.tar.gz" -C "$WORK"
SRC="$WORK/AnyKernel3-$COMMIT"
if [ ! -d "$SRC" ]; then
  echo "ERROR: extracted AnyKernel3 directory missing: $SRC" >&2
  exit 1
fi

python3 "$PKG" validate-ak3 --ak3-dir "$SRC"

mkdir -p "$DEST"
cp -a "$SRC/." "$DEST/"
python3 "$PKG" validate-ak3 --ak3-dir "$DEST"
echo "Pinned AnyKernel3 $COMMIT verified and extracted to $DEST"

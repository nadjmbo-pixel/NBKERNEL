#!/usr/bin/env bash
# Host-side packaging and installer decision-logic tests for NBKERNEL.
# No phone, recovery, fastboot, or block device is used or modified.
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PKG="$ROOT/packaging/scripts/package.py"
FETCH_AK3="$ROOT/packaging/scripts/fetch-anykernel3.sh"
OVERLAY="$ROOT/packaging/anykernel"
AK3_COMMIT="41f04bdb4ee30a44e429c2c1131d5e8bb32b15f1"
AK3_TARBALL_SHA="792b37fec7d1221570a4f1deb777a2d2cb8261596b1465a70bd7abfb30e268a2"
SOURCE_COMMIT="2c84baa27eb6131c0314d4494f57980c12c0c5e8"
RELEASE="5.10.214-NBKERNEL"

TMP="$(mktemp -d "${TMPDIR:-/tmp}/nbk-tests.XXXXXX")"
cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT

PASS=0
FAIL=0
LAST_LOG="$TMP/last.log"
pass() { PASS=$((PASS + 1)); printf 'PASS: %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL: %s\n' "$*" >&2; }

expect_ok() {
  local desc="$1"; shift
  if "$@" >"$LAST_LOG" 2>&1; then
    pass "$desc"
  else
    fail "$desc"
    cat "$LAST_LOG" >&2
  fi
}

expect_fail_contains() {
  local desc="$1" needle="$2"; shift 2
  local rc=0
  "$@" >"$LAST_LOG" 2>&1 || rc=$?
  if [ "$rc" -ne 0 ] && grep -qF -- "$needle" "$LAST_LOG"; then
    pass "$desc"
  else
    fail "$desc (rc=$rc, expected message: $needle)"
    cat "$LAST_LOG" >&2
  fi
}

echo "== Static syntax checks =="
expect_ok "sh -n anykernel.sh" sh -n "$OVERLAY/anykernel.sh"
expect_ok "sh -n nbk-preflight.sh" sh -n "$OVERLAY/nbk-preflight.sh"
expect_ok "bash -n run_tests.sh" bash -n "$0"
expect_ok "python3 -m py_compile package.py" python3 -m py_compile "$PKG"

echo "== AnyKernel3 / preflight install-flow tests (mock device, no writes) =="
AKHOME="$TMP/akhome"
mkdir -p "$AKHOME/tools" "$TMP/bin"
cp "$OVERLAY/anykernel.sh" "$AKHOME/anykernel.sh"
cp "$OVERLAY/nbk-preflight.sh" "$AKHOME/nbk-preflight.sh"

cat >"$AKHOME/tools/ak3-core.sh" <<'STUB'
# Host-test stub emulating only the AK3 variables/functions needed by anykernel.sh.
# It NEVER reads or writes a real block device.
AKHOME="${AKHOME:-$PWD}"
ui_print() { printf '%s\n' "$*" >> "${NBK_TEST_LOG:?}"; }
abort() { printf 'ABORT: %s\n' "$*" >> "${NBK_TEST_LOG:?}"; exit 1; }
dump_boot() { printf 'CALLED:dump_boot\n' >> "${NBK_TEST_LOG:?}"; }
write_boot() { printf 'CALLED:write_boot\n' >> "${NBK_TEST_LOG:?}"; }
SLOT="${NBK_TEST_SLOT-}"
BLOCK=""
if [ -n "${NBK_TEST_BYNAME-}" ] && [ -d "${NBK_TEST_BYNAME}" ]; then
  if [ -n "$SLOT" ] && [ -e "${NBK_TEST_BYNAME}/boot${SLOT}" ]; then
    BLOCK="${NBK_TEST_BYNAME}/boot${SLOT}"
  elif [ -e "${NBK_TEST_BYNAME}/boot" ]; then
    BLOCK="${NBK_TEST_BYNAME}/boot"
  fi
fi
if [ -n "${NBK_TEST_FORCE_BLOCK-}" ]; then
  BLOCK="${NBK_TEST_FORCE_BLOCK}"
fi
STUB

cat >"$TMP/bin/getprop" <<'STUB'
#!/bin/sh
case "$1" in
  ro.product.device) printf '%s\n' "${NBK_TEST_DEVICE-}" ;;
  *) printf '\n' ;;
esac
STUB
chmod +x "$TMP/bin/getprop"

python3 - "$AKHOME/Image.gz-dtb" <<'PY'
import gzip, sys
with open(sys.argv[1], 'wb') as f:
    f.write(gzip.compress(b'NBKERNEL installer preflight fixture payload'))
PY

make_byname() {
  local dir="$1"; shift
  rm -rf "$dir"; mkdir -p "$dir"
  local slot
  for slot in "$@"; do : >"$dir/$slot"; done
}

FLOW_LOG="$TMP/flow.log"
FLOW_OUT="$TMP/flow.out"
run_flow() {
  local slot="$1" byname="$2" device="${3-rosemary}" force="${4-}"
  : >"$FLOW_LOG"
  (
    cd "$AKHOME"
    env PATH="$TMP/bin:$PATH" \
      NBK_TEST_LOG="$FLOW_LOG" \
      NBK_TEST_SLOT="$slot" \
      NBK_TEST_BYNAME="$byname" \
      NBK_TEST_DEVICE="$device" \
      NBK_TEST_FORCE_BLOCK="$force" \
      sh anykernel.sh
  ) >"$FLOW_OUT" 2>&1
}

expect_flow_ok() {
  local desc="$1"; shift
  local rc=0
  run_flow "$@" || rc=$?
  if [ "$rc" -eq 0 ] && grep -q '^CALLED:dump_boot$' "$FLOW_LOG" && grep -q '^CALLED:write_boot$' "$FLOW_LOG" && ! grep -q '^ABORT:' "$FLOW_LOG"; then
    pass "$desc"
  else
    fail "$desc (rc=$rc)"
    cat "$FLOW_LOG" "$FLOW_OUT" >&2
  fi
}

expect_flow_abort() {
  local desc="$1" needle="$2"; shift 2
  local rc=0
  run_flow "$@" || rc=$?
  if [ "$rc" -ne 0 ] && grep -q -- "$needle" "$FLOW_LOG" && ! grep -q '^CALLED:' "$FLOW_LOG"; then
    pass "$desc"
  else
    fail "$desc (rc=$rc, expected '$needle', expected no CALLED:write_boot/dump_boot)"
    cat "$FLOW_LOG" "$FLOW_OUT" >&2
  fi
}

BYNAME_A="$TMP/by-name-a"
BYNAME_B="$TMP/by-name-b"
BYNAME_EMPTY="$TMP/by-name-empty"
BYNAME_UNSLOTTED="$TMP/by-name-unslotted"
BYNAME_C="$TMP/by-name-c"
make_byname "$BYNAME_A" boot_a
make_byname "$BYNAME_B" boot_b
make_byname "$BYNAME_EMPTY"
make_byname "$BYNAME_UNSLOTTED" boot
make_byname "$BYNAME_C" boot_c

expect_flow_ok "happy path: rosemary slot _a resolves boot_a and reaches AK3 dump_boot/write_boot (stubbed)" _a "$BYNAME_A" rosemary ""
grep -q "Boot target: $BYNAME_A/boot_a" "$FLOW_LOG" && pass "slot _a targets boot_a path" || { fail "slot _a path"; cat "$FLOW_LOG" >&2; }
expect_flow_ok "happy path: rosemary slot _b resolves boot_b and reaches AK3 dump_boot/write_boot (stubbed)" _b "$BYNAME_B" rosemary ""
grep -q "Boot target: $BYNAME_B/boot_b" "$FLOW_LOG" && pass "slot _b targets boot_b path" || { fail "slot _b path"; cat "$FLOW_LOG" >&2; }

expect_flow_abort "wrong device identity aborts before any write" "does not match rosemary" _a "$BYNAME_A" "secret" ""
expect_flow_abort "empty device identity aborts before any write" "does not match rosemary" _a "$BYNAME_A" "" ""
expect_flow_abort "missing boot partition aborts before any write" "boot partition path was not resolved" _a "$BYNAME_EMPTY" rosemary ""
expect_flow_abort "missing boot partition path aborts before any write" "does not exist" _a "$BYNAME_A" rosemary "$TMP/missing-dir/boot_a"
expect_flow_abort "unknown boot layout: unslotted boot fallback rejected" "unexpected boot layout" _a "$BYNAME_UNSLOTTED" rosemary ""
expect_flow_abort "unknown boot layout: slot/path mismatch rejected" "unexpected boot layout" _a "$BYNAME_B" rosemary "$BYNAME_B/boot_b"
expect_flow_abort "unknown boot layout: unsupported slot suffix rejected" "unknown or missing A/B slot" _c "$BYNAME_C" rosemary ""
expect_flow_abort "unknown boot layout: missing slot suffix rejected" "unknown or missing A/B slot" "" "$BYNAME_UNSLOTTED" rosemary ""

mv "$AKHOME/Image.gz-dtb" "$TMP/Image.gz-dtb.saved"
expect_flow_abort "missing kernel payload aborts before any write" "kernel payload Image.gz-dtb is missing or empty" _a "$BYNAME_A" rosemary ""
printf 'not a gzip stream\n' >"$AKHOME/Image.gz-dtb"
expect_flow_abort "unexpected payload format aborts before any write" "not a gzip stream" _a "$BYNAME_A" rosemary ""
mv "$TMP/Image.gz-dtb.saved" "$AKHOME/Image.gz-dtb"
: >"$AKHOME/dtbo"
expect_flow_abort "unexpected dtbo payload aborts before any write" "unexpected optional partition payload" _a "$BYNAME_A" rosemary ""
rm -f "$AKHOME/dtbo"

echo "== Branding / Telegram validation tests =="
BANNER_FILE="$TMP/banner"
expect_ok "banner builds with Telegram unset" env -u NBKERNEL_TELEGRAM_CHANNEL python3 "$PKG" banner --output "$BANNER_FILE"
for line in "NBKERNEL" "Xiaomi Redmi Note 10S — rosemary" "MediaTek MT6785" "Linux 5.10" "Maintainer: nbnadjm"; do
  grep -qxF "$line" "$BANNER_FILE" && pass "banner contains: $line" || { fail "banner missing: $line"; cat "$BANNER_FILE" >&2; }
done
if grep -q '^Telegram:' "$BANNER_FILE"; then fail "Telegram line must be omitted when unset"; else pass "Telegram line omitted when unset"; fi

expect_ok "banner builds with public Telegram URL" env NBKERNEL_TELEGRAM_CHANNEL="https://t.me/nbkernel_updates" python3 "$PKG" banner --output "$BANNER_FILE"
grep -qxF "Telegram: https://t.me/nbkernel_updates" "$BANNER_FILE" && pass "Telegram URL banner line present" || fail "Telegram URL banner line missing"
expect_ok "banner builds with public Telegram @handle" env NBKERNEL_TELEGRAM_CHANNEL="@nbkernel_updates" python3 "$PKG" banner --output "$BANNER_FILE"
grep -qxF "Telegram: @nbkernel_updates" "$BANNER_FILE" && pass "Telegram handle banner line present" || fail "Telegram handle banner line missing"
expect_fail_contains "invalid Telegram value with newline/injection rejected" "NBKERNEL_TELEGRAM_CHANNEL" env NBKERNEL_TELEGRAM_CHANNEL=$'https://t.me/ok\nui_print pwn' python3 "$PKG" banner --output "$BANNER_FILE"
expect_fail_contains "invalid Telegram value with shell metacharacters rejected" "NBKERNEL_TELEGRAM_CHANNEL" env NBKERNEL_TELEGRAM_CHANNEL="https://t.me/ok;reboot" python3 "$PKG" banner --output "$BANNER_FILE"
expect_fail_contains "invalid Telegram value with wrong scheme rejected" "NBKERNEL_TELEGRAM_CHANNEL" env NBKERNEL_TELEGRAM_CHANNEL="http://t.me/nbkernel_updates" python3 "$PKG" banner --output "$BANNER_FILE"

echo "== Pinned AnyKernel3 template fetch/validation =="
if [ -n "${NBK_TEST_AK3_DIR:-}" ]; then
  AK3_DIR="$NBK_TEST_AK3_DIR"
else
  AK3_DIR="$TMP/AnyKernel3-$AK3_COMMIT"
  expect_ok "fetch and verify pinned AnyKernel3 tarball" bash "$FETCH_AK3" "$AK3_DIR"
fi
expect_ok "validate pinned AnyKernel3 files" python3 "$PKG" validate-ak3 --ak3-dir "$AK3_DIR"

echo "== Synthetic packaging fixture (test-only dummy ARM64 header; not a kernel) =="
FIX="$TMP/fixture"
mkdir -p "$FIX/dtbs"
python3 - "$FIX" <<'PY'
import gzip, struct, sys
from pathlib import Path
fix = Path(sys.argv[1])
raw = bytearray(4096)
raw[0x38:0x3C] = b'ARM\x64'
(fix / 'Image').write_bytes(bytes(raw))
gz = gzip.compress(bytes(raw), mtime=0)
(fix / 'Image.gz').write_bytes(gz)
(fix / 'Image.gz-dtb').write_bytes(gz)
# Minimal valid FDT header for packaging-layout tests only.
def fdt():
    buf = bytearray(64)
    struct.pack_into('>IIIIIII', buf, 0, 0xD00DFEED, 64, 40, 40, 40, 17, 16)
    return bytes(buf)
(fix / 'dtbs' / 'mt6785.dtb').write_bytes(fdt())
(fix / 'dtbs' / 'rosemary.dtb').write_bytes(fdt())
(fix / 'kernel.config').write_text('CONFIG_LOCALVERSION="-NBKERNEL"\nCONFIG_MTK_PLATFORM="mt6785"\n')
(fix / 'System.map').write_text('ffffffff81000000 T _text\n')
(fix / 'build.log').write_text('synthetic packaging test fixture (no real kernel compiled)\n')
PY
expect_ok "validate synthetic Image" python3 "$PKG" validate-image "$FIX/Image" --kind image
expect_ok "validate synthetic Image.gz" python3 "$PKG" validate-image "$FIX/Image.gz" --kind image-gz
expect_ok "validate synthetic Image.gz-dtb" python3 "$PKG" validate-image "$FIX/Image.gz-dtb" --kind image-gz-dtb
expect_ok "validate synthetic DTB" python3 "$PKG" validate-dtb "$FIX/dtbs/rosemary.dtb"
python3 - "$FIX/bad.gz" <<'PY'
import sys
open(sys.argv[1], 'wb').write(b'not gzip')
PY
expect_fail_contains "validate-image rejects non-gzip payload" "gzip" python3 "$PKG" validate-image "$FIX/bad.gz" --kind image-gz-dtb

DIST="$TMP/dist"
expect_ok "build synthetic recovery ZIP package" env -u NBKERNEL_TELEGRAM_CHANNEL python3 "$PKG" build \
  --build-dir "$FIX" \
  --ak3-dir "$AK3_DIR" \
  --overlay-dir "$OVERLAY" \
  --dist-dir "$DIST" \
  --workdir "$TMP/work" \
  --source-commit "$SOURCE_COMMIT" \
  --kernel-release "$RELEASE" \
  --kernel-version "5.10.214" \
  --defconfig "arch/arm64/configs/rosemary_defconfig" \
  --compiler "clang version test-fixture-only" \
  --cross-compile "aarch64-linux-gnu-" \
  --toolchain-details "synthetic packaging test fixture (no real kernel compiled)" \
  --build-command "synthetic packaging test fixture" \
  --build-timestamp "2026-12-21T00:00:00Z" \
  --ak3-commit "$AK3_COMMIT" \
  --ak3-tarball-sha256 "$AK3_TARBALL_SHA"

ZIP="$DIST/NBKERNEL-rosemary-5.10-${RELEASE}-recovery.zip"
for f in "$ZIP" "$DIST/Image" "$DIST/Image.gz" "$DIST/Image.gz-dtb" "$DIST/dtbs/rosemary.dtb" "$DIST/dtbs/mt6785.dtb" "$DIST/kernel.config" "$DIST/build.log" "$DIST/BUILD_INFO.txt" "$DIST/SHA256SUMS"; do
  [ -s "$f" ] && pass "dist file present: $(basename "$f")" || fail "dist file missing/empty: $f"
done

if command -v unzip >/dev/null 2>&1; then
  expect_ok "unzip -t archive integrity" unzip -t "$ZIP"
  expect_ok "unzip -l root layout (no enclosing directory)" bash -c 'unzip -Z1 "$1" | grep -qx "anykernel.sh" && unzip -Z1 "$1" | grep -qx "Image.gz-dtb" && ! unzip -Z1 "$1" | grep -q "^AnyKernel3/"' _ "$ZIP"
else
  fail "unzip command not available for unzip -t check"
fi
PAYLOAD_SHA="$(sha256sum "$FIX/Image.gz-dtb" | awk '{print $1}')"
expect_ok "validate-zip with expected payload checksum" python3 "$PKG" validate-zip "$ZIP" --expected-payload-sha256 "$PAYLOAD_SHA" --expected-release "$RELEASE"
expect_ok "verify-checksums on dist" python3 "$PKG" verify-checksums --dir "$DIST" --file SHA256SUMS
unzip -p "$ZIP" banner >"$TMP/zip-banner"
for line in "NBKERNEL" "Xiaomi Redmi Note 10S — rosemary" "MediaTek MT6785" "Linux 5.10" "Maintainer: nbnadjm"; do
  grep -qxF "$line" "$TMP/zip-banner" && pass "ZIP banner contains: $line" || fail "ZIP banner missing: $line"
done
grep -q '^Telegram:' "$TMP/zip-banner" && fail "ZIP banner unexpectedly has Telegram line" || pass "ZIP banner omits unset Telegram line"
grep -q '^device_boot_test=NOT TESTED$' "$DIST/BUILD_INFO.txt" && pass "BUILD_INFO records DEVICE BOOT TEST: NOT TESTED" || fail "BUILD_INFO missing boot-test label"
grep -q '^hardware_validation=NOT TESTED$' "$DIST/BUILD_INFO.txt" && pass "BUILD_INFO records HARDWARE VALIDATION: NOT TESTED" || fail "BUILD_INFO missing hardware label"
grep -q '^zip_sha256=' "$DIST/BUILD_INFO.txt" && pass "BUILD_INFO records zip sha256" || fail "BUILD_INFO missing zip sha256"

echo "== Failure cases: invalid ZIP structure, tampered banner, failed checksum =="
BADZIPS="$TMP/badzips"
mkdir -p "$BADZIPS"
python3 - "$ZIP" "$BADZIPS" <<'PY'
import sys, zipfile
from pathlib import Path
src = Path(sys.argv[1]); out = Path(sys.argv[2])
def clone(dst, transform):
    with zipfile.ZipFile(src) as zin, zipfile.ZipFile(out / dst, 'w', zipfile.ZIP_DEFLATED) as zout:
        for info in zin.infolist():
            data = zin.read(info.filename)
            res = transform(info.filename, data)
            if res is None:
                continue
            for name, payload in res:
                zout.writestr(name, payload)
clone('enclosing-dir.zip', lambda n, d: [('AnyKernel3/' + n, d)])
clone('missing-license.zip', lambda n, d: None if n == 'LICENSE' else [(n, d)])
clone('missing-payload.zip', lambda n, d: None if n == 'Image.gz-dtb' else [(n, d)])
clone('extra-dtbo.zip', lambda n, d: [(n, d)] + ([('dtbo.img', b'DTBO')] if n == 'LICENSE' else []))
clone('placeholder.zip', lambda n, d: [(n, d)] + ([('patch/placeholder', b'x')] if n == 'LICENSE' else []))
def tamper_banner(n, d):
    if n == 'banner':
        d = b'NBKERNEL\nXiaomi Redmi Note 10S \xe2\x80\x94 rosemary\nMediaTek MT6785\nLinux 5.10\nMaintainer: nbnadjm\nui_print pwned\n'
    return [(n, d)]
clone('tampered-banner.zip', tamper_banner)
PY
expect_fail_contains "invalid ZIP structure: enclosing directory rejected" "top-level layout" python3 "$PKG" validate-zip "$BADZIPS/enclosing-dir.zip"
expect_fail_contains "invalid ZIP structure: missing LICENSE rejected" "missing=['LICENSE']" python3 "$PKG" validate-zip "$BADZIPS/missing-license.zip"
expect_fail_contains "invalid ZIP structure: missing kernel payload rejected" "missing=['Image.gz-dtb']" python3 "$PKG" validate-zip "$BADZIPS/missing-payload.zip"
expect_fail_contains "invalid ZIP structure: speculative dtbo payload rejected" "top-level layout" python3 "$PKG" validate-zip "$BADZIPS/extra-dtbo.zip"
expect_fail_contains "invalid ZIP structure: template placeholder rejected" "top-level layout" python3 "$PKG" validate-zip "$BADZIPS/placeholder.zip"
expect_fail_contains "invalid ZIP structure: injected banner line rejected" "banner" python3 "$PKG" validate-zip "$BADZIPS/tampered-banner.zip"
expect_fail_contains "failed checksum: wrong expected payload hash rejected" "payload checksum mismatch" python3 "$PKG" validate-zip "$ZIP" --expected-payload-sha256 "$(printf '0%.0s' {1..64})"

TAMPERED="$TMP/tampered-dist"
cp -a "$DIST" "$TAMPERED"
printf 'tampered' >>"$TAMPERED/Image"
expect_fail_contains "failed checksum: tampered Image rejected by SHA256SUMS" "checksum mismatch for Image" python3 "$PKG" verify-checksums --dir "$TAMPERED" --file SHA256SUMS

echo "== Summary =="
echo "PASSED=$PASS FAILED=$FAIL"
if [ "$FAIL" -ne 0 ]; then
  exit 1
fi
echo "ALL HOST PACKAGING/INSTALLER TESTS PASSED"

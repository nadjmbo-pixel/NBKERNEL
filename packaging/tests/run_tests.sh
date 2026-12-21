#!/usr/bin/env bash
# Host-side packaging and installer decision-logic tests for NBKERNEL.
# No phone, recovery, fastboot, or block device is used or modified.
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PKG="$ROOT/packaging/scripts/package.py"
FETCH_AK3="$ROOT/packaging/scripts/fetch-anykernel3.sh"
FETCH_KSU="$ROOT/packaging/scripts/fetch-kernelsu.sh"
INTEGRATE_KSU="$ROOT/packaging/scripts/integrate-kernelsu.py"
CONFIG_FRAGMENT="$ROOT/packaging/configs/rosemary-android.config"
MTK_PATCH="$ROOT/packaging/patches/0001-mtk-weak-stub-export-guards.patch"
LINKAGE_PATCH="$ROOT/packaging/patches/0002-fix-static-exported-mtk-charger-eem-symbols.patch"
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
expect_ok "sh -n nbk-backup.sh" sh -n "$OVERLAY/nbk-backup.sh"
expect_ok "bash -n fetch-kernelsu.sh" bash -n "$FETCH_KSU"
expect_ok "python3 -m py_compile integrate-kernelsu.py" python3 -m py_compile "$INTEGRATE_KSU"
expect_ok "bash -n run_tests.sh" bash -n "$0"
expect_ok "python3 -m py_compile package.py" python3 -m py_compile "$PKG"
expect_ok "MTK weak-export guard patch present with reviewed guards" bash -c '
  test -s "$1" || exit 1
  for tok in \
    "#if !IS_ENABLED(CONFIG_SND_SOC_MEDIATEK)" \
    register_3way_semaphore_notifier unregister_3way_semaphore_notifier \
    "#if !IS_ENABLED(CONFIG_MTK_TRUSTED_MEMORY_SUBSYSTEM)" dmabuf_to_secure_handle \
    "#if !IS_ENABLED(CONFIG_MTK_CLKBUF) || !IS_ENABLED(CONFIG_MTK_CLKBUF_V1)" \
    clk_buf_voter_ctrl_by_id; do
    grep -Fq -- "$tok" "$1" || exit 1
  done
' _ "$MTK_PATCH"
expect_ok "static-export linkage patch drops static from all 43 exported definitions" bash -c '
  test -s "$1" || exit 1
  test "$(grep -c "^-static " "$1")" = "43" || exit 1
  test "$(grep -c "^+static " "$1")" = "0" || exit 1
  for tok in \
    "+int bq2597x_enable_charge(struct bq2597x *bq, bool enable)" \
    "+int bq2597x_enable_batovp_alarm(struct bq2597x *bq, bool enable)" \
    "+int bq2597x_enable_batocp_alarm(struct bq2597x *bq, bool enable)" \
    "+int bq2597x_set_wdt(struct bq2597x *bq, int ms)" \
    "+int sc8551_set_charge_mode(struct bq2597x *bq, int mode)" \
    "+void bq2597x_dump_reg(struct bq2597x *bq)" \
    "+void mt_ptp_lock(unsigned long *flags)" \
    "+void mt_ptp_unlock(unsigned long *flags)"; do
    grep -Fq -- "$tok" "$1" || exit 1
  done
' _ "$LINKAGE_PATCH"

echo "== AnyKernel3 / preflight install-flow tests (mock device, no writes) =="
AKHOME="$TMP/akhome"
mkdir -p "$AKHOME/tools" "$TMP/bin"
cp "$OVERLAY/anykernel.sh" "$AKHOME/anykernel.sh"
cp "$OVERLAY/nbk-preflight.sh" "$AKHOME/nbk-preflight.sh"
cp "$OVERLAY/nbk-backup.sh" "$AKHOME/nbk-backup.sh"

cat >"$AKHOME/tools/ak3-core.sh" <<'STUB'
# Host-test stub emulating only the AK3 variables/functions needed by anykernel.sh.
# It NEVER reads or writes a real block device.
AKHOME="${AKHOME:-$PWD}"
ui_print() { printf '%s\n' "$*" >> "${NBK_TEST_LOG:?}"; }
abort() { printf 'ABORT: %s\n' "$*" >> "${NBK_TEST_LOG:?}"; exit 1; }
dump_boot() {
  printf 'CALLED:dump_boot\n' >> "${NBK_TEST_LOG:?}"
  BOOTIMG="$AKHOME/boot.img"
  if [ "${NBK_TEST_EMPTY_BOOTIMG:-0}" = "1" ]; then
    : > "$BOOTIMG"
  else
    printf 'NBKERNEL mock dumped boot image slot=%s block=%s\n' "$SLOT" "$BLOCK" > "$BOOTIMG"
  fi
}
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
  local slot="$1" byname="$2" device="${3-rosemary}" force="${4-}" backup_dir="${5-$TMP/backup}"
  : >"$FLOW_LOG"
  if [ "$backup_dir" = "$TMP/backup" ]; then
    rm -rf "$TMP/backup"
  fi
  (
    cd "$AKHOME"
    env PATH="$TMP/bin:$PATH" \
      NBK_TEST_LOG="$FLOW_LOG" \
      NBK_TEST_SLOT="$slot" \
      NBK_TEST_BYNAME="$byname" \
      NBK_TEST_DEVICE="$device" \
      NBK_TEST_FORCE_BLOCK="$force" \
      NBK_BACKUP_DIR="$backup_dir" \
      NBK_TEST_EMPTY_BOOTIMG="${NBK_TEST_EMPTY_BOOTIMG-0}" \
      sh anykernel.sh
  ) >"$FLOW_OUT" 2>&1
}

expect_flow_ok() {
  local desc="$1"; shift
  local rc=0
  run_flow "$@" || rc=$?
  local bak
  bak="$(find "$TMP/backup" -maxdepth 1 -type f -name 'boot_*.img' 2>/dev/null | head -n1 || true)"
  if [ "$rc" -eq 0 ] && grep -q '^CALLED:dump_boot$' "$FLOW_LOG" && grep -q '^CALLED:write_boot$' "$FLOW_LOG" && ! grep -q '^ABORT:' "$FLOW_LOG" && [ -n "$bak" ] && [ -f "$bak.sha256" ] && [ -f "$bak.txt" ] && cmp -s "$bak" "$AKHOME/boot.img"; then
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

expect_backup_abort() {
  local desc="$1" needle="$2"; shift 2
  local rc=0
  run_flow "$@" || rc=$?
  if [ "$rc" -ne 0 ] && grep -q -- "$needle" "$FLOW_LOG" && grep -q '^CALLED:dump_boot$' "$FLOW_LOG" && ! grep -q '^CALLED:write_boot$' "$FLOW_LOG"; then
    pass "$desc"
  else
    fail "$desc (rc=$rc, expected '$needle' after dump_boot and before write_boot)"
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
dump_line="$(grep -n '^CALLED:dump_boot$' "$FLOW_LOG" | cut -d: -f1)"
backup_line="$(grep -n '^Boot backup created:' "$FLOW_LOG" | cut -d: -f1)"
write_line="$(grep -n '^CALLED:write_boot$' "$FLOW_LOG" | cut -d: -f1)"
if [ -n "$dump_line" ] && [ -n "$backup_line" ] && [ -n "$write_line" ] && [ "$dump_line" -lt "$backup_line" ] && [ "$backup_line" -lt "$write_line" ]; then
  pass "backup occurs after dump_boot and before write_boot"
else
  fail "backup order wrong (dump=$dump_line backup=$backup_line write=$write_line)"
fi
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
: >"$TMP/not-a-dir"
expect_flow_abort "unwritable backup directory aborts before dump_boot/write_boot" "configured backup directory is not writable" _a "$BYNAME_A" rosemary "" "$TMP/not-a-dir/backup"
mkdir -p "$TMP/backup-fail"
NBK_TEST_EMPTY_BOOTIMG=1 expect_backup_abort "empty dumped boot image aborts after dump_boot and before write_boot" "boot image .* is missing or empty" _a "$BYNAME_A" rosemary ""
unset NBK_TEST_EMPTY_BOOTIMG || true

echo "== Config fragment / effective config validation tests =="
python3 - "$CONFIG_FRAGMENT" "$TMP/effective.config" <<'PY'
import sys
from pathlib import Path
frag = Path(sys.argv[1]).read_text()
out = []
for line in frag.splitlines():
    line = line.strip()
    if line.startswith('CONFIG_'):
        out.append(line)
out.append('CONFIG_LOCALVERSION="-NBKERNEL"')
Path(sys.argv[2]).write_text('\n'.join(out) + '\n')
PY
expect_ok "validate synthetic effective Android config" python3 "$PKG" validate-config "$TMP/effective.config"
sed '/^CONFIG_KSU=/d' "$TMP/effective.config" > "$TMP/no-ksu.config"
expect_fail_contains "effective config rejects missing CONFIG_KSU" "CONFIG_KSU must be =y" python3 "$PKG" validate-config "$TMP/no-ksu.config"
sed '/^CONFIG_ANDROID_BINDER_IPC=/d' "$TMP/effective.config" > "$TMP/no-binder.config"
expect_fail_contains "effective config rejects missing binder" "CONFIG_ANDROID_BINDER_IPC must be =y" python3 "$PKG" validate-config "$TMP/no-binder.config"
{ cat "$TMP/effective.config"; printf 'CONFIG_MTK_SCP=y\n'; } > "$TMP/mtk-scp.config"
expect_fail_contains "effective config rejects colliding mainline MTK_SCP" "CONFIG_MTK_SCP must remain disabled" python3 "$PKG" validate-config "$TMP/mtk-scp.config"

echo "== KernelSU source provenance validation tests =="
KSU_DIR="${NBK_TEST_KSU_DIR:-}"
if [ -z "$KSU_DIR" ]; then
  KSU_DIR="$TMP/KernelSU"
  expect_ok "fetch and verify pinned official KernelSU v3.3.2 with full history" bash "$FETCH_KSU" "$KSU_DIR"
fi
expect_ok "validate official KernelSU tag/commit/history/license pins" python3 "$INTEGRATE_KSU" --ksu-dir "$KSU_DIR" --validate-ksu-only
BADKSU="$TMP/bad-ksu"
mkdir -p "$BADKSU"
git -C "$BADKSU" init -q
git -C "$BADKSU" config user.email test@example.invalid
git -C "$BADKSU" config user.name test
printf 'fake\n' >"$BADKSU/LICENSE"
git -C "$BADKSU" add LICENSE
git -C "$BADKSU" commit -qm fixture
expect_fail_contains "KernelSU validation rejects wrong commit" "KernelSU HEAD" python3 "$INTEGRATE_KSU" --ksu-dir "$BADKSU" --validate-ksu-only
expect_fail_contains "KernelSU integration rejects unpinned kernel driver files" "invalid kernel tree" python3 "$INTEGRATE_KSU" --kernel-dir "$TMP/not-a-kernel" --ksu-dir "$KSU_DIR" --check-only

echo "== Boot v2 / DTBO / FDT structural validation tests =="
python3 - "$TMP/boot-fixture.img" "$TMP/boot-bad.img" <<'PY'
import gzip, struct, sys
from pathlib import Path
def fdt():
    strings = b'test\0'
    struct_blk = struct.pack('>I', 1) + struct.pack('>I', 0) + b'\0'*8 + struct.pack('>I', 2)
    struct_blk += struct.pack('>I', 9) + struct.pack('>I', 0) + b'\0'*8 + struct.pack('>I', 0)
    struct_blk += struct.pack('>I', 0xdeadbeef)
    off_rsv = 40
    off_struct = 56
    off_strings = off_struct + len(struct_blk)
    total = off_strings + len(strings)
    hdr = struct.pack('>IIIIIIIIII', 0xD00DFEED, total, off_struct, off_strings, off_rsv, 17, 16, 0, len(strings), len(struct_blk))
    rsv = b'\0' * 16
    return hdr + rsv + struct_blk + strings
page = 2048
raw = bytearray(4096)
raw[0x38:0x3C] = b'ARM\x64'
kernel = gzip.compress(bytes(raw), mtime=0) + fdt()
ramdisk = gzip.compress(b'mock-ramdisk', mtime=0)
f0 = fdt()
dtbo = struct.pack('>IIIIIII', 0xD7B7AB1E, 64 + len(f0), 32, 32, 1, 32, 0) + b'\0'*4
dtbo = dtbo + struct.pack('>IIIII', len(f0), 64, 0, 0, 0) + b'\0'*12 + f0
pg = lambda n: (n + page - 1) // page * page
hdr = bytearray(page)
struct.pack_into('<8sIIIIII', hdr, 0, b'ANDROID!', len(kernel), 0x10008000, len(ramdisk), 0x11000000, 0, 0)
struct.pack_into('<II', hdr, 32, 0x10000100, page)
struct.pack_into('<I', hdr, 40, 2)
struct.pack_into('<I', hdr, 44, 0x18000189)
struct.pack_into('<I', hdr, 1644, 1660)
struct.pack_into('<I', hdr, 1648, len(dtbo))
struct.pack_into('<Q', hdr, 1652, 0x11f00000)
img = bytes(hdr) + kernel + b'\0' * (pg(len(kernel)) - len(kernel)) + ramdisk + b'\0' * (pg(len(ramdisk)) - len(ramdisk)) + dtbo
Path(sys.argv[1]).write_bytes(img)
Path(sys.argv[2]).write_bytes(b'NOTBOOT' + img[8:])
PY
expect_ok "validate synthetic boot v2 with DTBO header section and appended FDT" python3 "$PKG" validate-boot "$TMP/boot-fixture.img"
expect_fail_contains "validate-boot rejects non-ANDROID! header" "missing ANDROID! magic" python3 "$PKG" validate-boot "$TMP/boot-bad.img"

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

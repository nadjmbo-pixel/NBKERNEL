# NBKERNEL installer preflight checks.
# Sourced by anykernel.sh after AnyKernel3's setup_ak and before dump_boot/write_boot.
# Fail-closed: every failed check calls AK3 abort() before any write is attempted.
# Written in POSIX shell syntax for busybox ash and host-side mock tests.

nbk_preflight_fail() {
  ui_print " ";
  ui_print "NBKERNEL preflight FAILED: $1";
  ui_print "Aborting BEFORE any partition write. Nothing was flashed or modified.";
  abort "NBKERNEL preflight failed: $1";
}

nbk_getprop_value() {
  # $1 = Android property name. Uses the recovery getprop if available.
  if command -v getprop >/dev/null 2>&1; then
    getprop "$1" 2>/dev/null | tr -d '\r\n'
  fi
}

nbk_check_device_identity() {
  local prop val
  for prop in ro.product.device ro.build.product ro.product.vendor.device ro.vendor.product.device; do
    val=$(nbk_getprop_value "$prop")
    if [ "$val" = "rosemary" ]; then
      return 0
    fi
  done
  return 1
}

nbk_preflight() {
  local slot block base expected payload magic unexpected

  ui_print "NBKERNEL preflight: checking device identity...";
  if ! nbk_check_device_identity; then
    nbk_preflight_fail "device identity does not match rosemary (checked ro.product.device, ro.build.product, ro.product.vendor.device, ro.vendor.product.device)";
  fi
  ui_print "Device check: rosemary / Xiaomi Redmi Note 10S / MediaTek MT6785";

  ui_print "NBKERNEL preflight: checking A/B slot and boot partition layout...";
  if [ "${IS_SLOT_DEVICE:-0}" != "1" ]; then
    nbk_preflight_fail "A/B slot handling is not enabled (IS_SLOT_DEVICE != 1)";
  fi

  slot="${SLOT:-}";
  case "$slot" in
    _a|_b)
      ;;
    *)
      nbk_preflight_fail "unknown or missing A/B slot suffix '${slot}' (expected _a or _b)";
      ;;
  esac

  block="${BLOCK:-}";
  if [ -z "$block" ]; then
    nbk_preflight_fail "boot partition path was not resolved";
  fi

  base="${block##*/}";
  expected="boot${slot}";
  if [ "$base" != "$expected" ]; then
    nbk_preflight_fail "unexpected boot layout: resolved partition '$block' is not active-slot partition '$expected' (boot/vendor_boot/init_boot mismatches are not supported)";
  fi

  if [ ! -e "$block" ]; then
    nbk_preflight_fail "resolved boot partition '$block' does not exist";
  fi
  ui_print "Boot target: $block (active slot $slot)";

  ui_print "NBKERNEL preflight: checking kernel payload...";
  payload="$AKHOME/Image.gz-dtb";
  if [ ! -f "$payload" ] || [ ! -s "$payload" ]; then
    nbk_preflight_fail "required kernel payload Image.gz-dtb is missing or empty";
  fi

  magic=$(dd if="$payload" bs=1 count=2 2>/dev/null | od -An -tx1 2>/dev/null | tr -d '[:space:]');
  if [ "$magic" != "1f8b" ]; then
    nbk_preflight_fail "unexpected kernel payload format: Image.gz-dtb is not a gzip stream (magic '${magic}')";
  fi

  # NBKERNEL intentionally ships no DTB/DTBO/DLKM override payloads. Reject
  # unexpected payload files so a modified ZIP cannot write extra partitions.
  for unexpected in dtb dtb.img dtbo dtbo.img recovery_dtbo recovery_dtbo.img vendor_dlkm vendor_dlkm.img system_dlkm system_dlkm.img; do
    if [ -e "$AKHOME/$unexpected" ]; then
      nbk_preflight_fail "unexpected optional partition payload '$unexpected' is not supported by this package";
    fi
  done

  ui_print "Payload check: Image.gz-dtb present (gzip stream)";
  ui_print "NBKERNEL preflight passed. No partition has been written yet.";
}

# NBKERNEL recoverable boot backup helpers.
# Sourced by anykernel.sh after AnyKernel3 setup_ak/preflight.
# nbk_backup_prepare selects and validates a persistent writable backup directory
# BEFORE dump_boot. nbk_backup_create copies raw $BOOTIMG after dump_boot and
# verifies its SHA-256 BEFORE write_boot. Any failure aborts fail-closed.
# Written in POSIX shell syntax for busybox ash and host-side mock tests.

nbk_backup_fail() {
  ui_print " ";
  ui_print "NBKERNEL backup FAILED: $1";
  ui_print "Aborting WITHOUT modifying the boot partition. Nothing was flashed or written to any block device.";
  abort "NBKERNEL backup failed: $1";
}

nbk_sha256_file() {
  local out=""
  if command -v sha256sum >/dev/null 2>&1; then
    out=$(sha256sum "$1" 2>/dev/null) || return 1
  elif command -v busybox >/dev/null 2>&1; then
    out=$(busybox sha256sum "$1" 2>/dev/null) || return 1
  else
    return 1
  fi
  set -- $out
  case "${1:-}" in
    *[!0-9a-fA-F]*|"") return 1 ;;
  esac
  [ "${#1}" -eq 64 ] || return 1
  printf '%s\n' "$1" | tr 'A-F' 'a-f'
}

nbk_backup_try_dir() {
  local cand="$1" probe
  [ -n "$cand" ] || return 1
  if ! mkdir -p "$cand" 2>/dev/null; then
    return 1
  fi
  [ -d "$cand" ] && [ -w "$cand" ] || return 1
  probe="$cand/.nbk-write-test.$$"
  if ! ( : >"$probe" ) 2>/dev/null; then
    return 1
  fi
  rm -f "$probe" 2>/dev/null || true
  return 0
}

nbk_backup_prepare() {
  local zipdir="" cand=""

  if [ -n "${NBK_BACKUP_DIR:-}" ]; then
    if ! nbk_backup_try_dir "$NBK_BACKUP_DIR"; then
      nbk_backup_fail "configured backup directory is not writable: $NBK_BACKUP_DIR";
    fi
    NBK_BACKUP_ROOT="$NBK_BACKUP_DIR";
    ui_print "Boot backup directory: $NBK_BACKUP_ROOT";
    return 0;
  fi

  # Prefer the directory containing the installer ZIP when it is persistent
  # (never /tmp or sideload, which are ephemeral).
  if [ -n "${ZIPFILE:-}" ]; then
    zipdir=$(dirname "$ZIPFILE" 2>/dev/null || true);
    case "$zipdir" in
      /tmp|/tmp/*|/sideload|/sideload/*|/cache|/cache/*|"")
        ;;
      *)
        if [ -d "$zipdir" ] && [ -w "$zipdir" ]; then
          cand="$zipdir/NBKERNEL/backup";
          if nbk_backup_try_dir "$cand"; then
            NBK_BACKUP_ROOT="$cand";
            ui_print "Boot backup directory: $NBK_BACKUP_ROOT";
            return 0;
          fi
        fi
        ;;
    esac
  fi

  for cand in "/sdcard/NBKERNEL/backup" "/data/media/0/NBKERNEL/backup"; do
    if nbk_backup_try_dir "$cand"; then
      NBK_BACKUP_ROOT="$cand";
      ui_print "Boot backup directory: $NBK_BACKUP_ROOT";
      return 0;
    fi
  done

  nbk_backup_fail "no persistent writable backup directory found (checked ZIP directory, /sdcard/NBKERNEL/backup and /data/media/0/NBKERNEL/backup). Place the ZIP on /sdcard or provide persistent storage before installing.";
}

nbk_backup_create() {
  local src="${BOOTIMG:-}" root="${NBK_BACKUP_ROOT:-}" slot="${SLOT:-unknown}" ts base dest src_sha dest_sha src_size dest_size det_size

  [ -n "$root" ] || nbk_backup_fail "backup directory was not prepared";
  [ -d "$root" ] && [ -w "$root" ] || nbk_backup_fail "backup directory is no longer writable: $root";
  [ -n "$src" ] && [ -f "$src" ] && [ -s "$src" ] || nbk_backup_fail "dumped boot image '$src' is missing or empty";

  ts=$(date -u +%Y%m%d-%H%M%S 2>/dev/null || echo unknown);
  case "$slot" in
    _a|_b) ;;
    *) slot="unknown" ;;
  esac
  base="boot${slot}-${ts}-$$.img";
  dest="$root/$base";

  src_sha=$(nbk_sha256_file "$src") || nbk_backup_fail "sha256sum is unavailable or failed for source boot image";
  src_size=$(wc -c <"$src" 2>/dev/null | tr -d ' ') || nbk_backup_fail "cannot determine source boot image size";

  cp "$src" "$dest" 2>/dev/null || nbk_backup_fail "copying boot image to $dest failed";
  [ -s "$dest" ] || nbk_backup_fail "backup file '$dest' is empty after copy";
  dest_sha=$(nbk_sha256_file "$dest") || nbk_backup_fail "sha256sum failed for backup file";
  det_size=$(wc -c <"$dest" 2>/dev/null | tr -d ' ') || nbk_backup_fail "cannot determine backup size";
  dest_size="$det_size";
  [ "$src_size" = "$dest_size" ] || nbk_backup_fail "backup size mismatch ($src_size != $dest_size)";
  [ "$src_sha" = "$dest_sha" ] || nbk_backup_fail "backup SHA-256 mismatch ($src_sha != $dest_sha)";

  if ! ( printf '%s  %s\n' "$dest_sha" "$base" >"$dest.sha256" ) 2>/dev/null; then
    nbk_backup_fail "could not write checksum sidecar $dest.sha256";
  fi
  if ! (
    printf 'NBKERNEL boot backup\n' >"$dest.txt" &&
    printf 'created_utc=%s\n' "$ts" >>"$dest.txt" &&
    printf 'slot=%s\n' "$slot" >>"$dest.txt" &&
    printf 'source_block=%s\n' "${BLOCK:-unknown}" >>"$dest.txt" &&
    printf 'source_image=%s\n' "$src" >>"$dest.txt" &&
    printf 'backup_file=%s\n' "$dest" >>"$dest.txt" &&
    printf 'size=%s\n' "$dest_size" >>"$dest.txt" &&
    printf 'sha256=%s\n' "$dest_sha" >>"$dest.txt"
  ) 2>/dev/null; then
    nbk_backup_fail "could not write backup metadata $dest.txt";
  fi

  ui_print "Boot backup created: $dest";
  ui_print "Boot backup SHA-256: $dest_sha ($dest_size bytes)";
  ui_print "Keep this backup file and its .sha256 sidecar; restore instructions are in docs/BACKUP_AND_RESTORE.md.";
}

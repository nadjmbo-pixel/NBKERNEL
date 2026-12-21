#!/usr/bin/env python3
"""NBKERNEL package builder and validators (host-side only).

Never touches a phone or block device. Builds a clean AnyKernel3-based recovery ZIP
from exact built kernel artifacts, then validates layout, branding, payload format,
and checksums. All failures exit non-zero.
"""

from __future__ import annotations

import argparse
import datetime as _dt
import hashlib
import os
import re
import shutil
import stat
import struct
import sys
import tempfile
import zlib
import zipfile
from pathlib import Path, PurePosixPath

PINNED_AK3_COMMIT = "41f04bdb4ee30a44e429c2c1131d5e8bb32b15f1"
PINNED_AK3_TARBALL_SHA256 = "792b37fec7d1221570a4f1deb777a2d2cb8261596b1465a70bd7abfb30e268a2"
PINNED_AK3_LICENSE_SHA256 = "df6f65da47d459fdf2a2ef0eadb34f37d838befc91352b64a84f35507bea95cd"
PINNED_AK3_UPDATE_BINARY_SHA256 = "cf3ebe7183d5e3f25e9215cde7ef9dd956e836232a70f2a671891ab4889c7e7d"
PINNED_AK3_AK3CORE_SHA256 = "0544478d92865e2f16aab00676de475af8bbbb0abecea738716f4aea3f484c9b"

PINNED_KSU_REPO = "https://github.com/tiann/KernelSU"
PINNED_KSU_TAG = "v3.3.2"
PINNED_KSU_COMMIT = "fdd2012b811825045f757d6dc502707558f140f7"
PINNED_KSU_COMMIT_COUNT = 2767
PINNED_KSU_VERSION = 30000 + PINNED_KSU_COMMIT_COUNT
PINNED_KSU_TARBALL_SHA256 = "c0353b8e77ac24b80dc8cc6ef2c6f3210b3b753d25dd54a769ffd27650578a05"
PINNED_KSU_LICENSE_SHA256 = "3972dc9744f6499f0f9b2dbf76696f2ae7ad8af9b23dde66d6af86c9dfb36986"
PINNED_KSU_KERNEL_LICENSE_SHA256 = "8177f97513213526df2cf6184d8ff986c675afb514d4e68a404010521b880643"
PINNED_KSU_MANAGER_PACKAGE = "me.weishu.kernelsu"

PINNED_SOURCE_COMMIT = "2c84baa27eb6131c0314d4494f57980c12c0c5e8"
PINNED_SOURCE_REPO = "https://github.com/Youffx/android_kernel_xiaomi_mt6785_5.10"
PINNED_DEFCONFIG = "arch/arm64/configs/rosemary_defconfig"

BANNER_BASE_LINES = [
    "NBKERNEL",
    "Xiaomi Redmi Note 10S — rosemary",
    "MediaTek MT6785",
    "Linux 5.10",
    "Maintainer: nbnadjm",
]
TELEGRAM_RE = re.compile(r"^(?:@[A-Za-z0-9_]{5,32}|https://t\.me/[A-Za-z0-9_]{5,32})$")
RELEASE_RE = re.compile(r"^5\.10\.[0-9]+-NBKERNEL$")
COMMIT_RE = re.compile(r"^[0-9a-f]{40}$")
SAFE_FILENAME_RE = re.compile(r"^[A-Za-z0-9._+-]+$")

ALLOWED_TOP_LEVEL = {
    "META-INF",
    "tools",
    "LICENSE",
    "anykernel.sh",
    "nbk-preflight.sh",
    "nbk-backup.sh",
    "banner",
    "version",
    "Image.gz-dtb",
}
EXPECTED_META_INF = {
    "META-INF/com/google/android/update-binary",
    "META-INF/com/google/android/updater-script",
}
EXPECTED_TOOLS = {
    "tools/ak3-core.sh",
    "tools/busybox",
    "tools/fec",
    "tools/httools_static",
    "tools/lptools_static",
    "tools/magiskboot",
    "tools/magiskpolicy",
    "tools/snapshotupdater_static",
}
FORBIDDEN_ENTRY_PARTS = [
    "README.md",
    ".github",
    "modules",
    "patch",
    "ramdisk",
    "placeholder",
    "vendor_ramdisk",
    "vendor_patch",
]
FORBIDDEN_PAYLOAD_NAMES = {
    "Image",
    "Image.gz",
    "Image.gz-dtb.bak",
    "Image.bz2",
    "Image.lz4",
    "Image.lzma",
    "Image.lzo",
    "Image.xz",
    "Image.fit",
    "zImage",
    "zImage-dtb",
    "dtb",
    "dtb.img",
    "dtbo",
    "dtbo.img",
    "recovery_dtbo",
    "recovery_dtbo.img",
    "vendor_boot",
    "vendor_boot.img",
    "init_boot",
    "init_boot.img",
    "vendor_dlkm",
    "vendor_dlkm.img",
    "system_dlkm",
    "system_dlkm.img",
}


def die(msg: str) -> "None":
    print(f"ERROR: {msg}", file=sys.stderr)
    raise SystemExit(1)


def info(msg: str) -> None:
    print(f"[nbk-package] {msg}")


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def validate_arm64_image_bytes(data: bytes, label: str) -> None:
    if len(data) < 0x40:
        die(f"{label}: uncompressed kernel Image is too small ({len(data)} bytes)")
    magic = data[0x38:0x3C]
    if magic != b"ARM\x64":
        die(f"{label}: missing ARM64 Image header magic at offset 0x38 (found {magic!r})")


def validate_dtb_path(path: Path) -> None:
    if not path.is_file() or path.stat().st_size == 0:
        die(f"DTB missing or empty: {path}")
    data = path.read_bytes()
    if len(data) < 40:
        die(f"DTB too small: {path}")
    magic, totalsize, off_struct, off_strings, off_rsv, version, last_comp = struct.unpack(
        ">IIIIIII", data[:28]
    )
    if magic != 0xD00DFEED:
        die(f"DTB {path}: bad FDT magic 0x{magic:08x}")
    if totalsize < 40 or totalsize != len(data):
        die(f"DTB {path}: totalsize {totalsize} does not match file size {len(data)}")
    if version < 16 or last_comp > version:
        die(f"DTB {path}: unsupported FDT version {version}/{last_comp}")
    if not (40 <= off_struct < totalsize) or not (40 <= off_strings <= totalsize):
        die(f"DTB {path}: invalid structure/strings offsets")
    if off_rsv < 40 or off_rsv + 16 > totalsize:
        die(f"DTB {path}: invalid memory-reservation offset")


def parse_image(path: Path, kind: str) -> dict:
    """Validate an Image / Image.gz / Image.gz-dtb file and return summary."""
    if not path.is_file():
        die(f"kernel image file missing: {path}")
    size = path.stat().st_size
    if size == 0:
        die(f"kernel image file is empty: {path}")
    if kind == "image":
        with path.open("rb") as f:
            head = f.read(0x40)
        validate_arm64_image_bytes(head, str(path))
        return {
            "path": str(path),
            "kind": kind,
            "size": size,
            "image_size": size,
            "appended_dtb_count": 0,
            "appended_dtb_bytes": 0,
        }
    if kind not in ("image-gz", "image-gz-dtb"):
        die(f"unknown image kind: {kind}")
    data = path.read_bytes()
    if data[:2] != b"\x1f\x8b":
        die(f"{path}: missing gzip magic (1f 8b)")
    dec = zlib.decompressobj(16 + zlib.MAX_WBITS)
    try:
        raw = dec.decompress(data)
        raw += dec.flush()
    except zlib.error as exc:
        die(f"{path}: gzip decompression failed: {exc}")
    if not dec.eof:
        die(f"{path}: truncated gzip stream")
    validate_arm64_image_bytes(raw, f"{path} (decompressed)")
    trailing = dec.unused_data
    trailing_count = 0
    trailing_bytes = len(trailing)
    remaining = trailing
    while remaining:
        if len(remaining) < 40:
            die(f"{path}: trailing non-DTB data after gzip stream ({len(remaining)} bytes)")
        magic, totalsize = struct.unpack(">II", remaining[:8])
        if magic != 0xD00DFEED or totalsize < 40 or totalsize > len(remaining):
            die(f"{path}: trailing data after gzip stream is not a valid FDT/DTB")
        trailing_count += 1
        remaining = remaining[totalsize:]
    if kind == "image-gz" and trailing_bytes:
        die(f"{path}: unexpected trailing data after gzip stream")
    return {
        "path": str(path),
        "kind": kind,
        "size": size,
        "image_size": len(raw),
        "appended_dtb_count": trailing_count,
        "appended_dtb_bytes": trailing_bytes,
    }


def _validate_fdt_bytes(data: bytes, label: str) -> dict:
    if len(data) < 40:
        die(f"{label}: FDT too small ({len(data)} bytes)")
    magic, totalsize, off_struct, off_strings, off_rsv, version, last_comp = struct.unpack(
        ">IIIIIII", data[:28]
    )
    if magic != 0xD00DFEED:
        die(f"{label}: bad FDT magic 0x{magic:08x}")
    if totalsize != len(data):
        die(f"{label}: FDT totalsize {totalsize} != {len(data)}")
    if version < 16 or last_comp > version:
        die(f"{label}: unsupported FDT version {version}/{last_comp}")
    if not (40 <= off_struct < totalsize) or not (40 <= off_strings <= totalsize):
        die(f"{label}: invalid FDT offsets")
    if off_rsv < 40 or off_rsv + 16 > totalsize:
        die(f"{label}: invalid FDT memory reservation offset")
    return {"size": len(data), "version": version}


def parse_dtbo_table(data: bytes, label: str) -> list:
    """Validate a big-endian DTBO table and return contained FDT summaries."""
    if len(data) < 32:
        die(f"{label}: DTBO table too small")
    magic, total_size, header_size, entry_size, count, entries_offset, page_size = struct.unpack(
        ">IIIIIII", data[:28]
    )
    if magic != 0xD7B7AB1E:
        die(f"{label}: bad DTBO table magic 0x{magic:08x}")
    if total_size < 32 or total_size > len(data):
        die(f"{label}: DTBO total_size {total_size} invalid for {len(data)} bytes")
    if header_size < 32 or header_size > total_size:
        die(f"{label}: invalid DTBO header_size {header_size}")
    if entry_size < 32:
        die(f"{label}: invalid DTBO entry_size {entry_size}")
    if count == 0 or count > 64:
        die(f"{label}: unsupported DTBO entry count {count}")
    if entries_offset < header_size or entries_offset + entry_size * count > total_size:
        die(f"{label}: DTBO entries exceed table bounds")
    if page_size != 0 and (page_size & (page_size - 1)) != 0:
        die(f"{label}: invalid DTBO page_size {page_size}")
    entries = []
    for i in range(count):
        off = entries_offset + i * entry_size
        dt_size, dt_offset, dt_id, dt_rev, _custom = struct.unpack(">IIIII", data[off : off + 20])
        if dt_size < 40 or dt_offset < header_size or dt_offset + dt_size > total_size:
            die(f"{label}: DTBO entry {i} has invalid size/offset ({dt_size}/{dt_offset})")
        fdt = _validate_fdt_bytes(data[dt_offset : dt_offset + dt_size], f"{label}: DTBO entry {i}")
        entries.append({"id": dt_id, "revision": dt_rev, "offset": dt_offset, **fdt})
    return entries


def parse_boot_image(path: Path) -> dict:
    """Structurally validate an Android boot v2 image without modifying it."""
    if not path.is_file() or path.stat().st_size == 0:
        die(f"boot image missing or empty: {path}")
    data = path.read_bytes()
    if len(data) < 1660:
        die(f"{path}: too small for Android boot v2 header")
    if data[:8] != b"ANDROID!":
        die(f"{path}: missing ANDROID! magic")
    u32 = lambda off: struct.unpack_from("<I", data, off)[0]
    u64 = lambda off: struct.unpack_from("<Q", data, off)[0]
    kernel_size, kernel_addr = u32(8), u32(12)
    ramdisk_size, ramdisk_addr = u32(16), u32(20)
    second_size = u32(24)
    page_size, header_version = u32(36), u32(40)
    header_size = u32(1644)
    dtb_size, dtb_addr = u32(1648), u64(1652)
    if header_version != 2:
        die(f"{path}: expected Android boot header_version 2, found {header_version}")
    if page_size < 2048 or page_size > 65536 or (page_size & (page_size - 1)) != 0:
        die(f"{path}: invalid boot page_size {page_size}")
    if header_size < 1660 or header_size > page_size:
        die(f"{path}: invalid boot header_size {header_size}")
    if kernel_size == 0 or ramdisk_size == 0:
        die(f"{path}: boot image must contain kernel and ramdisk")
    if second_size != 0:
        die(f"{path}: unexpected boot second stage size {second_size}")
    page = lambda n: (n + page_size - 1) // page_size * page_size
    kernel_off = page_size
    ramdisk_off = kernel_off + page(kernel_size)
    second_off = ramdisk_off + page(ramdisk_size)
    dtb_off = second_off + page(second_size)
    end = dtb_off + dtb_size
    if end > len(data):
        die(f"{path}: boot sections extend past end of file ({end} > {len(data)})")
    kernel = data[kernel_off : kernel_off + kernel_size]
    if kernel[:2] != b"\x1f\x8b":
        die(f"{path}: boot kernel is not a gzip stream")
    dec = zlib.decompressobj(16 + zlib.MAX_WBITS)
    try:
        raw = dec.decompress(kernel) + dec.flush()
    except zlib.error as exc:
        die(f"{path}: boot kernel gzip decompression failed: {exc}")
    if not dec.eof:
        die(f"{path}: boot kernel gzip stream truncated")
    validate_arm64_image_bytes(raw, f"{path}: boot kernel")
    trailing = dec.unused_data
    appended_dtbs = []
    remaining = trailing
    while remaining:
        if len(remaining) < 40:
            die(f"{path}: trailing non-FDT bytes in boot kernel")
        magic, totalsize = struct.unpack(">II", remaining[:8])
        if magic != 0xD00DFEED or totalsize < 40 or totalsize > len(remaining):
            die(f"{path}: boot kernel trailing data is not a valid FDT")
        appended_dtbs.append(_validate_fdt_bytes(remaining[:totalsize], f"{path}: appended FDT"))
        remaining = remaining[totalsize:]
    dtb_entries = []
    if dtb_size:
        dtb_data = data[dtb_off : dtb_off + dtb_size]
        if dtb_data[:4] == b"\xd7\xb7\xab\x1e":
            dtb_entries = parse_dtbo_table(dtb_data, f"{path}: header dtb section")
        elif dtb_data[:4] == b"\xd0\x0d\xfe\xed":
            dtb_entries = [_validate_fdt_bytes(dtb_data, f"{path}: header dtb section")]
        else:
            die(f"{path}: header dtb section is neither FDT nor DTBO table")
    return {
        "path": str(path),
        "size": len(data),
        "page_size": page_size,
        "header_version": header_version,
        "header_size": header_size,
        "kernel_size": kernel_size,
        "kernel_addr": kernel_addr,
        "ramdisk_size": ramdisk_size,
        "ramdisk_addr": ramdisk_addr,
        "dtb_size": dtb_size,
        "dtb_addr": dtb_addr,
        "kernel_off": kernel_off,
        "ramdisk_off": ramdisk_off,
        "dtb_off": dtb_off,
        "kernel_sha256": sha256_bytes(kernel),
        "ramdisk_sha256": sha256_bytes(data[ramdisk_off : ramdisk_off + ramdisk_size]),
        "dtb_sha256": sha256_bytes(data[dtb_off : dtb_off + dtb_size]) if dtb_size else "",
        "kernel_image_size": len(raw),
        "kernel_appended_dtb_count": len(appended_dtbs),
        "header_dtb_entries": len(dtb_entries),
        "dtbo_table": bool(dtb_size and data[dtb_off : dtb_off + 4] == b"\xd7\xb7\xab\x1e"),
    }


REQUIRED_Y_CONFIGS = [
    "ANDROID_BINDER_IPC",
    "ANDROID_BINDERFS",
    "ASHMEM",
    "TMPFS",
    "EXT4_FS",
    "EXT4_USE_FOR_EXT2",
    "EXT4_FS_POSIX_ACL",
    "EXT4_FS_SECURITY",
    "FS_ENCRYPTION",
    "FS_ENCRYPTION_INLINE_CRYPT",
    "FS_VERITY",
    "FS_VERITY_BUILTIN_SIGNATURES",
    "FUSE_FS",
    "OVERLAY_FS",
    "QUOTA",
    "QFMT_V2",
    "QUOTA_TREE",
    "QUOTA_NETLINK_INTERFACE",
    "MD",
    "BLK_DEV_DM",
    "DM_VERITY",
    "DM_VERITY_FEC",
    "DM_CRYPT",
    "DM_DEFAULT_KEY",
    "DM_SNAPSHOT",
    "DM_UEVENT",
    "MODULES",
    "MODULE_UNLOAD",
    "MODVERSIONS",
    "MODULE_SRCVERSION_ALL",
    "KPROBES",
    "KPROBE_EVENTS",
    "KALLSYMS",
    "KALLSYMS_ALL",
    "DEBUG_KERNEL",
    "HEADERS_INSTALL",
    "PSI",
    "CGROUP_FREEZER",
    "CGROUP_BPF",
    "PM_WAKELOCKS",
    "PM_WAKELOCKS_GC",
    "UNIX",
    "PACKET",
    "BRIDGE",
    "XFRM_USER",
    "XFRM_SUB_POLICY",
    "INET_ESP",
    "INET6_ESP",
    "NET_KEY",
    "NETDEVICES",
    "NET_CORE",
    "VETH",
    "TUN",
    "NET_SCHED",
    "NET_CLS_ACT",
    "NF_CONNTRACK",
    "NETFILTER_XTABLES",
    "NF_NAT",
    "IP_NF_IPTABLES",
    "IP_NF_FILTER",
    "IP_NF_MANGLE",
    "IP_NF_NAT",
    "IP_NF_TARGET_MASQUERADE",
    "IP_NF_TARGET_REJECT",
    "IP6_NF_IPTABLES",
    "IP6_NF_FILTER",
    "IP6_NF_MANGLE",
    "IP6_NF_TARGET_REJECT",
    "CRYPTO_AES",
    "CRYPTO_XTS",
    "CRYPTO_CTS",
    "CRYPTO_CBC",
    "CRYPTO_ECB",
    "CRYPTO_CTR",
    "CRYPTO_HMAC",
    "CRYPTO_SHA512",
    "ARM64_CRYPTO",
    "CRYPTO_AES_ARM64",
    "CRYPTO_AES_ARM64_CE",
    "CRYPTO_AES_ARM64_CE_BLK",
    "BLK_DEV_LOOP",
    "USB_CONFIGFS_F_ACC",
    "USB_CONFIGFS_F_AUDIO_SRC",
    "USB_CONFIGFS_F_MIDI",
    "KSU",
    "KSU_DISABLE_MANAGER",
    "KSU_DISABLE_POLICY",
]


def validate_kernel_config(path: Path) -> dict:
    if not path.is_file() or path.stat().st_size == 0:
        die(f"kernel config missing or empty: {path}")
    text = path.read_text(encoding="utf-8", errors="replace")
    values = {}
    for line in text.splitlines():
        m = re.match(r"^(CONFIG_[A-Z0-9_]+)=(.*)$", line)
        if m:
            values[m.group(1)] = m.group(2)
    problems = []
    if values.get("CONFIG_LOCALVERSION") != '"-NBKERNEL"':
        problems.append(f"CONFIG_LOCALVERSION != \"-NBKERNEL\" (found {values.get('CONFIG_LOCALVERSION')!r})")
    if values.get("CONFIG_ANDROID_BINDER_DEVICES") != '"binder,hwbinder,vndbinder"':
        problems.append('CONFIG_ANDROID_BINDER_DEVICES must be "binder,hwbinder,vndbinder"')
    if values.get("CONFIG_PM_WAKELOCKS_LIMIT") != "100":
        problems.append(f"CONFIG_PM_WAKELOCKS_LIMIT != 100 (found {values.get('CONFIG_PM_WAKELOCKS_LIMIT')!r})")
    if values.get("CONFIG_KSU") != "y":
        problems.append(f"CONFIG_KSU must be =y (found {values.get('CONFIG_KSU')!r})")
    for sym in REQUIRED_Y_CONFIGS:
        if sym in ("KSU", "KSU_DISABLE_MANAGER", "KSU_DISABLE_POLICY"):
            continue
        if values.get(f"CONFIG_{sym}") != "y":
            problems.append(f"CONFIG_{sym} must be =y (found {values.get(f'CONFIG_{sym}')!r})")
    for sym in ("KSU_DEBUG", "KSU_DISABLE_MANAGER", "KSU_DISABLE_POLICY"):
        if f"CONFIG_{sym}" in values:
            problems.append(f"CONFIG_{sym} must remain unset/default n (found {values['CONFIG_' + sym]!r})")
    # Mainline remoteproc MTK_SCP supports only mt8183/mt8192 and its weak
    # scp_ipi_send() collides with the MT6785 legacy SCP implementation.
    for sym in ("MTK_SCP", "RPMSG_MTK_SCP"):
        if values.get(f"CONFIG_{sym}") not in (None, "n"):
            problems.append(f"CONFIG_{sym} must remain disabled (found {values.get('CONFIG_' + sym)!r})")
    if problems:
        for pr in problems:
            print(f"CONFIG ERROR: {pr}", file=sys.stderr)
        die(f"effective kernel config validation failed with {len(problems)} problem(s)")
    summary = {
        "config": str(path),
        "required_y_checked": len(REQUIRED_Y_CONFIGS) - 3,
        "ksu": values.get("CONFIG_KSU"),
        "localversion": values.get("CONFIG_LOCALVERSION"),
        "binder_devices": values.get("CONFIG_ANDROID_BINDER_DEVICES"),
    }
    info(
        "CONFIG VALID: "
        f"required_y={summary['required_y_checked']} CONFIG_KSU={summary['ksu']} "
        f"LOCALVERSION={summary['localversion']} BINDER_DEVICES={summary['binder_devices']}"
    )
    return summary


def telegram_value_from_env() -> str:
    val = os.environ.get("NBKERNEL_TELEGRAM_CHANNEL", "").strip()
    if not val:
        return ""
    if any(ord(ch) < 32 or ord(ch) == 127 for ch in val):
        die("NBKERNEL_TELEGRAM_CHANNEL contains control characters")
    if not TELEGRAM_RE.fullmatch(val):
        die(
            "NBKERNEL_TELEGRAM_CHANNEL must be a public Telegram URL "
            "(https://t.me/<username>) or handle (@<username>, 5-32 chars [A-Za-z0-9_])"
        )
    return val


def banner_text() -> str:
    lines = list(BANNER_BASE_LINES)
    tg = telegram_value_from_env()
    if tg:
        lines.append(f"Telegram: {tg}")
    return "\n".join(lines) + "\n"


def version_text(release: str, source_commit: str, ak3_commit: str, defconfig: str) -> str:
    if not RELEASE_RE.fullmatch(release):
        die(f"kernel release '{release}' must match 5.10.<patch>-NBKERNEL")
    if not COMMIT_RE.fullmatch(source_commit):
        die(f"invalid source commit: {source_commit}")
    if not COMMIT_RE.fullmatch(ak3_commit):
        die(f"invalid AnyKernel3 commit: {ak3_commit}")
    return (
        "NBKERNEL 5.10 experimental kernel\n"
        f"Kernel release: {release}\n"
        "Device: Xiaomi Redmi Note 10S (rosemary) / MediaTek MT6785\n"
        f"Kernel source: Youffx/android_kernel_xiaomi_mt6785_5.10 @ {source_commit}\n"
        f"Defconfig: {defconfig}\n"
        f"AnyKernel3: osm0sis/AnyKernel3 @ {ak3_commit}\n"
        "Package checks: passed (archive structure and host-side installer tests only)\n"
        f"KernelSU: tiann/KernelSU @ {PINNED_KSU_TAG} ({PINNED_KSU_COMMIT}) version {PINNED_KSU_VERSION}\n"
        "Device boot test: NOT TESTED\n"
        "Hardware validation: NOT TESTED\n"
    )


def _non_comment_lines(text: str) -> list:
    out = []
    for raw in text.splitlines():
        stripped = raw.strip()
        if not stripped or stripped.startswith("#"):
            continue
        out.append(stripped)
    return out


def static_check_anykernel(text: str, label: str = "anykernel.sh") -> None:
    lines = [ln.strip() for ln in text.splitlines()]
    device_lines = [ln for ln in lines if re.match(r"^device\.name[0-9A-Za-z_]*=", ln)]
    if device_lines != ["device.name1=rosemary"]:
        die(f"{label}: strict device set must be exactly device.name1=rosemary (found: {device_lines})")
    for required in [
        "do.devicecheck=1",
        "do.modules=0",
        "do.systemless=0",
        "supported.versions=",
        "supported.patchlevels=",
        "supported.vendorpatchlevels=",
    ]:
        if required not in lines:
            die(f"{label}: required property line missing: {required}")
    kernel_strings = [ln for ln in lines if ln.startswith("kernel.string=")]
    if len(kernel_strings) != 1 or "NBKERNEL" not in kernel_strings[0] or len(kernel_strings[0]) <= len(
        "kernel.string="
    ):
        die(f"{label}: kernel.string must be a single non-empty NBKERNEL line")
    for token in [
        "BLOCK=/dev/block/by-name/boot;",
        "IS_SLOT_DEVICE=1;",
        "SLOT_SELECT=active;",
        "RAMDISK_COMPRESSION=auto;",
        "PATCH_VBMETA_FLAG=0;",
        ". tools/ak3-core.sh;",
        '. "$AKHOME/nbk-preflight.sh";',
        "nbk_preflight;",
        '. "$AKHOME/nbk-backup.sh";',
        "nbk_backup_prepare;",
        "dump_boot;",
        "nbk_backup_create;",
        "write_boot;",
    ]:
        if token not in lines:
            die(f"{label}: required installer line missing: {token}")
    order = [
        "nbk_preflight;",
        '. "$AKHOME/nbk-backup.sh";',
        "nbk_backup_prepare;",
        "dump_boot;",
        "nbk_backup_create;",
        "write_boot;",
    ]
    positions = [lines.index(tok) for tok in order]
    if positions != sorted(positions):
        die(f"{label}: installer step order must be preflight -> backup_prepare -> dump_boot -> backup_create -> write_boot")
    code_lines = _non_comment_lines(text)
    for ln in code_lines:
        if re.match(r"^(reboot|fastboot|sideload|curl|wget|flash_generic|flash_boot|mkfs|wipe)\b", ln):
            die(f"{label}: forbidden direct command in installer flow: {ln}")
    lowered = text.lower()
    for scheme in ("http://", "https://"):
        if scheme in lowered:
            die(f"{label}: installer script must not contain network URLs")
    if "device.name" in text and len(device_lines) != 1:
        die(f"{label}: unexpected device.name properties")


def static_check_backup(text: str, label: str = "nbk-backup.sh") -> None:
    for token in [
        "nbk_backup_prepare()",
        "nbk_backup_create()",
        "nbk_backup_fail()",
        "NBK_BACKUP_DIR",
        "NBK_BACKUP_ROOT",
        "BOOTIMG",
        "sha256sum",
        "cp ",
        "abort ",
        "Boot backup SHA-256:",
    ]:
        if token not in text:
            die(f"{label}: expected backup token missing: {token}")
    for ln in _non_comment_lines(text):
        if re.match(r"^(reboot|fastboot|sideload|curl|wget|flash_generic|flash_boot|mkfs|wipe)\b", ln):
            die(f"{label}: forbidden direct command in backup helper: {ln}")
        if re.search(r"\bof=\$", ln):
            die(f"{label}: backup helper must never write block devices: {ln}")
    for scheme in ("http://", "https://"):
        if scheme in text.lower():
            die(f"{label}: backup helper must not contain network URLs")


def static_check_preflight(text: str, label: str = "nbk-preflight.sh") -> None:
    for token in [
        "nbk_preflight()",
        "nbk_check_device_identity",
        "nbk_preflight_fail",
        "ro.product.device",
        "ro.build.product",
        "ro.product.vendor.device",
        "ro.vendor.product.device",
        "rosemary",
        "IS_SLOT_DEVICE",
        "_a|_b",
        'expected="boot${slot}"',
        "Image.gz-dtb",
        "1f8b",
        "abort ",
    ]:
        if token not in text:
            die(f"{label}: expected preflight token missing: {token}")
    for ln in _non_comment_lines(text):
        if re.match(r"^(reboot|fastboot|sideload|curl|wget|flash_generic|flash_boot|mkfs|wipe)\b", ln):
            die(f"{label}: forbidden direct command in preflight: {ln}")
        if re.search(r"\bof=\$", ln):
            die(f"{label}: preflight must be read-only and not write block devices: {ln}")
    lowered = text.lower()
    for scheme in ("http://", "https://"):
        if scheme in lowered:
            die(f"{label}: preflight script must not contain network URLs")


def validate_ak3_dir(ak3_dir: Path) -> None:
    if not ak3_dir.is_dir():
        die(f"AnyKernel3 template directory missing: {ak3_dir}")
    checks = {
        ak3_dir / "LICENSE": PINNED_AK3_LICENSE_SHA256,
        ak3_dir / "META-INF/com/google/android/update-binary": PINNED_AK3_UPDATE_BINARY_SHA256,
        ak3_dir / "tools/ak3-core.sh": PINNED_AK3_AK3CORE_SHA256,
    }
    for path, expected in checks.items():
        if not path.is_file():
            die(f"pinned AnyKernel3 file missing: {path}")
        actual = sha256_file(path)
        if actual != expected:
            die(f"pinned AnyKernel3 file hash mismatch for {path}: {actual} != {expected}")
    required = [
        "META-INF/com/google/android/updater-script",
        "tools/busybox",
        "tools/fec",
        "tools/httools_static",
        "tools/lptools_static",
        "tools/magiskboot",
        "tools/magiskpolicy",
        "tools/snapshotupdater_static",
    ]
    for rel in required:
        p = ak3_dir / rel
        if not p.is_file() or p.stat().st_size == 0:
            die(f"pinned AnyKernel3 file missing or empty: {rel}")


def validate_banner_text(text: str) -> None:
    if "\x00" in text or "\r" in text:
        die("banner contains NUL or CR characters")
    lines = text.splitlines()
    if not lines:
        die("banner is empty")
    for line in BANNER_BASE_LINES:
        if line not in lines:
            die(f"banner is missing required branding line: {line}")
    for line in lines:
        if re.search(r"[`$;&|<>\\]", line):
            die(f"banner contains unsafe shell/log character: {line!r}")
    allowed_extra = [ln for ln in lines if ln not in BANNER_BASE_LINES]
    if len(allowed_extra) > 1:
        die(f"banner has unexpected extra lines: {allowed_extra}")
    if allowed_extra:
        ln = allowed_extra[0]
        if not ln.startswith("Telegram: "):
            die(f"banner has unexpected extra line: {ln!r}")
        val = ln[len("Telegram: ") :]
        if not TELEGRAM_RE.fullmatch(val):
            die(f"banner Telegram line has invalid/unsafe value: {val!r}")


def validate_version_text(text: str, expected_release: str | None = None) -> None:
    if "\x00" in text or "\r" in text:
        die("version file contains NUL or CR characters")
    lines = text.splitlines()
    if not any(ln.startswith("Kernel release: ") for ln in lines):
        die("version file missing Kernel release line")
    rel_lines = [ln for ln in lines if ln.startswith("Kernel release: ")]
    if len(rel_lines) != 1:
        die("version file must have exactly one Kernel release line")
    rel = rel_lines[0][len("Kernel release: ") :]
    if not RELEASE_RE.fullmatch(rel):
        die(f"version file has invalid kernel release: {rel}")
    if expected_release and rel != expected_release:
        die(f"version file release {rel} != expected {expected_release}")
    for required in [
        "NBKERNEL 5.10 experimental kernel",
        "Device: Xiaomi Redmi Note 10S (rosemary) / MediaTek MT6785",
        "Device boot test: NOT TESTED",
        "Hardware validation: NOT TESTED",
    ]:
        if required not in lines:
            die(f"version file missing required line: {required}")
    for line in lines:
        if re.search(r"[`$;&|<>\\]", line):
            die(f"version file contains unsafe character: {line!r}")


def _safe_zip_name(name: str) -> bool:
    if not name or name.startswith("/") or "\\" in name:
        return False
    p = PurePosixPath(name)
    if any(part in ("..", ".", "") for part in p.parts):
        return False
    return name == p.as_posix()


def validate_zip(
    zip_path: Path,
    expected_payload_sha256: str | None = None,
    expected_release: str | None = None,
) -> dict:
    if not zip_path.is_file() or zip_path.stat().st_size == 0:
        die(f"ZIP missing or empty: {zip_path}")
    try:
        zf = zipfile.ZipFile(zip_path, "r")
    except zipfile.BadZipFile as exc:
        die(f"invalid ZIP archive: {exc}")
    with zf:
        bad = zf.testzip()
        if bad is not None:
            die(f"ZIP CRC/integrity failure on entry: {bad}")
        infos = zf.infolist()
        names = [i.filename for i in infos]
        if len(names) != len(set(names)):
            die("ZIP contains duplicate entry names")
        for name in names:
            if not _safe_zip_name(name):
                die(f"ZIP contains unsafe/absolute/traversal entry name: {name!r}")
            if name.endswith("/"):
                die(f"ZIP contains unexpected directory entry: {name!r}")
        file_names = set(names)
        top_level = {n.split("/", 1)[0] for n in names}
        if top_level != ALLOWED_TOP_LEVEL:
            extra = sorted(top_level - ALLOWED_TOP_LEVEL)
            missing = sorted(ALLOWED_TOP_LEVEL - top_level)
            die(f"ZIP top-level layout mismatch (extra={extra}, missing={missing})")
        for name in names:
            low = name.lower()
            for part in FORBIDDEN_ENTRY_PARTS:
                if low == part.lower() or low.startswith(part.lower() + "/") or f"/{part.lower()}" in low:
                    die(f"ZIP contains forbidden template/demo entry: {name}")
            if name in FORBIDDEN_PAYLOAD_NAMES:
                die(f"ZIP contains unexpected/unsupported partition payload: {name}")
            if name.endswith(".ko"):
                die(f"ZIP contains unexpected kernel module: {name}")
            if re.search(r"placeholder", low):
                die(f"ZIP contains template placeholder: {name}")
        for req in [
            "LICENSE",
            "anykernel.sh",
            "nbk-preflight.sh",
            "nbk-backup.sh",
            "banner",
            "version",
            "Image.gz-dtb",
            *sorted(EXPECTED_META_INF),
            *sorted(EXPECTED_TOOLS),
        ]:
            if req not in file_names:
                die(f"ZIP is missing required file: {req}")
        meta_entries = {n for n in names if n == "META-INF" or n.startswith("META-INF/")}
        if meta_entries != EXPECTED_META_INF:
            die(f"ZIP META-INF entries mismatch: {sorted(meta_entries)}")
        tool_entries = {n for n in names if n.startswith("tools/")}
        if tool_entries != EXPECTED_TOOLS:
            die(f"ZIP tools entries mismatch: {sorted(tool_entries)}")

        license_bytes = zf.read("LICENSE")
        if sha256_bytes(license_bytes) != PINNED_AK3_LICENSE_SHA256:
            die("ZIP LICENSE does not match pinned upstream AnyKernel3 LICENSE")
        if sha256_bytes(zf.read("META-INF/com/google/android/update-binary")) != PINNED_AK3_UPDATE_BINARY_SHA256:
            die("ZIP update-binary does not match pinned upstream AnyKernel3")
        if sha256_bytes(zf.read("tools/ak3-core.sh")) != PINNED_AK3_AK3CORE_SHA256:
            die("ZIP tools/ak3-core.sh does not match pinned upstream AnyKernel3")

        anyk = zf.read("anykernel.sh").decode("utf-8")
        static_check_anykernel(anyk, "ZIP:anykernel.sh")
        preflight = zf.read("nbk-preflight.sh").decode("utf-8")
        static_check_preflight(preflight, "ZIP:nbk-preflight.sh")
        backup = zf.read("nbk-backup.sh").decode("utf-8")
        static_check_backup(backup, "ZIP:nbk-backup.sh")
        validate_banner_text(zf.read("banner").decode("utf-8"))
        validate_version_text(zf.read("version").decode("utf-8"), expected_release)

        payload = zf.read("Image.gz-dtb")
        if payload[:2] != b"\x1f\x8b":
            die("ZIP payload Image.gz-dtb is not gzip")
        payload_sha = sha256_bytes(payload)
        if expected_payload_sha256 and payload_sha != expected_payload_sha256:
            die(
                "ZIP payload checksum mismatch: "
                f"{payload_sha} != expected {expected_payload_sha256}"
            )
        with tempfile.NamedTemporaryFile(prefix="nbk-zip-payload-", suffix=".gz-dtb") as tmp:
            tmp.write(payload)
            tmp.flush()
            pinfo = parse_image(Path(tmp.name), "image-gz-dtb")
        return {
            "zip": str(zip_path),
            "zip_size": zip_path.stat().st_size,
            "zip_sha256": sha256_file(zip_path),
            "payload_sha256": payload_sha,
            "payload_size": len(payload),
            "payload_image_size": pinfo["image_size"],
            "payload_appended_dtb_count": pinfo["appended_dtb_count"],
            "entries": len(names),
        }


def copy_file_checked(src: Path, dst: Path, mode: int | None = None) -> str:
    dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(src, dst)
    if mode is not None:
        dst.chmod(mode)
    return sha256_file(dst)


def build_package(args: argparse.Namespace) -> None:
    build_dir = Path(args.build_dir).resolve()
    ak3_dir = Path(args.ak3_dir).resolve()
    overlay_dir = Path(args.overlay_dir).resolve()
    dist_dir = Path(args.dist_dir).resolve()

    if args.ak3_commit != PINNED_AK3_COMMIT:
        die(f"AnyKernel3 commit pin mismatch: {args.ak3_commit} != {PINNED_AK3_COMMIT}")
    if args.ak3_tarball_sha256 != PINNED_AK3_TARBALL_SHA256:
        die(f"AnyKernel3 tarball SHA-256 mismatch: {args.ak3_tarball_sha256} != {PINNED_AK3_TARBALL_SHA256}")
    if args.source_commit != PINNED_SOURCE_COMMIT:
        die(f"kernel source commit mismatch: {args.source_commit} != {PINNED_SOURCE_COMMIT}")
    if args.defconfig != PINNED_DEFCONFIG:
        die(f"defconfig mismatch: {args.defconfig} != {PINNED_DEFCONFIG}")
    if not RELEASE_RE.fullmatch(args.kernel_release):
        die(f"invalid --kernel-release: {args.kernel_release}")
    if not COMMIT_RE.fullmatch(args.source_commit):
        die(f"invalid --source-commit: {args.source_commit}")
    if dist_dir.exists():
        if any(dist_dir.iterdir()):
            die(f"dist directory must be clean/empty before packaging: {dist_dir}")
    else:
        dist_dir.mkdir(parents=True)

    # Validate build outputs.
    image_info = parse_image(build_dir / "Image", "image")
    image_gz_info = parse_image(build_dir / "Image.gz", "image-gz")
    payload_info = parse_image(build_dir / "Image.gz-dtb", "image-gz-dtb")
    for dtb in (build_dir / "dtbs/mt6785.dtb", build_dir / "dtbs/rosemary.dtb"):
        validate_dtb_path(dtb)
    if not (build_dir / "kernel.config").is_file() or (build_dir / "kernel.config").stat().st_size == 0:
        die(f"missing or empty kernel.config in {build_dir}")
    if not (build_dir / "build.log").is_file() or (build_dir / "build.log").stat().st_size == 0:
        die(f"missing or empty build.log in {build_dir}")
    if not args.compiler.strip():
        die("--compiler must not be empty")
    if not args.build_command.strip():
        die("--build-command must not be empty")
    if not args.build_timestamp.strip():
        die("--build-timestamp must not be empty")

    payload_sha = sha256_file(build_dir / "Image.gz-dtb")
    image_gz_sha = sha256_file(build_dir / "Image.gz")
    info(
        f"payload Image.gz-dtb sha256={payload_sha} size={payload_info['size']} "
        f"appended_dtbs={payload_info['appended_dtb_count']} decompressed={payload_info['image_size']}"
    )
    info(
        "Image.gz vs Image.gz-dtb: "
        + ("identical (no appended DTB bytes)" if payload_sha == image_gz_sha else "differ (appended DTB bytes present)")
    )

    validate_ak3_dir(ak3_dir)
    overlay_anyk = overlay_dir / "anykernel.sh"
    overlay_pre = overlay_dir / "nbk-preflight.sh"
    overlay_bak = overlay_dir / "nbk-backup.sh"
    if not overlay_anyk.is_file() or not overlay_pre.is_file() or not overlay_bak.is_file():
        die(f"overlay files missing in {overlay_dir}")
    static_check_anykernel(overlay_anyk.read_text(encoding="utf-8"), "overlay:anykernel.sh")
    static_check_preflight(overlay_pre.read_text(encoding="utf-8"), "overlay:nbk-preflight.sh")
    static_check_backup(overlay_bak.read_text(encoding="utf-8"), "overlay:nbk-backup.sh")

    banner = banner_text()
    validate_banner_text(banner)
    version = version_text(args.kernel_release, args.source_commit, args.ak3_commit, args.defconfig)
    validate_version_text(version, args.kernel_release)

    work_root = Path(args.workdir).resolve() if args.workdir else Path(tempfile.gettempdir())
    work_root.mkdir(parents=True, exist_ok=True)
    staging = Path(tempfile.mkdtemp(prefix="nbk-staging-", dir=str(work_root)))
    try:
        # Copy only required upstream files; never copy template demo payloads or README/.github.
        shutil.copytree(ak3_dir / "META-INF", staging / "META-INF", copy_function=shutil.copy2)
        shutil.copytree(ak3_dir / "tools", staging / "tools", copy_function=shutil.copy2)
        shutil.copy2(ak3_dir / "LICENSE", staging / "LICENSE")
        shutil.copy2(overlay_anyk, staging / "anykernel.sh")
        shutil.copy2(overlay_pre, staging / "nbk-preflight.sh")
        shutil.copy2(overlay_bak, staging / "nbk-backup.sh")
        (staging / "banner").write_text(banner, encoding="utf-8", newline="\n")
        (staging / "version").write_text(version, encoding="utf-8", newline="\n")
        shutil.copyfile(build_dir / "Image.gz-dtb", staging / "Image.gz-dtb")

        # Normalize permissions in staging.
        (staging / "LICENSE").chmod(0o644)
        (staging / "anykernel.sh").chmod(0o644)
        (staging / "nbk-preflight.sh").chmod(0o644)
        (staging / "nbk-backup.sh").chmod(0o644)
        (staging / "banner").chmod(0o644)
        (staging / "version").chmod(0o644)
        (staging / "Image.gz-dtb").chmod(0o644)
        for p in (staging / "META-INF").rglob("*"):
            if p.is_file():
                p.chmod(0o755 if p.name == "update-binary" else 0o644)
        for p in (staging / "tools").rglob("*"):
            if p.is_file():
                p.chmod(0o755 if p.name.endswith((".sh", "_static")) or p.name in ("busybox", "magiskboot", "magiskpolicy", "fec") else 0o644)

        staged_files = sorted(p.relative_to(staging).as_posix() for p in staging.rglob("*") if p.is_file())
        top = {n.split("/", 1)[0] for n in staged_files}
        if top != ALLOWED_TOP_LEVEL:
            die(f"staging top-level mismatch: extra={sorted(top - ALLOWED_TOP_LEVEL)} missing={sorted(ALLOWED_TOP_LEVEL - top)}")
        if {n for n in staged_files if n.startswith("META-INF/")} != EXPECTED_META_INF:
            die("staging META-INF entries mismatch")
        if {n for n in staged_files if n.startswith("tools/")} != EXPECTED_TOOLS:
            die(
                "staging tools entries mismatch: "
                f"{sorted({n for n in staged_files if n.startswith('tools/')})}"
            )

        zip_name = f"NBKERNEL-rosemary-5.10-{args.kernel_release}-recovery.zip"
        if not SAFE_FILENAME_RE.fullmatch(zip_name):
            die(f"unsafe ZIP filename computed: {zip_name}")
        zip_path = dist_dir / zip_name
        if zip_path.exists():
            die(f"refusing to overwrite existing package: {zip_path}")

        # Fixed zip timestamp derived from build timestamp keeps packaging deterministic
        ts = args.build_timestamp.strip()
        try:
            dt = _dt.datetime.fromisoformat(ts.replace("Z", "+00:00"))
        except ValueError:
            die(f"invalid --build-timestamp (expected ISO-8601): {ts}")
        if dt.year < 1980:
            die("build timestamp year must be >= 1980 for ZIP metadata")
        date_time = (dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second)

        with zipfile.ZipFile(zip_path, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
            for rel in staged_files:
                src = staging / rel
                data = src.read_bytes()
                zi = zipfile.ZipInfo(rel, date_time=date_time)
                mode = stat.S_IFREG | (src.stat().st_mode & 0o777)
                zi.external_attr = (mode & 0xFFFF) << 16
                zi.create_system = 3
                zi.compress_type = zipfile.ZIP_DEFLATED
                zf.writestr(zi, data)

        # Validate the just-created archive before publishing any artifacts.
        zsummary = validate_zip(zip_path, expected_payload_sha256=payload_sha, expected_release=args.kernel_release)
        if zsummary["zip_sha256"] == "":
            die("internal error: empty ZIP checksum")

        # Copy verified build outputs and write BUILD_INFO.
        copy_file_checked(build_dir / "Image", dist_dir / "Image", 0o644)
        copy_file_checked(build_dir / "Image.gz", dist_dir / "Image.gz", 0o644)
        copy_file_checked(build_dir / "Image.gz-dtb", dist_dir / "Image.gz-dtb", 0o644)
        copy_file_checked(build_dir / "dtbs/rosemary.dtb", dist_dir / "dtbs/rosemary.dtb", 0o644)
        copy_file_checked(build_dir / "dtbs/mt6785.dtb", dist_dir / "dtbs/mt6785.dtb", 0o644)
        copy_file_checked(build_dir / "kernel.config", dist_dir / "kernel.config", 0o644)
        if (build_dir / "System.map").is_file():
            copy_file_checked(build_dir / "System.map", dist_dir / "System.map", 0o644)
        for extra_log in [
            "build.log",
            "baseline-build.log",
            "baseline-config.log",
            "branding-config.log",
            "baseline.config",
            "baseline.kernel.release",
            "toolchain-info.txt",
            "compiler-version.txt",
            "source-info.txt",
            "kernel.version",
            "kernel.release",
            "build-timestamp.txt",
            "build-command.txt",
            "baseline-checksums.txt",
            "image-version.txt",
            "payload-comparison.txt",
            "build-output-sha256.txt",
            "env-info.txt",
            "kernelsu-fetch.log",
            "kernelsu-integrate.log",
            "config-merge.log",
            "config-validation.log",
            "kernelsu-build-evidence.txt",
            "image-layout-validation.txt",
        ]:
            if (build_dir / extra_log).is_file() and (build_dir / extra_log).stat().st_size > 0:
                copy_file_checked(build_dir / extra_log, dist_dir / extra_log, 0o644)

        zip_sha = sha256_file(zip_path)
        build_info_lines = [
            "# NBKERNEL build and package metadata",
            f"project=NBKERNEL",
            f"device=Xiaomi Redmi Note 10S (rosemary)",
            f"soc=MediaTek MT6785",
            f"maintainer=nbnadjm",
            f"source_repository={PINNED_SOURCE_REPO}",
            f"source_commit={args.source_commit}",
            f"defconfig={args.defconfig}",
            f"kernel_version={args.kernel_version}",
            f"kernel_release={args.kernel_release}",
            'localversion=CONFIG_LOCALVERSION="-NBKERNEL" (applied after clean baseline build; upstream defconfig value was "-Genesis")',
            f"toolchain={args.compiler.strip()}",
            f"cross_compile={args.cross_compile.strip()}",
            f"toolchain_details={args.toolchain_details.strip()}",
            f"build_command={args.build_command.strip()}",
            f"build_timestamp={args.build_timestamp.strip()}",
            f"package_template=osm0sis/AnyKernel3",
            f"ak3_commit={args.ak3_commit}",
            f"ak3_tarball_sha256={args.ak3_tarball_sha256}",
            f"ak3_license_sha256={PINNED_AK3_LICENSE_SHA256}",
            f"kernelsu_repository={PINNED_KSU_REPO}",
            f"kernelsu_tag={PINNED_KSU_TAG}",
            f"kernelsu_commit={PINNED_KSU_COMMIT}",
            f"kernelsu_commit_count={PINNED_KSU_COMMIT_COUNT}",
            f"kernelsu_version={PINNED_KSU_VERSION}",
            f"kernelsu_tarball_sha256={PINNED_KSU_TARBALL_SHA256}",
            f"kernelsu_license_sha256={PINNED_KSU_LICENSE_SHA256}",
            f"kernelsu_kernel_license_sha256={PINNED_KSU_KERNEL_LICENSE_SHA256}",
            f"kernelsu_manager_package={PINNED_KSU_MANAGER_PACKAGE}",
            f"payload_file=Image.gz-dtb",
            f"payload_sha256={payload_sha}",
            f"payload_size_bytes={payload_info['size']}",
            f"payload_decompressed_size_bytes={payload_info['image_size']}",
            f"payload_appended_dtb_count={payload_info['appended_dtb_count']}",
            f"payload_equals_image_gz={'yes' if payload_sha == image_gz_sha else 'no'}",
            f"image_sha256={sha256_file(build_dir / 'Image')}",
            f"image_gz_sha256={image_gz_sha}",
            f"dtb_mt6785_sha256={sha256_file(build_dir / 'dtbs/mt6785.dtb')}",
            f"dtb_rosemary_sha256={sha256_file(build_dir / 'dtbs/rosemary.dtb')}",
            f"zip_filename={zip_name}",
            f"zip_size_bytes={zip_path.stat().st_size}",
            f"zip_sha256={zip_sha}",
            "kernel_build_status=BUILD SUCCESS",
            "package_checks_status=PACKAGE CHECKS PASSED",
            "device_boot_test=NOT TESTED",
            "hardware_validation=NOT TESTED",
            "kernelsu_runtime_validation=NOT TESTED",
            "phone_flashed_or_modified=no",
        ]
        (dist_dir / "BUILD_INFO.txt").write_text("\n".join(build_info_lines) + "\n", encoding="utf-8", newline="\n")

        # SHA256SUMS covers every file in dist except itself.
        write_checksums(dist_dir, "SHA256SUMS")
        verify_checksums(dist_dir, "SHA256SUMS", allow_unlisted=False)
        # Re-validate after all generated files exist.
        validate_zip(zip_path, expected_payload_sha256=payload_sha, expected_release=args.kernel_release)
        info(f"built {zip_path} ({zip_path.stat().st_size} bytes) sha256={zip_sha}")
        info("PACKAGE CHECKS PASSED")
        print(f"ZIP_PATH={zip_path}")
        print(f"ZIP_SHA256={zip_sha}")
        print(f"PAYLOAD_SHA256={payload_sha}")
    finally:
        shutil.rmtree(staging, ignore_errors=True)


def write_checksums(directory: Path, filename: str) -> None:
    entries = []
    for p in sorted(directory.rglob("*")):
        if not p.is_file():
            continue
        rel = p.relative_to(directory).as_posix()
        if rel == filename:
            continue
        entries.append((rel, sha256_file(p)))
    if not entries:
        die(f"no files found to checksum in {directory}")
    lines = [f"{digest}  {rel}\n" for rel, digest in entries]
    (directory / filename).write_text("".join(lines), encoding="utf-8", newline="\n")


def verify_checksums(directory: Path, filename: str, allow_unlisted: bool) -> None:
    manifest = directory / filename
    if not manifest.is_file():
        die(f"checksum manifest missing: {manifest}")
    listed: dict = {}
    for lineno, raw in enumerate(manifest.read_text(encoding="utf-8").splitlines(), 1):
        if not raw.strip():
            continue
        m = re.fullmatch(r"([0-9a-f]{64})  (.+)", raw)
        if not m:
            die(f"{manifest}:{lineno}: malformed checksum line")
        digest, rel = m.group(1), m.group(2)
        if rel.startswith("/") or ".." in PurePosixPath(rel).parts:
            die(f"{manifest}:{lineno}: unsafe path {rel!r}")
        if rel in listed:
            die(f"{manifest}:{lineno}: duplicate entry {rel!r}")
        target = directory / rel
        if not target.is_file():
            die(f"checksum target missing: {rel}")
        actual = sha256_file(target)
        if actual != digest:
            die(f"checksum mismatch for {rel}: {actual} != {digest}")
        listed[rel] = digest
    if not listed:
        die(f"{manifest}: no checksum entries")
    if not allow_unlisted:
        actual_files = {
            p.relative_to(directory).as_posix()
            for p in directory.rglob("*")
            if p.is_file() and p.relative_to(directory).as_posix() != filename
        }
        unlisted = sorted(actual_files - set(listed))
        if unlisted:
            die(f"{manifest} does not cover every distributed file; unlisted: {unlisted}")
    info(f"verified {len(listed)} checksums in {manifest}")


def main() -> None:
    parser = argparse.ArgumentParser(description="NBKERNEL package builder/validator")
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_banner = sub.add_parser("banner", help="write installer banner using NBKERNEL_TELEGRAM_CHANNEL if set")
    p_banner.add_argument("--output", required=True)

    p_img = sub.add_parser("validate-image", help="validate an ARM64 Image or gzip kernel image")
    p_img.add_argument("path")
    p_img.add_argument("--kind", choices=["image", "image-gz", "image-gz-dtb"], default="image-gz-dtb")

    p_dtb = sub.add_parser("validate-dtb", help="validate a flattened device tree blob")
    p_dtb.add_argument("path")

    p_ak3 = sub.add_parser("validate-ak3", help="verify pinned upstream AnyKernel3 template files")
    p_ak3.add_argument("--ak3-dir", required=True)

    p_boot = sub.add_parser("validate-boot", help="structurally validate an Android boot v2 image (read-only)")
    p_boot.add_argument("path")

    p_cfg = sub.add_parser("validate-config", help="validate effective NBKERNEL kernel .config")
    p_cfg.add_argument("config")

    p_build = sub.add_parser("build", help="build and validate recovery ZIP + dist artifacts")
    p_build.add_argument("--build-dir", required=True)
    p_build.add_argument("--ak3-dir", required=True)
    p_build.add_argument("--overlay-dir", required=True)
    p_build.add_argument("--dist-dir", required=True)
    p_build.add_argument("--workdir", default="")
    p_build.add_argument("--source-commit", required=True)
    p_build.add_argument("--kernel-release", required=True)
    p_build.add_argument("--kernel-version", required=True)
    p_build.add_argument("--defconfig", required=True)
    p_build.add_argument("--compiler", required=True)
    p_build.add_argument("--cross-compile", required=True)
    p_build.add_argument("--toolchain-details", required=True)
    p_build.add_argument("--build-command", required=True)
    p_build.add_argument("--build-timestamp", required=True)
    p_build.add_argument("--ak3-commit", required=True)
    p_build.add_argument("--ak3-tarball-sha256", required=True)

    p_zip = sub.add_parser("validate-zip", help="validate an existing recovery ZIP")
    p_zip.add_argument("zip")
    p_zip.add_argument("--expected-payload-sha256", default="")
    p_zip.add_argument("--expected-release", default="")

    p_chk = sub.add_parser("verify-checksums", help="verify a SHA256SUMS manifest")
    p_chk.add_argument("--dir", required=True)
    p_chk.add_argument("--file", default="SHA256SUMS")
    p_chk.add_argument("--allow-unlisted", action="store_true")

    args = parser.parse_args()
    if args.cmd == "banner":
        out = Path(args.output)
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(banner_text(), encoding="utf-8", newline="\n")
    elif args.cmd == "validate-image":
        summary = parse_image(Path(args.path), args.kind)
        info(
            f"valid ARM64 image: kind={summary['kind']} size={summary['size']} "
            f"decompressed={summary['image_size']} appended_dtbs={summary['appended_dtb_count']}"
        )
    elif args.cmd == "validate-dtb":
        validate_dtb_path(Path(args.path))
        info(f"valid FDT/DTB: {args.path}")
    elif args.cmd == "validate-ak3":
        validate_ak3_dir(Path(args.ak3_dir).resolve())
        info("pinned AnyKernel3 template files verified")
    elif args.cmd == "validate-config":
        validate_kernel_config(Path(args.config))
    elif args.cmd == "validate-boot":
        bs = parse_boot_image(Path(args.path))
        info(
            "BOOT VALID: "
            + " ".join(f"{k}={bs[k]}" for k in [
                "page_size", "header_version", "kernel_size", "ramdisk_size", "dtb_size",
                "kernel_image_size", "kernel_appended_dtb_count", "header_dtb_entries", "dtbo_table",
            ])
            + f" kernel_sha256={bs['kernel_sha256']} ramdisk_sha256={bs['ramdisk_sha256']} dtb_sha256={bs['dtb_sha256']}"
        )
    elif args.cmd == "build":
        build_package(args)
    elif args.cmd == "validate-zip":
        summary = validate_zip(
            Path(args.zip),
            expected_payload_sha256=args.expected_payload_sha256 or None,
            expected_release=args.expected_release or None,
        )
        info(
            f"ZIP VALID: {summary['zip']} size={summary['zip_size']} sha256={summary['zip_sha256']} "
            f"payload_sha256={summary['payload_sha256']} entries={summary['entries']}"
        )
    elif args.cmd == "verify-checksums":
        verify_checksums(Path(args.dir).resolve(), args.file, args.allow_unlisted)
    else:
        die(f"unknown command {args.cmd}")


if __name__ == "__main__":
    main()

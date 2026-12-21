### NBKERNEL AnyKernel3 Ramdisk Mod Script
## Based on AnyKernel3 by osm0sis @ xda-developers
## Upstream pin: osm0sis/AnyKernel3 @ 41f04bdb4ee30a44e429c2c1131d5e8bb32b15f1
## Device: Xiaomi Redmi Note 10S (rosemary) / MediaTek MT6785 / Linux 5.10

### AnyKernel setup
# global properties
properties() { '
kernel.string=NBKERNEL 5.10 for rosemary (experimental; boot compatibility not established)
do.devicecheck=1
do.modules=0
do.systemless=0
do.cleanup=1
do.cleanuponabort=0
device.name1=rosemary
supported.versions=
supported.patchlevels=
supported.vendorpatchlevels=
'; } # end properties


### AnyKernel install
## boot files attributes
# No ramdisk files are shipped or modified by NBKERNEL.
boot_attributes() {
  return 0;
} # end attributes

# Boot target evidence:
# - LineageOS android_device_xiaomi_rosemary BoardConfig.mk: AB_OTA_UPDATER=true,
#   BOARD_BOOT_HEADER_VERSION=2, BOARD_KERNEL_IMAGE_NAME=Image.gz, boot partition
#   is slot-selected; fstab.mt6785 mounts /dev/block/by-name/boot with slotselect.
# - dtbo is a separate partition and is NOT touched because no dtbo payload is
#   shipped in this ZIP.
# Set SLOT_SELECT=active explicitly so AK3 always targets the current slot and
# never switches to the inactive slot during a postinstall flow.
BLOCK=/dev/block/by-name/boot;
IS_SLOT_DEVICE=1;
SLOT_SELECT=active;
RAMDISK_COMPRESSION=auto;
# Keep original boot AVB flags unchanged: never patch/disable vbmeta/AVB.
PATCH_VBMETA_FLAG=0;

# Import AnyKernel3 functions/variables and resolve BLOCK/SLOT (DO NOT REMOVE).
# ak3-core.sh runs setup_ak here; setup_ak aborts if the boot partition or slot
# cannot be resolved, before any write happens.
. tools/ak3-core.sh;

# NBKERNEL fail-closed preflight (sourced after setup_ak, before dump_boot).
. "$AKHOME/nbk-preflight.sh";
nbk_preflight;

# Select and verify a persistent backup directory before unpacking/writing.
. "$AKHOME/nbk-backup.sh";
nbk_backup_prepare;

ui_print " ";
ui_print "NBKERNEL installer (experimental)";
ui_print "WARNING: This is an experimental Linux 5.10 kernel. Compilation and package tests do NOT prove that it boots on rosemary.";
ui_print "A raw backup of the active boot image will be written to persistent storage and verified BEFORE replacement. Keep a verified matching stock boot image and a working recovery/fastboot rollback path before installing.";
ui_print "Only the active boot slot is targeted. Ramdisk contents are preserved; dtbo, vbmeta, userdata and other partitions are not modified.";
ui_print " ";

# Unpack existing boot image, preserve its ramdisk, replace only the kernel,
# and repack the boot image. No ramdisk patches are applied.
dump_boot;

# Back up the exact unpacked boot image and verify its SHA-256 before any write.
nbk_backup_create;

# Repack ramdisk unchanged and write the boot image through AK3 flash_boot.
# write_boot also calls flash_generic for dtbo/vendor_dlkm/system_dlkm, but no
# such payload files exist in this ZIP, so those partitions are left untouched.
write_boot;

ui_print " ";
ui_print "NBKERNEL kernel installation finished.";
ui_print "The device has NOT been rebooted automatically. Reboot manually only after reviewing the result.";
ui_print "Backup was stored at: ${NBK_BACKUP_ROOT:-unknown}";
ui_print "If the device does not boot, restore your verified backup or matching stock boot image for the active slot.";
## end boot install

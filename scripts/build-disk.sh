#!/usr/bin/env bash
# Build a standard Ventoy-style dual-partition MBR boot disk image for loongarch64:
#   part1 = VTOYEFI, 32MB FAT16 (start 2048), all boot files
#   part2 = data,     exFAT (start 67584), user ISO images
# Non-root, no loop device: sfdisk + mtools(offset) + mkfs.exfat operate on the image file directly.
set -euo pipefail
D="${HOME}/ventoy/diskwork"
MT="${HOME}/uloong-chroot/mtools-root/usr/bin"
EXFAT="${D}/exfat-root/usr/sbin/mkfs.exfat"
OFFICIAL="${D}/official/ventoy-1.1.19/ventoy/ventoy.disk.img"   # from official ventoy v1.1.19-linux.tar.gz
BOOTEFI="${HOME}/github-staging/ventoy-loongarch64/artifacts/BOOTLOONGARCH64.EFI"
DRV_DIR="${HOME}/ventoy/loongboot-iso/ventoy"                   # loongarch64 EFI apps
GRUBMOD="${HOME}/ventoy/buildwork/grub-dest/usr/local/lib/grub/loongarch64-efi"
VENTOY_CPIO="/tmp/ventoy.cpio"                                  # from IMG/cpio (arch-independent)
OUT="${HOME}/uloong-iso/LoongBoot-loong64-disk.img"
export PATH="$MT:$PATH"

echo "=== 1. 256MB image + MBR partition table ==="
DISK="$D/ventoy-rev.img"; rm -f "$DISK"; truncate -s 256M "$DISK"
printf '2048,65536,0x0b\n67584,456624,0x07\n' | sfdisk --no-reread "$DISK" >/dev/null 2>&1
fdisk -l "$DISK" 2>&1 | tail -3

echo "=== 2. part1 = VTOYEFI FAT16 (from official ventoy.disk.img template) ==="
cp "$OFFICIAL" "$D/p1.img"
cat >/tmp/mtrc-disk <<EOF
drive z: file="$D/p1.img" fat_bits=16
mtools_skip_check=1
EOF
export MTOOLSRC=/tmp/mtrc-disk
# drop other-arch modules/cpio to free 32MB space
for d in i386-efi x86_64-efi arm64-efi mips64el-efi; do mdel -r z:/grub/$d 2>/dev/null || true; done
for f in ventoy_x86.cpio ventoy_arm64.cpio ventoy_mips64.cpio; do mdel z:/ventoy/$f 2>/dev/null || true; done
# add loongarch64 boot + apps + drivers
mcopy -o "$BOOTEFI" z:/EFI/BOOT/BOOTLOONGARCH64.EFI
for f in iso9660_loongarch64.efi udf_loongarch64.efi ventoy_loongarch64.efi vtoyutil_loongarch64.efi; do
  mcopy -o "$DRV_DIR/$f" z:/ventoy/$f
done
mcopy -o "$VENTOY_CPIO" z:/ventoy/ventoy.cpio
mmd z:/grub/loongarch64-efi 2>/dev/null || true
for m in "$GRUBMOD"/*.mod; do mcopy -o "$m" z:/grub/loongarch64-efi/ 2>/dev/null || true; done
# LoongBoot minimal grub.cfg (prefix=/grub, search --file root)
cat >/tmp/grub.cfg-lb <<'CFG'
set timeout=10
set default=0
insmod iso9660
insmod part_msdos
insmod fat
insmod ext2
insmod search
insmod search_fs_file
insmod normal
insmod configfile
insmod linux
insmod loopback
insmod font
insmod chain
set VTOY_EFI_ARCH=loongarch64
set prefix=/grub
menuentry "LoongBoot - Ventoy menu (loongarch64)" {
    search --set=root --file /ventoy/ventoy_loongarch64.efi
    chainloader /ventoy/ventoy_loongarch64.efi
}
menuentry "Reboot" { reboot }
CFG
mcopy -o /tmp/grub.cfg-lb z:/grub/grub.cfg
mcopy -o "$D/../loongboot-iso/tree/grub/fonts/unicode.pf2" z:/grub/fonts/unicode.pf2 2>/dev/null || true
dd if="$D/p1.img" of="$DISK" bs=512 seek=2048 conv=notrunc status=none

echo "=== 3. part2 = exFAT data ==="
dd if=/dev/zero of="$D/p2.img" bs=512 count=456624 status=none
"$EXFAT" "$D/p2.img" >/dev/null 2>&1
dd if="$D/p2.img" of="$DISK" bs=512 seek=67584 conv=notrunc status=none

echo "=== 4. finalize ==="
cp "$DISK" "$OUT"
sha256sum "$OUT"
echo "DONE: dd if=$OUT of=/dev/sdX bs=4M status=progress"

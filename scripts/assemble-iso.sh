#!/usr/bin/env bash
# Assemble the LoongBoot loong64 bootable ISO from the EFI apps + GRUB modules.
set -euo pipefail
D="${HOME}/ventoy/loongboot-iso"
T="$D/tree"
XOR="${HOME}/uloong-chroot/isotools/usr/bin/xorriso"
MT="${HOME}/uloong-chroot/mtools-root/usr/bin"
GRUBMOD="${HOME}/ventoy/buildwork/grub-dest/usr/local/lib/grub/loongarch64-efi"
MKI="${HOME}/ventoy/buildwork/grub-dest/usr/local/bin/grub-mkimage"
export LD_LIBRARY_PATH="${HOME}/uloong-chroot/isotools/usr/lib64:${HOME}/uloong-chroot/isotools/usr/lib"

rm -rf "$T"; mkdir -p "$T/EFI/BOOT" "$T/ventoy" "$T/grub/loongarch64-efi"

echo "=== 1. GRUB EFI (prefix=/grub, chain module) ==="
"$MKI" -O loongarch64-efi -p /grub --directory "$GRUBMOD" -o "$D/BOOTLOONGARCH64-final.efi" \
  iso9660 fat part_gpt part_msdos ext2 normal configfile linux search search_fs_file \
  search_fs_uuid search_label loopback echo test true gfxterm font terminal datetime chain
cp "$D/BOOTLOONGARCH64-final.efi" "$T/EFI/BOOT/BOOTLOONGARCH64.EFI"

echo "=== 2. Ventoy EFI apps + loongarch64 filesystem drivers ==="
cp "$D/ventoy/iso9660_loongarch64.efi" "$D/ventoy/udf_loongarch64.efi" \
   "$D/ventoy/ventoy_loongarch64.efi" "$D/ventoy/vtoyutil_loongarch64.efi" "$T/ventoy/"

echo "=== 3. GRUB config + modules + font ==="
cp /home/username/ventoy/Ventoy-refactor-upstream-64m-loongarch/INSTALL/grub/grub.cfg "$T/grub/grub.cfg" 2>/dev/null || true
# LoongBoot-specific minimal grub.cfg for single ISO filesystem
cat > "$T/grub/grub.cfg" <<'CFG'
set timeout=10
set default=0
insmod iso9660
insmod part_gpt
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
menuentry "LoongBoot - ISO9660 driver info" {
    search --set=root --file /ventoy/iso9660_loongarch64.efi
    ls /ventoy/
}
menuentry "Reboot" { reboot }
CFG
cp "$GRUBMOD"/*.mod "$T/grub/loongarch64-efi/" 2>/dev/null
xz -dc "$T/grub/fonts/unicode.pf2" > /tmp/uf.pf2 2>/dev/null && cp /tmp/uf.pf2 "$T/grub/fonts/unicode.pf2" || true

echo "=== 4. FAT EFI boot image ==="
rm -f "$D/efiboot.img"; dd if=/dev/zero of="$D/efiboot.img" bs=1M count=8 status=none
/usr/sbin/mkfs.vfat -F 16 -s 1 -n LOONGBOOT "$D/efiboot.img" >/dev/null 2>&1
cat >/tmp/mtoolsrc-lb <<EOF
drive z: file="$D/efiboot.img" fat_bits=16
mtools_skip_check=1
EOF
export MTOOLSRC=/tmp/mtoolsrc-lb
"$MT/mmd" z:/EFI 2>/dev/null || true; "$MT/mmd" z:/EFI/BOOT 2>/dev/null || true
"$MT/mcopy" -o "$D/BOOTLOONGARCH64-final.efi" z:/EFI/BOOT/BOOTLOONGARCH64.EFI
cp "$D/efiboot.img" "$T/efiboot.img"

echo "=== 5. build ISO ==="
"$XOR" -as mkisofs -o "${HOME}/uloong-iso/LoongBoot-loong64.iso" -V LOONGBOOT -J -r \
  -eltorito-alt-boot -e efiboot.img -no-emul-boot "$T" 2>&1 | tail -2
sha256sum "${HOME}/uloong-iso/LoongBoot-loong64.iso"

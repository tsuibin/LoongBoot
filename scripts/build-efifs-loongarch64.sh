#!/usr/bin/env bash
# Build iso9660_loongarch64.efi and udf_loongarch64.efi from efifs, closing a
# gap in the community loongarch64 Ventoy port (even PR3809 lacked these).
set -euo pipefail
D="${HOME}/ventoy/efifswork"
EDK="${HOME}/ventoy/edk2work/edk2-edk2-stable202608"
S="${HOME}/beremiz-rpm/sysroot"
EFIFS_TAG=v1.13
GRUB_SHA=f10ad08fa2a02dce95774c1b5caee38254b30531
PATCH="/path/to/LoongBoot/build/patches/efifs/0001-ventoy-filesystem-drivers.patch"

mkdir -p "$D"; cd "$D"

echo "=== 1. efifs v1.13 + grub submodule ==="
[ -f efifs-v1.13.tar.gz ] || wget -c "https://codeload.github.com/pbatard/efifs/tar.gz/refs/tags/$EFIFS_TAG" -O efifs-v1.13.tar.gz
rm -rf efifs && mkdir efifs && tar xzf efifs-v1.13.tar.gz -C efifs --strip-components=1
[ -f grub.tar.gz ] || wget -c "https://gitlab.freedesktop.org/gnu-grub/grub/-/archive/$GRUB_SHA/grub-${GRUB_SHA:0:12}.tar.gz" -O grub.tar.gz
cd efifs && rm -rf grub && mkdir grub && tar xzf ../grub.tar.gz -C grub --strip-components=1

echo "=== 2. patches ==="
patch -p1 -d grub < 0001-GRUB-fixes.patch
patch -p1 < "$PATCH"

echo "=== 3. EDK2 build LOONGARCH64 ==="
ln -sfn "$D/efifs" "$EDK/EfiFsPkg"
export PATH="$S/usr/bin:$PATH" LD_LIBRARY_PATH="$S/usr/lib64" GCC_LOONGARCH64_PREFIX=""
export PACKAGES_PATH="$EDK" EDK_TOOLS_PATH="$EDK/BaseTools" WORKSPACE="$EDK"
bash set_grub_cpu.sh LOONGARCH64
set +u; . "$EDK/edksetup.sh" BaseTools >/dev/null 2>&1; set -u
for mod in Iso9660 Udf; do
  build -p EfiFsPkg/EfiFsPkg.dsc -a LOONGARCH64 -b RELEASE -t GCC \
    -m "EfiFsPkg/EfiFsPkg/$mod.inf"
done
OUT="$EDK/Build/EfiFs/RELEASE_GCC/LOONGARCH64"
cp "$OUT/iso9660.efi" "$D/iso9660_loongarch64.efi"
cp "$OUT/udf.efi" "$D/udf_loongarch64.efi"
file "$D/iso9660_loongarch64.efi" "$D/udf_loongarch64.efi"
echo "DONE: $D/iso9660_loongarch64.efi $D/udf_loongarch64.efi"

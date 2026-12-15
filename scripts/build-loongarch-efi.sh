#!/usr/bin/env bash
# Build Ventoy's loongarch64 EFI bootloader + EDK2 apps from source, natively
# on a LoongArch64 machine (verified on Loongnix Server 23.3 / loongarch64).
#
# Produces:
#   BOOTLOONGARCH64.EFI   GRUB 2.14 + ventoy.mod, loongarch64-efi
#   Ventoy.efi            EDK2 UEFI app (chainloader), loongarch64
#   VtoyUtil.efi          EDK2 UEFI app (utility), loongarch64
#
# Prereqs: dnf-downloaded userspace toolchain at $SYSROOT (see docs/BUILD-STATUS.md):
#   gcc/g++ 12.3, flex, bison, m4, autoconf/automake (+ their Perl modules),
#   nasm, iasl, libuuid-devel. grub2-mkimage 2.12 from Loongnix provides the
#   stock loongarch64-efi modules fallback.
set -e
BR="${BR:-$HOME/ventoy-loongarch-build}"
SYSROOT="${SYSROOT:-$HOME/beremiz-rpm/sysroot}"
export PATH="$SYSROOT/usr/bin:$PATH"
export LD_LIBRARY_PATH="$SYSROOT/usr/lib64${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export BISON_PKGDATADIR="$SYSROOT/usr/share/bison"
export M4="$SYSROOT/usr/bin/m4"
export PERL5LIB="$SYSROOT/usr/share/automake-1.16:$SYSROOT/usr/share/autoconf${PERL5LIB:+:$PERL5LIB}"

mkdir -p "$BR"; cd "$BR"

echo "=== 1. GRUB 2.14 + Ventoy patches -> BOOTLOONGARCH64.EFI ==="
[ -f grub-2.14.tar.xz ] || wget -q https://ftp.gnu.org/gnu/grub/grub-2.14.tar.xz
rm -rf grub-2.14; tar xf grub-2.14.tar.xz; cd grub-2.14
patch -p1 --forward --batch < "$VENTOY_SRC/build/patches/grub/0001-ventoy-grub.patch"
patch -p1 --forward --batch < "$VENTOY_SRC/build/patches/grub/0002-grub-generated-build-files.patch"
# Keep generated autotools files newer than their sources; avoid regeneration.
find . \( -name configure.ac -o -name Makefile.am -o -name '*.m4' \) -exec touch -d '2000-01-01' {} \; 2>/dev/null || true
./configure --with-platform=efi --target=loongarch64 --host=loongarch64-loongnix-linux-gnu BUILD_CC=gcc TARGET_CC=gcc
touch config.h config-util.h
AUTOCONF=true AUTOMAKE=true ACLOCAL=true AUTOHEADER=true make -j4
DEST="$BR/grub-dest"; rm -rf "$DEST"; make install DESTDIR="$DEST"
. "$VENTOY_SRC/build/grub-module-sets.sh"
MODS=$(grub_embed_mods loongarch64-efi)
"$DEST/usr/local/bin/grub-mkimage" -O loongarch64-efi -p '(,2)/grub' --compression auto \
  --directory "$DEST/usr/local/lib/grub/loongarch64-efi" -o "$BR/BOOTLOONGARCH64.EFI" $MODS
file "$BR/BOOTLOONGARCH64.EFI"
cd "$BR"

echo "=== 2. EDK2 stable202608 + Ventoy apps -> Ventoy.efi / VtoyUtil.efi ==="
[ -f edk2.tar.gz ] || wget -q -O edk2.tar.gz https://codeload.github.com/tianocore/edk2/tar.gz/refs/tags/edk2-stable202608
rm -rf edk2; mkdir edk2; tar xzf edk2.tar.gz -C edk2 --strip-components=1; cd edk2
# Fetch brotli submodule pin (for BaseTools + MdeModulePkg include)
BROTLI_SHA=$(python3 -c "import json,urllib.request;d=json.load(urllib.request.urlopen('https://api.github.com/repos/tianocore/edk2/contents/BaseTools/Source/C/BrotliCompress?ref=edk2-stable202608'));print([x['sha'] for x in d if x['name']=='brotli'][0])")
wget -q -O /tmp/brotli.tgz "https://codeload.github.com/google/brotli/tar.gz/$BROTLI_SHA"
mkdir -p BaseTools/Source/C/BrotliCompress/brotli
tar xzf /tmp/brotli.tgz -C BaseTools/Source/C/BrotliCompress/brotli --strip-components=1
cp -a BaseTools/Source/C/BrotliCompress/brotli MdeModulePkg/Library/BrotliCustomDecompressLib/brotli
# Build BaseTools C tools
make -C BaseTools/Source/C -j4
# Ventoy apps + minimal DSC (see docs/ for full file)
cp -a "$VENTOY_SRC/EDK2/edk2_mod/edk2-edk2-stable201911/MdeModulePkg/Application/Ventoy" \
      "$VENTOY_SRC/EDK2/edk2_mod/edk2-edk2-stable201911/MdeModulePkg/Application/VtoyUtil" \
      MdeModulePkg/Application/
cp "$VENTOY_SCRIPTS/VentoyMinimal.dsc" .
cp "$VENTOY_SCRIPTS/LibcCompat.c" MdeModulePkg/Application/Ventoy/
sed -i '/  Ventoy.c/a\  LibcCompat.c' MdeModulePkg/Application/Ventoy/Ventoy.inf
# MdePkg.dec references a missing MipiSysT submodule include; drop it.
sed -i '/MipiSysTLib\/mipisyst\/library\/include/d' MdePkg/MdePkg.dec
export GCC_LOONGARCH64_PREFIX="" EDK_TOOLS_PATH="$PWD/BaseTools" PACKAGES_PATH="$PWD"
set +u; . ./edksetup.sh BaseTools >/dev/null 2>&1; set -u
build -a LOONGARCH64 -t GCC -p VentoyMinimal.dsc -b RELEASE
cp Build/VentoyMinimal/RELEASE_GCC/LOONGARCH64/Ventoy.efi "$BR/Ventoy.efi"
cp Build/VentoyMinimal/RELEASE_GCC/LOONGARCH64/VtoyUtil.efi "$BR/VtoyUtil.efi"
file "$BR/Ventoy.efi" "$BR/VtoyUtil.efi"

echo "=== DONE ==="; ls -la "$BR"/*.efi

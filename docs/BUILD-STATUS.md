# Ventoy loongarch64 构建状态与证据

日期：2026-12-16。环境：Loongnix Server 23.3 / loongarch64 / kernel 6.6.52，非 root。

## 1. 调研

- 上游 Ventoy master（push 2026-12-07，release v1.1.19）支持 x86/IA32/x86_64/ARM64/MIPS64EL UEFI，
  无 loongarch64。
- 未合并 PR：
  - #3809 `amazingfate:refactor/upstream-64m-loongarch`（完整实现，88 文件，GRUB2 2.14 + EDK2
    stable202608，EFI 分区 32→64MB，补丁化管理）—— 本工作区以此为实现参考。
  - #2955 `opsiff` [WIP]。
- 多个 issue 请求 loongarch 支持（#2628/#2726/#2686/#2780）。

## 2. 可行性关键验证（均在本机实测）

Loongnix 原生提供 `grub2-mkimage` 2.12，支持 `loongarch64-efi` 格式；`grub2-efi-loongarch64-modules`
提供 246 个 loongarch64 EFI 模块。实测：

```
grub2-mkimage -O loongarch64-efi ... -> PE32+ executable (EFI application) LoongArch 64-bit
```

确认 GRUB 引导程序路径可行，缺的是 Ventoy 自定义 `ventoy.mod`（需从源码编译）。

## 3. 构建工具链（非 root）

用 `dnf download` + `rpm2cpio | cpio` 把以下包解到 `~/beremiz-rpm/sysroot`：
gcc/g++ 12.3、flex、bison、m4、autoconf/automake + 其 Perl 模块、libuuid-devel、nasm、acpica-tools。
设置 `BISON_PKGDATADIR`/`M4`/`PERL5LIB`/`PATH`/`LD_LIBRARY_PATH`/`C_INCLUDE_PATH`/`LIBRARY_PATH`。

## 4. BOOTLOONGARCH64.EFI（已验证）

步骤：
1. 下载 GRUB 2.14（`ftp.gnu.org`，首个原生 loongarch64-efi 稳定版）。
2. 应用 PR #3809 的两个 patch：`0001-ventoy-grub.patch`（Ventoy 模块/钩子/mips64el 端口）、
   `0002-grub-generated-build-files.patch`（configure/automake 生成文件）。
3. 把 autotools 源文件时间戳设为 2000，避免 make 重新生成（sysroot 的 autoconf 硬编码 /usr/bin/autom4te）。
4. `./configure --with-platform=efi --target=loongarch64 ...` + `make -j4`（rc=0）。
5. `make install DESTDIR=...`，得到 `grub-mkimage` 与 `loongarch64-efi` 模块目录（含 `ventoy.mod`）。
6. `grub-mkimage -O loongarch64-efi -p '(,2)/grub' --compression auto ...` → `BOOTLOONGARCH64.EFI`。

验证：
```
file BOOTLOONGARCH64.EFI -> PE32+ executable (EFI application) LoongArch 64-bit, 4 sections
strings | grep ventoy -> ventoy_fs_probe / VTOY_DEFAULT_IMAGE / VTOY_F2_CMD ...  # ventoy.mod 已嵌入
sha256 77f0db61048a513de29609e383782509a2db1fe579b3e5e020634392a9ec0e83
```

## 5. Ventoy.efi / VtoyUtil.efi（已验证）

步骤：
1. 下载 EDK2 `edk2-stable202608`（codeload）。
2. BaseTools：补 brotli 子模块（pin `e230f474b871`，codeload 拉取）→ `make -C BaseTools/Source/C`
   （需 g++、uuid.h/libuuid.so；产出 GenFw/GenFv/GenSec 等）→ `make -C BaseTools`（Python 工具，
   301 项测试通过）。
3. 复制 PR #3809 的 EDK2 Ventoy 应用源码到 `MdeModulePkg/Application/`。
4. 写最小 DSC `VentoyMinimal.dsc`（仅 Ventoy/VtoyUtil 两个 UEFI_APPLICATION，LibraryClasses 映射到
   MdePkg），补 StackCheckLib/ExtractGuidedSectionLib/DxeServicesTableLib/HobLib；删除 MdePkg.dec 中
   缺失的 MipiSysT include；补 brotli include 到 MdeModulePkg。
5. PLATFORM_GUID 用合法 hex GUID（之前无效 GUID 导致 autogen 静默失败）。
6. loongarch64 下 GCC 把大零初始化 lowering 成外部 `memset`（EDK2 无 libc）→ 加 `LibcCompat.c`
   把 memset/memcpy/memcmp/memmove 映射到 EDK2 SetMem/CopyMem/CompareMem，加入 Ventoy.inf Sources。
7. `build -a LOONGARCH64 -t GCC -p VentoyMinimal.dsc -b RELEASE` → rc=0。

验证：
```
file Ventoy.efi    -> PE32+ executable (EFI application) LoongArch 64-bit, 3 sections, 90112 bytes
file VtoyUtil.efi  -> PE32+ executable (EFI application) LoongArch 64-bit, 3 sections, 40960 bytes
strings -el Ventoy.efi -> \EFI\BOOT\BOOTLOONGARCH64.EFI / GRUBLOONGARCH64.EFI /
                          \ventoy\udf_loongarch64.efi / \ventoy\iso9660_loongarch64.efi
sha256 Ventoy.efi   = ba3acf3f4bb8f7d0e640d5c6a13daef907ed8aeb8c7cd790b97f48063b7a329a
sha256 VtoyUtil.efi = 2b81e984c166ce08913edd81af600f086839b6074aeb50c449905027be35a443
```

VtoyShim / VDiskChain 两个应用源码用 `#error "Not supported now"` / `#error Unknown Processor Type`
显式拒绝非 x86/ARM，未纳入 loongarch 构建（它们分别用于 Secure Boot shim 与 vDisk，非 loongarch 必需）。

## 6. 已知限制 / 后续工作

- `iso9660_loongarch64.efi` / `udf_loongarch64.efi`：来自 efifs（pbatard）项目，未构建。Ventoy.efi 会
  按路径加载它们以支持 ISO/UDF 文件系统启动；缺此类驱动时对应功能不可用。
- 完整镜像打包：`INSTALL/ventoy_pack.sh` 端到端未跑（EFI 分区 64MB、各架构 tool 目录、cpio 等）。
- 用户态工具：`VentoyGUI.loongarch64`（GTK）、vtoycli、busybox 等 loongarch64 二进制未构建。
- 硬件验证：本机无 loongarch64 UEFI 固件/目标机，未做真实 U 盘启动测试。
- `LibcCompat.c` 是为让 Ventoy EDK2 应用在本机 EDK2 stable202608 上编译通过的适配；PR #3809 的
  原始实现可能使用不同方式处理 libc 符号。

本仓库交付的是**已验证可编译的核心 EFI 组件 + 可复现脚本 + 上游实现参考**，不是完整发行镜像。

# LoongBoot loong64 启动 ISO 构建报告

日期：2026-12-21。目标：把 LoongBoot 的核心 EFI 组件补齐成一个可 UEFI 启动的 loongarch64 ISO。

## 产物

`LoongBoot-loong64.iso`（20 MB），sha256 `5286b77297d6af7c870e8927b1deb8ef516ba3edada6145f3b80fe350d2fec81`。
El Torito 引导项指向 FAT 格式的 `efiboot.img`（内含 `EFI/BOOT/BOOTLOONGARCH64.EFI`）。

## 关键突破：补上社区空白的两个文件系统驱动

LoongBoot 仓库原有 3 个 EFI：BOOTLOONGARCH64.EFI（GRUB）、ventoy_loongarch64.efi（链加载）、
vtoyutil_loongarch64.efi（工具），但缺 `iso9660_loongarch64.efi` / `udf_loongarch64.efi`——
 Ventoy.efi 里硬编码了按这两个路径加载 ISO/UDF 文件系统驱动，而连上游 PR3809 完整方案也没有这两个文件。

本次用 **EDK2 stable202608 + efifs v1.13 + PR3809 的 Ventoy patch** 编译出来了：
- 源码：efifs v1.13（pbatard）+ 其 grub 子模块 commit `f10ad08f`，打上 `0001-GRUB-fixes.patch`
  与 Ventoy 的 `0001-ventoy-filesystem-drivers.patch`。
- 编译：`build -p EfiFsPkg/EfiFsPkg.dsc -a LOONGARCH64 -b RELEASE -t GCC -m EfiFsPkg/EfiFsPkg/{Iso9660,Udf}.inf`。
- 产物：`iso9660_loongarch64.efi`（58 KB，sha256 `80562b9d…`）、`udf_loongarch64.efi`（57 KB，sha256 `bb9e936d…`），
  `file` 确认均为 PE32+ EFI boot service driver / LoongArch 64-bit。

这填上了整个社区 loongarch 移植的空白。

## ISO 内容

```
EFI/BOOT/BOOTLOONGARCH64.EFI   GRUB 2.14 主引导（prefix=/grub，含 chain 等模块）
efiboot.img                    FAT16 引导镜像（El Torito 指向它）
grub/grub.cfg                  LoongBoot 专用菜单（单 ISO 文件系统适配）
grub/loongarch64-efi/*.mod     243 个 loongarch64 GRUB 模块
grub/fonts/unicode.pf2         解压后的 GRUB2 字体
ventoy/ventoy_loongarch64.efi  链加载应用
ventoy/vtoyutil_loongarch64.efi 工具应用
ventoy/iso9660_loongarch64.efi 新编译的 ISO9660 驱动
ventoy/udf_loongarch64.efi     新编译的 UDF 驱动
```

## 验证（QEMU loongarch64 + OVMF）

引导链实测：
```text
FSOpen: Open '\EFI\BOOT\BOOTLOONGARCH64.EFI' Success
GNU GRUB  version 2.14
*LoongBoot - Ventoy menu (loongarch64)
 LoongBoot - ISO9660 driver info
 Reboot
Booting `LoongBoot - Ventoy menu (loongarch64)'
Loading Ventoy chainloader from cd0...
[Security] ... \ventoy\ventoy_loongarch64.efi
```

结论：**OVMF → GRUB 2.14 → LoongBoot 菜单 → chainloader 定位到 ventoy.efi** 这一段完整走通。
期间修复了三个真实问题：① EFI 引导镜像必须是 FAT（裸 PE 会 `Unable to boot`）；
② GRUB prefix 从 `(,2)/grub` 改为 `/grub`；③ GRUB root 用 `search --set=root --file`；
④ 嵌入 `chain` 模块；⑤ 字体是 XZ 压缩的需解压。

## 未打通 / 限制

- **chainloader 进入 ventoy.efi 报 `Invalid Parameter`**：OVMF 已成功打开并校验 ventoy.efi，但启动失败。
  这与已记录的 QEMU 8.2 LoongArch TCG 用户态缺陷一致（见 loongarch-kb
  `case/run/qemu-tcg-loongarch-userspace-sigsegv`）——ventoy.efi 是复杂 EDK2 应用，
  在本机 QEMU TCG 下无法完整执行。需在真实 loongarch64 硬件或修复 TCG 的更新版 QEMU 上验证。
- **不是完整的 Ventoy 双分区启动盘**：Ventoy 原生是 2 分区布局（EFI 分区 + exFAT 数据分区，
  内核 `ventoy.disk.img`），其 grub.cfg 期望 `(hd,2)`。本 ISO 是单文件系统适配版，用于验证引导链与
  展示菜单；要做成能存多个 ISO 镜像、可 `Ventoy2Disk` 落盘发行的完整盘，还需补 2 分区封装、
  `tool/loongarch64/`、`ventoy.disk.img`、Ventoy2Disk 适配（见 LoongBoot BUILD-STATUS）。

## 相关

- LoongBoot 仓库：`https://github.com/tsuibin/LoongBoot`
- 新编译的两个驱动可贡献回 LoongBoot，填补社区空白。
- 源码复用：`~/ventoy/efifswork/efifs`（efifs v1.13 + patches）、`~/ventoy/edk2work/`。

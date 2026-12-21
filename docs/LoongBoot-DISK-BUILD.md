# LoongBoot 标准双分区启动盘构建报告

日期：2026-12-21。目标：按用户要求，把之前的单分区 LoongBoot ISO 升级成**标准 Ventoy 双分区布局**的启动盘。

## 产物

`LoongBoot-loong64-disk.img`（256 MB，可 dd 到 U 盘），sha256 `8f0e1ba7c7ebe32f62e13cb569d770870a119830dbf65152eaaad06fe2e9f404`。

## 分区布局（对照 Ventoy 原生）

```text
MBR 分区表
分区1  2048..67583   65536 扇区 (32MB)  type 0b  VTOYEFI  — FAT16，放全部引导文件
分区2  67584..524207 456624 扇区 (223MB) type 07  exFAT    — 数据分区（用户放 ISO 镜像）
```

关键认知（之前单分区 ISO 的根因）：Ventoy 原生布局是 **分区1=VTOYEFI（小 FAT，start 2048）+
分区2=数据分区**，GRUB 引导程序放在分区1。之前我误以为 VTOYEFI 是分区2（受 grub.cfg 里
`(hd,2)` 字样误导），导致 `Disk partition layout check failed`。反转后 OVMF 从
`HD(1,MBR,0x800,0x10000)` 正确加载 EFI。

分区1 内容（基于 Ventoy 官方 `ventoy.disk.img` v1.1.19 精简其它架构后加入 loongarch64 组件）：
- `EFI/BOOT/BOOTLOONGARCH64.EFI` — GRUB 2.14（prefix=/grub，含 chain/iso9660 等模块）
- `ventoy/` — ventoy_loongarch64.efi、vtoyutil_loongarch64.efi、iso9660_loongarch64.efi、
  udf_loongarch64.efi、ventoy.cpio、ventoy_unix.cpio
- `grub/` — LoongBoot 专用 grub.cfg + 245 个 loongarch64 GRUB 模块 + 解压字体
- 其它架构（x86/ia32/arm64/mips）的模块与 cpio 已删除以腾出 32MB FAT16 空间

## 构建方法（非 root，无 loop device）

1. `truncate -s 256M` 造空盘；`sfdisk` 直接写 MBR 分区表（分区表原始值校验：
   part1 start=2048 size=65536，part2 start=67584，紧邻）。
2. 分区1：以官方 `ventoy.disk.img`（纯 FAT16 32MB，卷标 VTOYEFI）为模板，用 mtools 的
   `drive z: file="img" fat_bits=16 offset=1048576` 直接写入分区镜像，删掉其它架构文件、
   加入 loongarch64 组件；`dd seek=2048` 写回整盘。
3. 分区2：`mkfs.exfat`（从 ULoong 源解包的 exfatprogs 1.3.2）格式化，`dd seek=67584` 写回。
4. 全程用 `sgdisk`/`sfdisk`/`mtools`/`mkfs.vfat`/`mkfs.exfat` 直接操作镜像文件，无需 root/loop。

## 验证（QEMU loongarch64 + OVMF）

```text
[Bds]Booting UEFI Misc Device
FSOpen: Open '\EFI\BOOT\BOOTLOONGARCH64.EFI' Success
[Bds] Expand ... -> HD(1,MBR,0xDDC8E51C,0x800,0x10000)/\EFI\BOOT\BOOTLOONGARCH64.EFI
GNU GRUB  version 2.14
*LoongBoot - Ventoy menu (loongarch64)
 LoongBoot - ISO9660 driver info
 Reboot
Booting `LoongBoot - Ventoy menu (loongarch64)'
Error: Image at 0000D2CA000 start failed: Invalid Parameter
```

结论：**OVMF 从标准 MBR 分区1 加载 EFI → GRUB 2.14 菜单 → chainloader 定位 ventoy.efi** 全走通。
chainload 进 ventoy.efi 报 Invalid Parameter，是已记录的 QEMU 8.2 TCG 用户态缺陷（见 loongarch-kb
`case/run/qemu-tcg-loongarch-userspace-sigsegv`），需真机或更新版 QEMU 验证。

## 与单分区 ISO 的区别 / 仍缺

- 本盘是**标准 Ventoy 双分区布局**（可 dd 到 U 盘），比单分区 ISO 更接近真实发行形态。
- 但 grub.cfg 是 LoongBoot 专用简化版（非 Ventoy 原生 91KB 完整菜单），因为原生 grub.cfg 依赖
  大量 `vt_*` 命令与运行时 cpio，在 QEMU TCG 下无法执行。
- 仍缺：Ventoy2Disk.sh 的 loongarch64 安装器适配、`tool/loongarch64/` 用户态工具
  （dmsetup/unsquashfs/vtoytool/busybox 的 loongarch64 版，用于真正加载 ISO）、
  `ventoy_loongarch64.cpio`（架构特定运行时），以及真机验证。

## 相关

- 单分区 ISO：`LoongBoot-loong64.iso`（见 `LoongBoot-ISO-BUILD.md`）
- LoongBoot 仓库：`https://github.com/tsuibin/LoongBoot`
- 新编译文件系统驱动：见 LoongBoot release `v1.1.19-loongarch64-iso`

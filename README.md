# Ventoy loongarch64 支持移植

Ventoy 多启动 U 盘工具的 **loongarch64（龙架构）** 支持移植工作区。

Ventoy 上游目前支持 x86 Legacy BIOS / IA32 / x86_64 / ARM64 / MIPS64EL UEFI，**不支持 loongarch64**。
本仓库基于上游最新 master（v1.1.19 之后，2026-12-07）与社区 PR [#3809](https://github.com/ventoy/Ventoy/pull/3809)
的 loongarch 实现，在原生 loongarch64 机器（Loongnix Server 23.3）上编译并验证了核心 EFI 组件。

## 结论与已验证产物

已在 loongarch64 上**源码编译并验证**以下 EFI 组件（均为 PE32+ LoongArch 64-bit EFI 应用）：

| 文件 | 说明 | 验证 |
|---|---|---|
| `artifacts/BOOTLOONGARCH64.EFI` | GRUB 2.14 + Ventoy `ventoy.mod`，loongarch64 引导程序 | 3.3 MB；内含 VTOY_* 命令符号 |
| `artifacts/ventoy_loongarch64.efi` | EDK2 Ventoy 链式加载应用 | 内含 `\EFI\BOOT\BOOTLOONGARCH64.EFI` 等 loongarch 路径 |
| `artifacts/vtoyutil_loongarch64.efi` | EDK2 工具应用 | 40 KB |

`BOOTLOONGARCH64.EFI` 是 Ventoy 的 loongarch64 核心：用 `grub2-mkimage -O loongarch64-efi`
把 GRUB 2.14（打上 Ventoy 补丁，原生支持 loongarch64-efi）+ `ventoy.mod` 打包而成。
Ventoy 应用来自 EDK2 stable202608 + Ventoy 的 EDK2 应用源码。

sha256 见 `SHA256SUMS`。

## 目录

- `source/` — 源码与补丁
  - `Ventoy-master.tar.gz` — 上游 master 源码（未改动）
  - `Ventoy-loongarch-PR3809.tar.gz` — PR #3809 分支源码（含完整 loongarch 实现：GRUB2/EDK2 升级、
    EFI 分区 32MB→64MB、补丁化管理、install 脚本适配等）
  - `pr3809.diff` — PR #3809 相对 master 的完整 diff（约 4.4 MB）
- `scripts/` — 复现构建
  - `build-loongarch-efi.sh` — 一键构建上述 3 个 EFI 组件
  - `VentoyMinimal.dsc` — 仅构建 Ventoy/VtoyUtil 两个应用的最小 EDK2 平台描述
  - `LibcCompat.c` — loongarch64 下 libc `memset`/`memcpy` shim（EDK2 无 libc）
- `docs/BUILD-STATUS.md` — 构建过程、验证证据、已知限制与后续工作

## 关键实现要点（来自 PR #3809）

- GRUB 升级到 **2.14**（首个原生带 `loongarch64-efi` 的稳定版），Ventoy 自定义代码以 patch 方式移植
  （`build/patches/grub/`），新增 `VTOY_PLAT_LOONGARCH_UEFI` 平台常量。
- EDK2 升级到 **stable202608**（含 LoongArch64），Ventoy EDK2 应用新增 `MDE_CPU_LOONGARCH64`
  引导路径（`BOOTLOONGARCH64.EFI`、`GRUBLOONGARCH64.EFI`、loongarch filesystem drivers）。
- EFI 系统分区由 32MB 扩大到 64MB（新增架构所需）。
- 安装脚本（`Ventoy2Disk.sh` / `VentoyPlugson.sh` / `VentoyWeb.sh`）增加 `uname -m` 含 `loongarch`
  时 `TOOLDIR=loongarch64`；`ventoy_pack.sh` 架构列表加入 loongarch64。
- LinuxGUI 增加 `VentoyGUI.loongarch64`（GTK 交叉/原生编译）。

## 本机验证环境

- OS：Loongnix Server 23.3，loongarch64，内核 6.6.52
- 原生 gcc/g++ 12.3；`grub2-mkimage` 2.12（支持 `loongarch64-efi`）
- 非 root：工具链用 `dnf download` + `rpm2cpio` 解到 userspace sysroot（`~/beremiz-rpm/sysroot`）

## 状态与限制

已验证：核心 EFI 引导程序与 EDK2 应用可源码编译，产物为合法 LoongArch64 EFI，含正确 loongarch 路径。

未完成（见 `docs/BUILD-STATUS.md`）：
- `iso9660_loongarch64.efi` / `udf_loongarch64.efi`（efifs 文件系统驱动）
- 完整 Ventoy 磁盘镜像打包（`ventoy_pack.sh` 端到端）
- 真实 loongarch64 UEFI 硬件启动测试（本机无对应固件/硬件）
- LinuxGUI.loongarch64 / vtoycli 等用户态工具二进制

本仓库是**移植工作区 + 已验证核心产物**，不是开箱即用的完整 Ventoy 发行包。

致谢：loongarch 支持方案主要来自社区 PR #3809（amazingfate）与 #2955（opsiff）。

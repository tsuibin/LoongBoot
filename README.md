# LoongBoot

**LoongBoot 是面向 LoongArch64（龙架构）的社区启动工具。** 它基于 GPLv3 许可的
[Ventoy](https://github.com/ventoy/Ventoy) 项目进行开发，并沿用其开源许可（GNU GPL v3.0 或更高版本）。
**本项目与官方 Ventoy 项目无隶属或背书关系。**

LoongBoot 的目标：让 LoongArch64 设备也能像 Ventoy 在多架构上那样，用一个 U 盘直接启动多个
ISO/WIM/IMG/EFI 镜像，无需反复格式化。

---

## 为什么另起炉灶：背景

- **2021 年**，Ventoy 仅**实验性**支持老龙芯的 **MIPS64EL UEFI** 平台（见 Ventoy 源码仓库
  `BUSYBOX`/`DMSETUP`/`DOC` 等目录 2021 年前后的提交 `experimental support for loongson mips64el uefi`，
  v1.0.50 前后）。该平台属于 LoongISA/MIPS 体系，并非新一代 LoongArch64。
- **2023 年 5 月 10 日**，Ventoy 作者 longpanda 在官方论坛回应用户"是否支持 Loongarch64"时明确表示：
  **"不支持 loongarch构架，短时间内也不会支持。"**
  （来源：[Ventoy 论坛 tid=2448](https://forums.ventoy.net/showthread.php?tid=2448)，原帖与回复均为 2023-05-10。）
- 此后多年，Ventoy 主线一直未纳入 LoongArch64 架构（相关功能请求 issue 如
  [#2628](https://github.com/ventoy/Ventoy/issues/2628)、[#2726](https://github.com/ventoy/Ventoy/issues/2726)、
  [#2780](https://github.com/ventoy/Ventoy/issues/2780) 长期处于 open 状态）。
- 在**长期缺少官方支持、社区补丁持续演进**的背景下，龙芯爱好者选择另起炉灶，维护这个独立的
  LoongArch64 启动项目。

技术转折点是上游生态的成熟：GRUB 2.14（2026-01）成为首个原生带 `loongarch64-efi` 的稳定版，
EDK2 新 stable 标签也包含 LoongArch64。社区 PR [ventoy/Ventoy#3809](https://github.com/ventoy/Ventoy/pull/3809)
据此给出了完整的 loongarch 支持方案。LoongBoot 参考该方案，在本项目内独立构建与维护。

## 许可与声明

- 本项目基于 Ventoy（GPLv3+）开发，沿用 **GNU General Public License v3.0 或更高版本**；
  源码中来自 Ventoy 的部分版权归原作者所有，详见 `LICENSE` 与源码内版权头。
- **本项目与官方 Ventoy 项目（ventoy.net / longpanda）无隶属、关联或背书关系。**
  使用 "Ventoy" 名称仅为说明代码来源与技术兼容，不代表获得官方授权。
- 本项目为社区独立维护，按"现状"提供，不附带任何担保。

## 已验证产物（loongarch64）

在本机原生 loongarch64（Loongnix Server 23.3）上源码编译并验证的 EFI 组件，
均为 **PE32+ LoongArch 64-bit** EFI 应用，sha256 见 `SHA256SUMS`：

| 文件 | 说明 |
|---|---|
| `BOOTLOONGARCH64.EFI` | GRUB 2.14 + Ventoy 模块，loongarch64 核心引导程序 |
| `ventoy_loongarch64.efi` | EDK2 Ventoy 链式加载应用，内含 loongarch 引导路径 |
| `vtoyutil_loongarch64.efi` | EDK2 工具应用 |

这些文件作为 release asset 放在
[`v1.1.19-loongarch64-wip`](https://github.com/tsuibin/LoongBoot/releases/tag/v1.1.19-loongarch64-wip)（预发布）。

## 仓库内容

- `source/` — 上游 master 源码、社区 PR #3809 分支源码、完整 diff（用于追溯代码来源）
- `scripts/` — 复现构建脚本（`build-loongarch-efi.sh`、最小 EDK2 DSC、libc shim）
- `docs/BUILD-STATUS.md` — 构建过程、验证证据、已知限制与后续工作
- `artifacts/` — 已验证 EFI 产物（github 页面以 release asset 提供）
- `LICENSE` — GPLv3（沿用 Ventoy 许可）

## 状态与限制

已验证：核心 EFI 引导程序与 EDK2 应用可源码编译，产物为合法 LoongArch64 EFI，含正确 loongarch 路径。

**2026-12-21 更新**：已补齐社区空白的两个文件系统驱动 `iso9660_loongarch64.efi` /
`udf_loongarch64.efi`（用 EDK2 + efifs 编译，连上游 PR3809 都没有），并组装出可 UEFI 启动的
`LoongBoot-loong64.iso`（见 release `v1.1.19-loongarch64-iso` 与 `docs/LoongBoot-ISO-BUILD.md`）。
QEMU + OVMF 实测走通 OVMF → GRUB 2.14 菜单 → chainloader 定位 ventoy.efi。

仍未完成（见 `docs/BUILD-STATUS.md` / `docs/LoongBoot-ISO-BUILD.md`）：chainload 进入 ventoy.efi
在 QEMU 8.2 TCG 下报 Invalid Parameter（TCG 用户态缺陷，需真机/更新 QEMU）；完整 Ventoy 双分区
（EFI+exFAT）发行盘封装、LinuxGUI.loongarch64、真实硬件启动测试。

当前是**"核心 EFI 组件 + 可引导 ISO 已验证 + 上游实现参考"**的社区工作区，不是开箱即用的完整发行盘。

致谢：loongarch 支持方案主要来自社区 PR [#3809](https://github.com/ventoy/Ventoy/pull/3809)（amazingfate）
与 [#2955](https://github.com/ventoy/Ventoy/pull/2955)（opsiff）；基础项目 Ventoy 由 longpanda 发起。

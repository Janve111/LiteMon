<p align="center">
  <img src="Resources/AppIconPreview.png" width="128" height="128" alt="LiteMon Icon" />
</p>

<h1 align="center">LiteMon</h1>

<p align="center">
  <strong>极致轻量、零第三方依赖的 Apple Silicon macOS 原生菜单栏性能监控工具</strong><br/>
  Ultra-lightweight native macOS menu bar system monitor for Apple Silicon (~200 KB binary, zero dependencies, no <code>sudo</code> required).
</p>

---

## ✨ 特性 | Features

- **全核心指标覆盖（无需 `sudo` 权限）**：
  - **CPU**：总占用率、用户态 / 系统态占比、大小核（P-Core / E-Core）拓扑识别
  - **GPU**：图形核心利用率、渲染器（Renderer）/ 贴片器（Tiler）占比及实时显存占用
  - **RAM（统一内存）**：与系统「活动监视器」完全一致的物理内存算法（应用 + 联动 + 压缩），并内置**可折叠的应用物理内存占用排行榜**（自动将多进程浏览器 / IDE 的子进程合并归类）
  - **ROM（内置磁盘）**：APFS 数据卷已用 / 总容量与重要可用空间（与 macOS「系统设置 → 储存空间」一致）
  - **温度传感器**：通过 `IOHIDEventSystemClient` 直接读取 SoC / CPU 平均与峰值温度、GPU 温度、SSD (NAND) 温度及电池温度
  - **系统亮屏与耗电统计**：读取 macOS「系统设置 → 电池」的每日历史数据，显示当日亮屏时长与耗电百分比；应用启动前的记录也可查看，并显示系统数据更新时间。支持一键打开电池设置，另可查看整机实时功耗（`W`）
- **高度可定制的状态栏视图**：
  - 自由勾选状态栏要展示的指标组合（`CPU` / `GPU` / `RAM` / `ROM` / `温度` / `续航`）
  - 支持 **柱形图**、**圆环图**、**纯文字** 三种样式实时切换，可选**同时显示百分比数值**与**彩色负载变色**
  - **刘海屏防遮挡保护**：支持「单排大尺寸」与「双排紧凑」排版，触碰 MacBook Pro 刘海边缘时自动降级保护，防止图标被系统吞没
- **苹果控制中心质感 & 极致低开销**：
  - 纯 C 底层采集（Mach / IOKit / IOHID / libproc）+ 原生 `AppKit` `NSPopover` 驻留面板（修改设置不关闭菜单），不使用 SwiftUI 或 Electron
  - 编译裁剪后主程序仅 **~200 KB**；启动时一次性缓存硬件句柄；弹窗收起时不执行进程扫描与多余视图重绘；显示器休眠 / 合盖时自动暂停轮询（`0.0%` CPU）

## 💻 系统要求 | Requirements

- **硬件**：Apple Silicon Mac（M1 / M2 / M3 / M4 系列）
- **系统**：macOS 13.0 (Ventura) 或更高版本
- **编译环境**：Xcode Command Line Tools（`xcode-select --install`）

## 🚀 安装与编译 | Install & Build

### 方式一：直接下载 `.dmg` 安装包（推荐）
前往仓库右侧 [**Releases 页面**](https://github.com/Janve111/LiteMon/releases) 下载最新的 `LiteMon-macOS-arm64.dmg`，双击打开后将 `LiteMon` 拖入 `Applications`（应用程序）文件夹即可。

### 方式二：从源码一键编译
```zsh
git clone https://github.com/Janve111/LiteMon.git
cd LiteMon
chmod +x build.sh
./build.sh

# 安装到「应用程序」目录并启动（或执行 ./package_dmg.sh 生成 .dmg 安装镜像）
cp -R LiteMon.app /Applications/
open /Applications/LiteMon.app
```

> **提示（Gatekeeper 说明）**：如果直接从 Releases 下载 `.dmg` 安装（未经付费 Apple Developer ID 公证），首次打开若提示“无法验证开发者”或“已损坏”，在终端执行以下一行命令解除下载隔离属性后即可正常打开：
> ```zsh
> xattr -cr /Applications/LiteMon.app
> ```

### 亮屏与耗电统计

打开菜单栏面板，在「亮屏与耗电」卡片查看 macOS 记录的今日亮屏时长和耗电百分比；勾选「续航」可在菜单栏展示。点击卡片可打开「系统设置 → 电池」。历史由 macOS 维护，退出或重启 LiteMon 不会清空或中断系统记录。

系统历史按批次更新，卡片标注实际数据更新时间。优先查询系统电池设置使用的 PowerLog 服务；不可用时读取系统已生成的带时间戳缓存。若缓存属于过去日期，会明确标注为历史统计，菜单栏的今日指标显示 `--`；权限不足、缓存缺失或系统格式不兼容时显示「暂无系统统计」。不补算、自行累计或清零系统历史。

系统历史接口属于 macOS 私有接口，后续系统版本可能改变可用性；实时电量与功耗仍通过 IOKit 读取。

运行解析回归测试：`./Tests/run.sh`；同时读取本机系统数据：`./Tests/run.sh --system`。

## 📁 目录结构 | Project Structure

- `Sources/Bridge.h` & `Sources/Sensors.c` — C 语言底层硬件、温度与进程物理内存采集模块
- `Sources/SystemBatteryHistory.swift` — 系统电池历史查询与每日数据解析
- `Sources/main.swift` — 原生 AppKit 状态栏矢量绘制与驻留控制面板界面
- `Scripts/make_icon.swift` — 纯 CoreGraphics 矢量绘制生成多分辨率 `AppIcon.icns` 的构建脚本
- `Resources/Info.plist` & `Resources/AppIcon.icns` — 应用包配置与图标资源
- `build.sh` — 开启 `-Os` / `-Osize` 与符号裁剪的一键打包脚本

## 📄 开源协议 | License

本项目基于 [MIT License](LICENSE) 开源。

<p align="center">
  <img src="Resources/AppIconPreview.png" width="128" height="128" alt="LiteMon Icon" />
</p>

<h1 align="center">LiteMon</h1>

<p align="center">
  <strong>极致轻量、零第三方依赖的 Apple Silicon macOS 原生菜单栏性能监控工具</strong><br/>
  Ultra-lightweight native macOS menu bar system monitor for Apple Silicon (~210 KB binary, zero dependencies, no <code>sudo</code> required).
</p>

---

## ✨ 特性 | Features

- **全核心指标覆盖（无需 `sudo` 权限）**：
  - **CPU**：总占用率、用户态 / 系统态占比、大小核（P-Core / E-Core）拓扑识别
  - **GPU**：图形核心利用率、渲染器（Renderer）/ 贴片器（Tiler）占比及实时显存占用
  - **RAM（统一内存）**：与系统「活动监视器」完全一致的物理内存算法（应用 + 联动 + 压缩），并内置**可折叠的应用物理内存占用排行榜**（自动将多进程浏览器 / IDE 的子进程合并归类）
  - **ROM（内置磁盘）**：APFS 数据卷已用 / 总容量与重要可用空间（与 macOS「系统设置 → 储存空间」一致）
  - **温度传感器**：通过 `IOHIDEventSystemClient` 直接读取 SoC / CPU 平均与峰值温度、GPU 温度、SSD (NAND) 温度及电池温度
  - **亮屏时间与耗电统计**：累计应用运行期间的亮屏时长（合盖/息屏自动暂停）、亮屏期间消耗的电池百分比（优先读取 `mAh`，显示到 `0.1%`，充电不倒扣），并按采样功耗估算亮屏期间耗能（`Wh`）；传感器可用时显示整机实时功耗（`W`）；支持 **「今日统计（0 点自动清零）」** 与 **「计次统计（跨重启持久化 + 一键重置）」** 双模式切换
- **高度可定制的状态栏视图**：
  - 自由勾选状态栏要展示的指标组合（`CPU` / `GPU` / `RAM` / `ROM` / `温度` / `续航`）
  - 支持 **柱形图**、**圆环图**、**纯文字** 三种样式实时切换，可选**同时显示百分比数值**与**彩色负载变色**
  - **刘海屏防遮挡保护**：支持「单排大尺寸」与「双排紧凑」排版，触碰 MacBook Pro 刘海边缘时自动降级保护，防止图标被系统吞没
- **苹果控制中心质感 & 极致低开销**：
  - 纯 C 底层采集（Mach / IOKit / IOHID / libproc）+ 原生 `AppKit` `NSPopover` 驻留面板（修改设置不关闭菜单），不使用 SwiftUI 或 Electron
  - 编译裁剪后主程序仅 **~210 KB**；启动时一次性缓存硬件句柄；弹窗收起时不执行进程扫描与多余视图重绘；显示器休眠 / 合盖时自动暂停轮询（`0.0%` CPU）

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

打开菜单栏面板，在「亮屏与耗电」卡片点击「今日 / 计次」切换范围，点击「重置」清零当前范围；勾选「续航」可在菜单栏展示。统计仅覆盖 LiteMon 运行期间，退出后不追溯补算；息屏期间的电量变化不会计入亮屏耗电。今日统计按本机时区跨午夜清零，计次统计保存到本机，重启后继续累计。

电量消耗与耗能均为采样估算值，`0.1%` 是显示分辨率。无原始容量读数时回退到系统整数百分比；功耗传感器不可用时会提示「功耗不可用」，该时段不累计 Wh。

运行统计逻辑回归测试：`./Tests/run.sh`。

## 📁 目录结构 | Project Structure

- `Sources/Bridge.h` & `Sources/Sensors.c` — C 语言底层硬件、温度与进程物理内存采集模块
- `Sources/PowerStats.swift` — 亮屏计时、耗电估算与持久化统计
- `Sources/main.swift` — 原生 AppKit 状态栏矢量绘制与驻留控制面板界面
- `Scripts/make_icon.swift` — 纯 CoreGraphics 矢量绘制生成多分辨率 `AppIcon.icns` 的构建脚本
- `Resources/Info.plist` & `Resources/AppIcon.icns` — 应用包配置与图标资源
- `build.sh` — 开启 `-Os` / `-Osize` 与符号裁剪的一键打包脚本

## 📄 开源协议 | License

本项目基于 [MIT License](LICENSE) 开源。

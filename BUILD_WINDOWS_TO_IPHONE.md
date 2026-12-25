# Windows 开发者云端构建与 iPhone Pro 真机安装指南

因为 **ARKit + RealityKit (iOS 18 GPU ParticleEmitterComponent) + LiDAR Scene Reconstruction** 是 Apple iOS 原生框架，必须在 **macOS + Xcode 16+** 环境中编译，且 **iOS 模拟器不支持相机与 LiDAR**，必须安装到真实 iPhone（推荐配备 LiDAR 的 iPhone 12/13/14/15/16 Pro 系列，完美兼容 iOS 18~iOS 27）才能体验完整 6-DoF 拉近看细节 / 拉远看全场的桌面 AR 效果。

本工程已内置 **9 套 Blender 4.4 精修 `.usdz` 高精资产**（含厚体 3D 月岩沙盘 `lunar_diorama.usdz`、可动拆件 `mbt_x9.usdz` / `def_twr_01.usdz`、`wall_03.usdz`、`tesla_tower.usdz`、`fusion_core.usdz`、`trooper.usdz`、`vtol_hound.usdz`、`lunar_beacon.usdz`）、**`project.yml`（XcodeGen）**、**GitHub Actions `macos-15` 工作流** 与 **Codemagic 配置**。你在 Windows 电脑上可以通过以下方案零成本构建并安装到真机：

---

## 方案一：GitHub Actions 免费云编译 + Windows Sideloadly 真机签名安装（推荐，无需 Mac、无需付费开发者账号）

这是 Windows 个人开发者最快、零成本跑通真机的流程：

### 第 1 步：推送代码到 GitHub
1. 在 GitHub 上新建一个仓库（Public 仓库享有无限免费 macOS runner 分钟数；Private 仓库也有免费额度）。
2. 在 Windows 的 PowerShell / Git Bash 中进入 `TabletopSiegeAR` 目录，执行：
   ```powershell
   git init
   git add .
   git commit -m "Complete TabletopSiegeAR iOS 17 LiDAR AR game"
   git branch -M main
   git remote add origin https://github.com/<你的用户名>/TabletopSiegeAR.git
   git push -u origin main
   ```

### 第 2 步：自动触发 macOS 云编译并下载 `.ipa`
1. 打开 GitHub 仓库的 **Actions** 标签页，等待 **`iOS Cloud Build (macOS Runner)`** 下的 **`Build iOS App & Unsigned IPA`** 运行完成（约 2~4 分钟）。
2. 该任务会自动：
   - 在云端 `macos-15` 环境安装 `xcodegen`；
   - 由 `project.yml` 自动生成 `TabletopSiegeAR.xcodeproj`；
   - 使用真实 `iphoneos (arm64)` SDK 编译全部 Swift / ARKit / RealityKit 代码，检查零编译错误；
   - 打包产出 **`TabletopSiegeAR-unsigned.ipa`**。
3. 在运行结果页面底部的 **Artifacts** 区域点击下载 **`TabletopSiegeAR-unsigned-ipa`** 并解压得到 `TabletopSiegeAR-unsigned.ipa`。

### 第 3 步：在 Windows 上用 Sideloadly 签名并安装到 iPhone Pro
1. 在 Windows 安装 Apple 设备驱动（通过微软商店安装 **Apple Devices / iTunes**）以及免费自签工具 **[Sideloadly](https://sideloadly.io/)**（或 **AltStore**）。
2. 用数据线将 **iPhone Pro** 连接到 Windows 电脑，在手机弹框中选择 **「信任此电脑」**。
3. 打开 **Sideloadly**：
   - 将下载的 `TabletopSiegeAR-unsigned.ipa` 拖入 **IPA** 图标区域；
   - 在 **Apple Account** 处输入你的普通免费 Apple ID（无需 \$99 付费开发者账号）；
   - 点击 **Start**，按提示完成二次验证，等待约 20 秒即可自动完成签名与真机安装。

### 第 4 步：在 iPhone Pro 上开启开发者模式与信任证书（首次必做）
1. **开启开发者模式**（iOS 16+ 必需）：打开 iPhone **设置 → 隐私与安全性 → 开发者模式**，打开开关并按提示重启手机。
2. **信任个人开发者证书**：打开 **设置 → 通用 → VPN 与设备管理**，找到你的 Apple ID 开发者应用条目，点击 **「信任」**。
3. 返回主屏幕启动 **TabletopSiegeAR**，允许相机权限即可开始 LiDAR 桌面扫描与攻防对战！

> **提示**：免费 Apple ID 自签应用有效期为 **7 天**，到期后重新用 Sideloadly 安装一次（或开启 Sideloadly Wi-Fi 自动续签）即可，不会丢失数据。
> **国内免 VPN 说明**：本原生 iOS App 一旦安装进 iPhone，即 **100% 本地离线运行**（连飞行模式都能玩），打开和游玩全程 **不需要任何 VPN**。如果还希望彻底告别 7 天续签，推荐使用苹果个人开发者账号（¥688/年）通过 **TestFlight**（苹果国内直连，免 VPN，单版 90 天有效）或 **Ad-Hoc 证书**（1 年有效）安装。

---

## 方案二：使用 Codemagic 云端构建（网页可视化操作）

如果你习惯使用专业移动 CI 平台（Codemagic 免费计划每月提供 500 分钟 `mac_mini_m2` 构建时长）：

1. 登录 [Codemagic](https://codemagic.io/) 并关联你的 GitHub 仓库。
2. Codemagic 会自动识别根目录下的 `codemagic.yaml`：
   - **无付费开发者账号**：选择 **`TabletopSiegeAR Unsigned IPA (Windows Sideload)`** 工作流点击 **Start new build**，构建完成后下载 `.ipa` 并按方案一第 3~4 步用 Sideloadly 安装。
   - **有 \$99 Apple Developer 账号**：在 Codemagic Team Settings 中绑定 App Store Connect API Key（命名为 `codemagic_asc_key`），并把 `codemagic.yaml` 中的 `bundle_identifier` 改为你自己的唯一 ID，运行 **`TabletopSiegeAR Signed Ad-Hoc / TestFlight`** 即可产出已签名 `.ipa`（支持二维码直接安装或分发至 TestFlight）。

---

## 方案三：有本地 macOS + Xcode 15+ 时的极速运行步骤

如果你后续借用或切换到 Mac 电脑：

```bash
# 1. 安装 XcodeGen（如尚未安装）
brew install xcodegen

# 2. 在 TabletopSiegeAR 根目录一键生成完整 Xcode 工程
xcodegen generate

# 3. 打开生成的工程
open TabletopSiegeAR.xcodeproj
```

1. 在 Xcode 左侧选择 **`TabletopSiegeAR`** 工程 → **`TabletopSiegeAR`** Target → **Signing & Capabilities**。
2. 勾选 **Automatically manage signing**，选择你的 **Team**（免费 Personal Team 即可），并将 **Bundle Identifier** 改为你自己的唯一名称（例如 `com.yourname.TabletopSiegeAR`）。
3. 连接 **iPhone Pro** 真机并在顶部设备栏选中它，按 **`⌘R`** 即可直接编译运行并实时查看 Xcode 控制台调试日志。

---

## 真机测试与排障速查

| 现象 | 原因与解决方法 |
| --- | --- |
| 桌面一直扫描不到网格 / 准星未变绿 | 确保室内光线充足；桌面尽量避免纯白反光玻璃，可放一张纸、键盘或杯垫增加纹理；手机距桌面保持 **40~90cm** 缓慢横移。 |
| 非 Pro 机型提示无 LiDAR | 正常现象！代码已自动降级为 `ARKit` 水平面检测 + 不可见静态安全碰撞底板，仍可完整放置建筑与攻防模拟（仅缺少真实桌面异形物体如水杯的 LiDAR 网格遮挡）。 |
| 想在水平桌面上演示「倾斜桌面反重力 PID」 | 点击底部工具栏 **「调参」**，拉高底部的 **「虚拟桌面倾斜测试 (0°~20°)」**，然后切换 **「反重力稳态」** 开关，可立刻对比建筑倾倒滑移与 PID 竖直悬浮扶正效果。 |
| GitHub Actions 报签名错误 | 默认 push 触发的 `build-unsigned-ipa` 无需任何证书；仅手动勾选 `build_signed=true` 时才需要配置 5 个 `APPLE_*` Secrets。 |

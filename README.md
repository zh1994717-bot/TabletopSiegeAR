# TabletopSiegeAR v4.1 — iOS 18+（兼容 iOS 26/27）原生 LiDAR 桌面 AR 双人攻防战

这是一个基于 **SwiftUI + ARKit + RealityKit + LiDAR Scene Reconstruction + MultipeerConnectivity** 的 iPhone 桌面 AR 双人攻防实战工程（最低目标 **iOS 18.0+**，原生满血支持最新 **iOS 26 / iOS 27**，推荐配备 LiDAR 扫描仪的 iPhone Pro / iPad Pro 设备）。

本工程已完整实现：**LiDAR 桌面扫描与防穿透锚定、7 套概念图级未来军工单位与建筑（内置 `.usdz` 真 3D 模型自动替换槽）、硬核实弹物理特效（侧抛黄铜弹壳弹跳、炮口空气压力冲击环、特斯拉高压分支闪电链、偏心碰撞力矩、全向碎块物理碰撞与二次气浪掀飞）、免 VPN 双人近场共享真实桌面联机对战（自由选择/一键互换攻防阵营）**，以及面向 Windows 开发者的云端 macOS 自动编译工作流。

---

## 核心特性一览

1. **LiDAR 桌面扫描与精准锚定（`ARSessionManager.swift`）**
   - 自动检测 `meshWithClassification` → `mesh` → 水平平面检测三级降级，并开启 `.occlusion`、`.physics`、`.receivesLighting` 及深度人像/手部遮挡。
   - 扫描模式内置实时 **3D 桌面贴合准星**、**桌面真实倾角探测（°）** 与追踪质量提示，支持多级射线检测（精确平面 → LiDAR 表面 → 数学平面求交）以及锚点重校准时无缝迁移已有建筑。
   - 锁定桌面后自动安装 **战术边界框** 与 **不可见静态安全防穿透底板**，确保在 LiDAR 网格缝隙或非 Pro 设备上建筑、炮弹与碎块绝不掉穿桌面。
2. **全套未来科幻军工单位 + 强物理碰撞与实弹特效（`BuildingFactory.swift` & `CombatManager.swift` v4.1）**
   - **防守方 4 类重装防御设施**：**DEF-01 重机炮塔**（液压锚脚 + 弹链柱身 + 双联长管重机炮，开火时**侧抛旋转金黄弹壳弹跳桌面 + 炮口空气压力冲击环**）、**03号 双层堡垒城墙**（5 根斜坡扶壁肋柱 + 顶层栈道 + 冰蓝能量护盾胸墙 + 微型哨戒机枪）、**特斯拉高压电弧塔（TESLA）**（铜绕感应线圈 + 6 根放电针，周期释放**立体分支链式闪电**劈击敌军并触发蓝紫闪光与焊花）、**CORE 聚变指挥核心**（三层逆向陀螺约束环 + 脉冲核）。
   - **进攻方 3 类精锐兵种 + 高爆炮击**：**重装电磁突击兵 ×2**（琥珀金面罩全盔 + 发光电磁突击步枪）、**MBT-X9 电磁主战坦克**（5 对青光负重轮 + 发光履带 + 分叉电磁轨道主炮 + 炮口冲击环）、**VTOL-07 猎犬倾转炮艇**（四发倾转涵道涡扇 + 蓝白圆锥喷焰 + 翼下火箭巢/6 枚 AGM 导弹 + 机头加特林扫射并从**机腹抛落旋转弹壳雨**）。
   - **硬核物理与电影级爆炸**：动态点光源（`PointLightComponent`）闪爆 + 翻腾火球 + 焦黑烟柱 + 焦黑弹坑 + 偏心碰撞力矩（`applyImpulse(_:at:relativeTo:)`）+ 碎块↔碎块/建筑/LiDAR 桌面全向弹性碰撞 + 二次气浪掀飞碎石。
   - **`.usdz` 真 3D 模型即插即用槽**：工程内置 `BuildingFactory.loadCustomUSDZ(...)`，只需将图片转 3D 产出的 `mbt_x9.usdz`、`trooper.usdz`、`vtol_hound.usdz`、`def_twr_01.usdz`、`wall_03.usdz`、`tesla_tower.usdz`、`fusion_core.usdz` 拖入 Xcode 工程目录，即可自动加载替换网格并保留全部物理碰撞与特效！
3. **双人联机与自由攻防选边（`MultiplayerManager.swift` + Web AR `BattleRoom`）**
   - **原生 iOS 免 VPN 近场共享桌面**：基于 Apple `MultipeerConnectivity`（Wi-Fi Direct / 蓝牙直连，零服务器、零 VPN），支持 4 位房间号创建、附近房间自动发现、系统 `ShareLink` 转发邀请、**自由选择进攻方/防守方或随时一键互换阵营**、战时防守方应急增援建造，以及 **`ARWorldMap` 真实桌面坐标共享对齐**。
   - **Web AR 在线房间联机**：基于 Cloudflare Durable Objects（`BattleRoom` WebSocket）支持一键生成 `?room=XXXX` 分享链接跨手机实时联机。
3. **可调节反重力 PID 补偿算法（`AntiGravityHelper.swift`）**
   - **倾斜桌面竖直悬浮稳态**：采用 **转动惯量归一化 PID（P + 抗饱和 I + D）** 姿态扶正力矩 + **悬浮净空高度闭环控制器** + **真实倾角切向防滑阻尼**，既避免微缩刚体高频抖动，又能在桌面轻微倾斜时让建筑竖直悬浮稳定。
   - **低重力 / 悬浮弧线弹道**：按升力系数动态求解炮弹初速度并实时渲染抛物线预览点。
   - **楼体碎裂漂浮缓落**：脱落楼板与坍塌碎块受高浮力、向下空气阻尼及慢旋阻尼作用，呈现失重飘落效果。
   - **HUD 反重力调参面板**：提供 **地球重力 / 低重力稳态 / 悬浮漂浮** 三档预设及全参数滑块，并内置 **虚拟桌面倾斜测试（0°~20°）** 便于在水平桌上直观验证 PID 效果。
4. **Windows 云端构建衔接（`project.yml` / `.github/workflows/ios-build.yml` / `codemagic.yaml`）**
   - 完整配置 XcodeGen 与云端 macOS CI，详细安装流程请参阅 [BUILD_WINDOWS_TO_IPHONE.md](BUILD_WINDOWS_TO_IPHONE.md)。

---

## 目录结构

```text
TabletopSiegeAR/
├── TabletopSiegeARApp.swift        # App 入口与 AR 屏幕常亮管理
├── GameState.swift                 # 全局游戏状态、建筑定义、对局胜负阶段与事件总线
├── HapticManager.swift             # 手机端建造、开火、爆炸与结算触觉反馈
├── ARSessionManager.swift          # LiDAR 场景重建、实时扫描准星、桌面锚定与安全碰撞底板
├── AntiGravityHelper.swift         # 惯量归一化 PID 竖直悬浮、倾斜防滑、低重力弹道与碎屑缓落
├── BuildingFactory.swift           # 4 类模块化 3D 建筑、iOS 17 安全士兵模型、3D 血条与坍塌碎块
├── CombatManager.swift             # 炮塔 AI、士兵寻路、抛物线预览、碰撞溅射、胜负判定与再战蓝图
├── ARViewContainer.swift           # SwiftUI <-> RealityKit ARView 桥接与全屏手势协调器
├── ContentView.swift               # 顶部遥测栏、准星层、反重力调参抽屉、底部拇指控制坞与结算弹窗
├── Info.plist                      # 相机权限、ARKit 能力与全屏 LaunchScreen 配置
├── Assets.xcassets/                # AppIcon 与 AccentColor 资产目录
├── project.yml                     # XcodeGen 工程描述（一键生成 .xcodeproj）
├── codemagic.yaml                  # Codemagic 云端 macOS 构建配置（未签名 + 自动签名）
├── .github/workflows/ios-build.yml # GitHub Actions macOS-15 云端编译与 IPA 导出工作流
├── .gitignore                      # Xcode / 构建产物忽略规则
├── BUILD_WINDOWS_TO_IPHONE.md      # Windows 开发者云构建 + Sideloadly 真机安装分步手册
└── README.md                       # 本说明文档
```

---

## 玩法操作速览

1. **扫描桌面**：启动 App 后将镜头对准真实桌面缓慢扫动；待 3D 准星贴合桌面并变绿后，点击 **「锁定桌面锚点」**（或直接轻点桌面）。
2. **防御建造**：切换至 **「防御建造」**，选择 `防御炮塔 / 掩体城墙 / 哨戒高楼 / 指挥核心` 轻点桌面布置，或直接点击 **「一键预设阵地」** 秒建 8 座标准堡垒。
3. **进攻模拟**：点击 **「开战」** 进入进攻模式；可点击 **「派兵 ×3」** 发动地面突击，也可直接 **轻点屏幕任意建筑** 或点击 **「发射炮弹」** 沿悬浮弧线轰炸阵地。
4. **反重力调参**：随时点击底栏 **「反重力」** 开关或 **「调参」** 面板，切换重力预设、微调 PID 与悬浮高度，体验倾斜稳态与建筑碎块失重缓落。
5. **胜负与重开**：摧毁全部指挥核心（或全部建筑）即判定进攻方胜利；守满倒计时或耗尽进攻兵力弹药即判定防守方胜利；结算弹窗支持 **「原阵地再战」** 或 **「清空重建」**。

---

## 手机端体验与安装方式（国内免 VPN 运行方案）

### 首选路线：iOS 原生 LiDAR 真机版（100% 本地离线，完全免 VPN，真激光雷达 + 真 6DoF）
安装到 iPhone 后所有 3D 渲染、物理计算、LiDAR 扫描全部在手机本地运行，**即使开飞行模式也无需任何网络或 VPN**。
- **长期省心（免 7 天续签 + 国内免 VPN）**：开通苹果官方开发者账号（¥688/年）后通过 **TestFlight**（每版 90 天免续签，苹果国内直连，无需 VPN）或 **Ad-Hoc**（1 年免续签）安装。
- **零成本真机安装**：推送本工程至 GitHub → Actions 自动编译产出 `TabletopSiegeAR-unsigned.ipa` → Windows 用 **Sideloadly + 免费 Apple ID** 安装（打开 Wi-Fi 自动续签后日常无需插线）；详见 **[BUILD_WINDOWS_TO_IPHONE.md](BUILD_WINDOWS_TO_IPHONE.md)**。
- **有 Mac 快速运行**：执行 `brew install xcodegen && xcodegen generate && open TabletopSiegeAR.xcodeproj`，选中 Personal Team 与真机后按 `⌘R` 运行。

### 备选路线：轻量 Web AR 网页版（用于快速预览效果）
- **当前在线预览地址**：`https://tabletop-siege-ar.zh1994717.workers.dev`（Cloudflare `workers.dev` 域名在国内部分网络下需要科学上网；已加入国内 BootCDN 作为 Three.js 备源）。
- **网页版国内免 VPN 方案**：可将 `web-ar/` 内的静态文件（`index.html`、`app.js`、`manifest.webmanifest`、`icon.svg`）直接托管到国内免翻墙静态托管平台（如 **腾讯云 EdgeOne Pages / 阿里云 ESA Pages / 任意自有备案域名绑定**），即可在微信/Safari 内免 VPN 裸连打开并「添加到主屏幕」。

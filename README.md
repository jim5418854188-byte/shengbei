# 圣杯（ShengBei）— 用 AirPods 动作驱动的虚拟掷筊 iOS 应用

原生 iOS（Swift 5 / SwiftUI / CoreMotion，iOS 18+，仅公开 API）工程：用**一只** AirPods（或 iPhone 自身、或按钮模拟）的翻转动作，连续驱动**两只屏幕里的虚拟筊杯**；两只虚拟杯都落定后在同一张弹窗里揭晓结果：

**界面是弹窗式的**：模糊背景上只有一张白色圆角卡片（对照抖音原片的苹果风格弹窗）——「圣杯」、一对对称摆放的深棕木月牙筊杯、下方两个绿色圆环小标、蓝色胶囊按钮「现在开始」。连接检查、校准、两次掷杯、结果全部在这张卡片里切换，没有一屏一屏的 App 页面；历史记录与设置以弹出面板打开。

| 两杯朝向 | 结果 | 判词 |
| --- | --- | --- |
| 一平一凸 | 圣杯（圣筊） | 同意，可以继续考虑。 |
| 两平 | 笑杯（笑筊） | 暂时没有明确答复，可以再想清楚问题。 |
| 两凸 | 阴杯（阴筊） | 暂不建议，可以先观察或重新考虑。 |

> 这是**娱乐 / 民俗体验**应用。屏幕上的筊杯是由动作数据驱动的虚拟动画，**结果不代表真实物理落地朝向**，也不构成任何决策建议。应用不联网、不登录、不申请麦克风权限、不录音、不做声学回声识别。

---

## 1. 先说清楚：这个环境里完成了什么、没完成什么

- 本工程的源码、`Info.plist`、Xcode 工程（`ShengBei.xcodeproj`，含 App target 与单元测试 target）、GitHub Actions 工作流和本 README 都已经写好。
- **当前开发环境是 Windows，没有 Xcode，也没有 Swift 编译器，无法连接 iPhone**：因此 **没有在真机上编译、运行或验证过**，下方"真机验证清单"里的每一项都仍需你在 Mac + iPhone 上实测。
- 工程文件（`project.pbxproj`）由 `tools/make_xcodeproj.js` 生成（Xcode 16 的同步文件夹格式，`objectVersion = 77`），已做结构性校验，但仍建议首次用 Xcode 16 打开后先 Build 一次确认。

---

## 2. 运行环境与安装

| 项目 | 要求 |
| --- | --- |
| 设备 | iPhone 16 Pro（或任意 iOS 18+ iPhone，竖屏） |
| 耳机 | AirPods 4 等支持头部追踪 / 运动数据的型号（AirPods 3 / 4 / 4 ANC / Pro / Max）。AirPods 1 / 2 不支持 `CMHeadphoneMotionManager`，请用 iPhone 陀螺仪或按钮模拟 |
| 开发工具 | macOS + **Xcode 16 或更新**（因为使用了 Xcode 16 的文件夹同步工程格式与 iOS 18 SDK） |
| 系统 | iOS 18.0+ |

### 在 Mac 上打开、签名、安装

1. 打开 `ShengBei.xcodeproj`。
2. 选中 `ShengBei` target → Signing & Capabilities：勾选 *Automatically manage signing*，选择你的 Team（免费 Apple ID 也可以），必要时把 Bundle Identifier `com.example.shengbei` 改成你自己的唯一 ID（测试 target 的 `com.example.shengbei.tests` 同步改）。
3. 用数据线连接 iPhone，在 iPhone 上打开「开发者模式」（设置 → 隐私与安全性 → 开发者模式），并在 Xcode 中选择这台 iPhone 作为运行目标。
4. 点击 Run。首次安装后如提示"未受信任的开发者"，到 设置 → 通用 → VPN 与设备管理 信任你的 Apple ID 证书。

### 没有 Mac 时：免费云编译 + Windows 侧载（主路径）

编译必须在 macOS 上完成，但可以借 GitHub 免费的 **macOS runner**，你的 Windows 只负责签名安装。工作区根目录已备好 `ShengBei-source.zip`：包含 `ShengBei/`、`ShengBei.xcodeproj/`、`Config/`、`Resources/jiaobei.glb`、`ShengBeiTests/`、`.github/workflows/build.yml`，**解压后的那个文件夹就是仓库根目录**。

1. 登录 GitHub → **新建 Public 仓库**（私有仓库的 macOS runner 按 10 倍扣免费分钟数，容易不够用；源码不含任何密钥）→ 把解压后的**全部文件**推上去，分支名 `main`。注意 `.github` 是隐藏目录，网页拖拽容易漏掉，建议用 GitHub Desktop 或 `git push`。推送到 `main` 会**自动触发**云编译，不必手动点 Run workflow。
2. 仓库 → Actions → **Build iOS (unsigned IPA)** → Run workflow（`macos-15` runner）。几分钟后在 Artifacts 下载 `ShengBei-unsigned-ipa`（内含未签名 `ShengBei-unsigned.ipa`）和 `ShengBei-build-log`（编译失败时看日志）。
3. Windows 装 **Sideloadly**（先装 Apple 官方 iTunes 版，不是微软商店版）或 AltStore + AltServer：
   - 数据线连 iPhone 并解锁 → Sideloadly 里点 IPA 图标选中 `ShengBei-unsigned.ipa`、Device 下拉选自己的 iPhone、填 Apple ID（免费账号即可，建议用小号）→ Start，按提示输密码 / 双重认证验证码（或到 appleid.apple.com 生成 App 专用密码填进密码框）。
   - 首次连接 iPhone 会弹「信任此电脑」，点信任并输入锁屏密码。
   - **iOS 16+ 先开启开发者模式**：设置 → 隐私与安全性 → 开发者模式 → 打开并重启（没有这一项可跳过）。
   - 装好后 iPhone 上 设置 → 通用 → VPN 与设备管理 → 「开发者 App」下点自己的 Apple ID → 信任。
   - 若报 `Apple Mobile Device Service` 相关错误，多半是装了微软商店版 iTunes，改装 Apple 官方安装包后重启 Sideloadly。
4. 打开「圣杯」就能用：**App 运行不需要电脑、不需要同一 Wi-Fi、不需要网页**。免费账号签名 7 天有效，过期连一次电脑用 Sideloadly 重签；付费账号或 TestFlight 可长期分发。

把同一个 zip 发给有 Mac 的朋友代编译也行，他打开 `ShengBei.xcodeproj` 直接 Run 即可。**云编译已实测通过**：2026-12-17 在 `jim5418854188-byte/shengbei` 的 Actions `macos-15` runner 上 `xcodebuild` 编译成功并产出 `ShengBei-unsigned.ipa`（约 1.5 MB，内含 `ShengBei.app` 可执行文件、`Info.plist` 与 `jiaobei.glb`），本地也已下载一份 `ShengBei-unsigned.ipa`。首次编译曾报 5 个 Swift 错误（`CupProjection.swift` 缺 `import SwiftUI`、`RootView.swift` 对只读环境值调用 `.environment`），已修复。**Windows 侧载安装仍需你本人完成**（无 Apple 签名 / 无数据线）。

### 单元测试

`ShengBeiTests/` 下有四个测试文件：

- `DivinationRulesTests`：校验三种结果规则、纯函数调用与"模拟结果必须标注模拟"。
- `TossMotionAnalyzerTests`：用合成采样驱动动作分析器（完整翻转 → 凸面、幅度不足 → 丢弃、左右耳方向符号、校准累加器）。
- `CupMeshBuilderTests`：网格拆分与外扩描边。
- `CupModelLoaderTests`：GLB 资源加载回退。

在 Xcode 里 Product → Test（⌘U）运行。测试不依赖真机传感器。

### 在电脑上直接看界面（HTML 预览，无需 Xcode）

用电脑浏览器打开 `preview/index.html`。它是**弹窗式**界面：右侧手机里只有一张**占屏幕下半部**的白色圆角卡片，浮在模糊壁纸上——和 iOS 的 AirPods 连接弹窗一样；左侧控制台只用于演示（App 里没有这一栏）。

**主图是一对真实质感的月牙筊杯**：加载 `Resources/jiaobei.glb`（`tools/build_cup_model.js` 程序化建模，192×112 细分，带 UV、AO 顶点色、木纹 / 粗糙度 / 法线贴图和清漆层）。网格按 UV 拆成**平面**与**凸面**两份材质：平面是哑光、木纹清晰的切面（中央还有一道浅刻槽），凸面是更深更润、带一道柔和高光的弧形背；默认深棕木，可切朱红漆 / 灰白 / 白瓷。**平面朝上 = 平面，凸面朝上 = 凸面**，圣杯一平一凸、笑杯两平、阴杯两凸。两只杯子**竖向、同向平行、等距、同一基线**，整整齐齐地放大到占满图区（`?mirror=1` 可切回弧口相对的镜像版），下方两个绿色圆环标出第一杯 / 第二杯，落定后显示「平 / 凸」。

两只筊杯是**完全独立的个体**：每只各自抛起、在空中翻两圈再落定（时长 / 圈数 / 错峰都不同，互不牵连）；**静止时用手指拖动任意一只可单独旋转它**——左右拖翻正反面、上下拖轻微摆动，**松手后弹簧-阻尼回弹到固定姿态**。下方是**真实投影阴影**（PCF 软阴影）+ 每只一张柔和接触贴片，腾空时阴影变淡变大。造型来自 GLB，舞台由 `tools/jiaobei_stage.js` 渲染、`tools/inject_stage.js` 注入预览；`?pose=间距,前后,角度`、`?mirror=1`（弧口相对）、`?face=0`（切回横躺）、`?stack=1`（一上一下对比）、`?el=俯角`、`?fill=取景` 可临时调构图。预览只用本地 `preview/vendor/three.min.js` + `GLTFLoader.js` + `preview/models/jiaobei.glb.js`（离线，不联网）；浏览器不支持 WebGL 时提示无法预览 3D。

弹窗按 **iOS AirPods 连接弹窗**的样子做：卡片只占半屏、从底部升起、标题突出、主图留白。掷杯可以**甩动耳机（鼠标拖一下或触摸甩一下）触发**，手机上也能摇一摇；左侧控制台按钮只是演示兜底。注意区分两种手势：**快速甩动 = 掷杯，慢速拖动 = 旋转单只筊杯（松手回弹）**。原生 App 里对应位置是 `CMHeadphoneMotionManager` 读取的真实 AirPods 运动数据。

- 卡片第一屏：圣杯 / 两只对称的筊杯 / 问题输入 / 输入方式 / 现在开始。
- 点「现在开始」→ 卡片切换为「正在连接」→ 首次自动进入「校准」（先出现"检测到移动"，再静止 1.2 秒采集到 100%）→「保存并开始」→ 掷杯。
- 掷杯阶段左侧有预览专用按钮：**翻转一次**（落点可选随机 / 平面 / 凸面）、**自动一整轮**、**模拟中断**；切到「按钮模拟」后直接点卡片里的「模拟掷一次」。
- 两次落定后卡片切换为结果（圣杯 / 笑杯 / 阴杯、来源标注、所问之事），可「再掷一次」或「返回首页」。
- 左侧还可切换深色外观、减少动画，以及模拟设备检查的失败状态（无数据 / 权限被拒 / 不支持）来预览降级界面。
- 预览里的文案、配色、状态流转都对照 `ShengBei/` 的 SwiftUI 源码，但它是 **HTML 还原，不是原生 App，也不是真机截图**；传感器数值与翻转角度是演示值，不能替代下面的真机验证清单。

### 装到 iPhone 上用（这才是实现方式，不需要电脑同网、不需要网页）

网页预览只是**看效果的工具**，不是产品形态：浏览器没有任何 API 能读 AirPods 的运动传感器（`CMHeadphoneMotionManager` 是 iOS 原生框架），所以预览里的「AirPods 动作」「iPhone 陀螺仪」只是界面演示，投掷靠触摸甩动和 `devicemotion` 粗略阈值模拟。**真实传感器链路全部在 `ShengBei/` 的 Swift 工程里**：

- `Services/HeadphoneMotionService.swift`：`CMHeadphoneMotionManager.startDeviceMotionUpdates(to:)` 读真实耳机帧 → `MotionSample`，含连接/断开 delegate、6 秒真数据探测（不靠型号名）、权限处理。
- `Services/PhoneMotionService.swift`：`CMMotionManager.startDeviceMotionUpdates(using: .xArbitraryZVertical)` 读 iPhone 陀螺仪，与耳机路径共用同一套分析器。
- `Services/TossMotionAnalyzer.swift`：校准基准、翻转轴、翻转积分、停稳检测、结果判定的状态机（462 行）。
- `ViewModels/ThrowFlowViewModel.swift`：`onSample → analyzer.process → 落定 → 连续两掷 → 结果`，`liveFlipDegrees` 直接驱动 `Cup3DStageView` 里杯子的实时翻转角度。

`ShengBei.xcodeproj` 已按 Xcode 16 同步文件夹配好（iOS 18、自动签名、`Info.plist` 含 `NSMotionUsageDescription`），在 **Mac + Xcode（免费 Apple ID 即可）** 上：

1. 打开 `ShengBei.xcodeproj` → target「ShengBei」→ Signing & Capabilities 选自己的 Team，`Bundle Identifier` 改成唯一值（如 `com.<你的名字>.shengbei`）。
2. iPhone 用数据线连上、选为运行目标，点 ▶ Run（首次会提示在 iPhone 上「信任此电脑」）。
3. iPhone 上：设置 → 通用 → VPN 与设备管理 → 信任自己的开发者账号 → 打开「圣杯」。
4. 之后**不需要电脑、不需要同一 Wi-Fi、不需要网页**：打开 App 卡片自动从底部升起，甩动 AirPods 就能投掷。

免费账号签名 7 天有效，过期连上 Xcode 再 Run 一次；付费开发者账号或 TestFlight 可长期分发。**没有 Mac 就走上一节「没有 Mac 时：免费云编译 + Windows 侧载」**，效果一样是装到手机上的原生 App。当前环境是 Windows，**本机无法本地编译，也无法替你安装**；但已通过 GitHub Actions 的 macOS runner 完成真实的 `xcodebuild` 编译（见上一节），**尚未在 iPhone 真机上运行过**。

**iOS 公开 API 的硬边界**：第三方 App 不能复用或替换系统的 AirPods 连接弹窗，也没有「打开耳机盒」事件监听、不能后台常驻读耳机运动数据。能做到最接近的是：App 打开 / 回到前台时半屏卡片自动升起，且 App 运行时检测到支持运动数据的 AirPods 连上（`headphoneMotionManagerDidConnect` 或第一帧数据）再次升起——这条链路已接好（`HeadphoneMotionService.onConnect` → `RootView.presentPopup()`），设置里「AirPods 连上时自动弹出」可关。

### 可选：用网页预览在手机上看效果（同一 Wi-Fi，不是实现方式）

`preview/index.html` 已带窄屏响应式：手机浏览器打开时**自动隐藏左侧控制台**、手机框铺满整块屏幕，看到的就是一张占下半屏的 iOS 弹窗（`preview/shot-mobile.png` 是手机视口截图）。

1. 电脑在 `preview/` 目录起服务：`python -m http.server 8000 --bind 0.0.0.0`（Windows 首次会弹防火墙提示，勾选「专用网络」并允许）。
2. 查电脑 Wi-Fi 网卡的局域网 IP（PowerShell：`Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -like '10.*' }`，或 `ipconfig` 里的「IPv4 地址」）。虚拟交换机 / WSL 的 172.x 网关不要用来访问。
3. 手机连**同一个 Wi-Fi**，Safari 打开 `http://<电脑IP>:8000/index.html`。想更像系统弹窗，可「分享 → 添加到主屏幕」，进入后没有地址栏。
4. 交互：**在杯子区域快速划一下 = 掷一次**；**慢速拖动单只筊杯 = 单独旋转、松手回弹**；点「现在开始」走完整流程（连接检查 → 校准 → 两掷 → 结果）。

注意：局域网是 `http://`，iOS 的 `DeviceMotionEvent.requestPermission` 要求安全上下文，所以**摇一摇在手机上可能不生效**，甩动 / 拖动 / 按钮流程不受影响；需要摇一摇或不在同一 Wi-Fi 时用 HTTPS 在线链接。以上只是 HTML 预览；**原生 App 装到手机的路径见第 2 节「没有 Mac 时：免费云编译 + Windows 侧载」**（或让有 Mac 的人打开工程 Run）。

---

## 3. 文件结构

```
ShengBei/
  App/
    ShengBeiApp.swift            @main 入口，注入 AppModel
    AppModel.swift               应用级依赖容器（设置、历史、校准、触觉、音效）
  Models/
    CupFace.swift                平面/凸面；ThrowStage 第一掷/第二掷 ↔ 虚拟杯序号
    ControlMode.swift            输入方式（AirPods 动作 / iPhone 陀螺仪 / 按钮模拟）、WearSide
    DivinationResult.swift       结果枚举 + DivinationRules.judge(...) 纯函数（界面与测试共用）
    HistoryRecord.swift          本地历史记录模型
    CupFinish.swift              杯子材质外观（深棕木 / 朱红漆 / 灰白 / 白瓷），默认深棕木；含平面一侧的暗色与描边颜色
  Services/
    MotionSample.swift           统一采样结构、TossDecision（随机只出现在 TossDecision.simulated）
    TossMotionAnalyzer.swift     核心算法：TossCalibration、TossThresholds、TossMotionAnalyzer、CalibrationAccumulator
    HeadphoneMotionService.swift CMHeadphoneMotionManager 封装：运行时可用性探测、授权、启动/停止、断开处理
    PhoneMotionService.swift     CMMotionManager 封装（降级为 iPhone 陀螺仪）
    CalibrationStore.swift       校准基准本地持久化（UserDefaults，按输入方式）
    LocalHistoryStore.swift      历史记录本地持久化（Documents/shengbei-history.json，最多 200 条）
    HapticsService.swift         触觉反馈
    SoundService.swift           低音量提示音（代码合成，无音频资源文件）
    CupModelLoader.swift         解析 App 包里的模型文件 Resources/jiaobei.glb（GLB → 位置/法线/索引）
  ViewModels/
    ThrowFlowViewModel.swift     掷筊流程：检查 → 校准 → 等待 → 翻转 → 停稳 → 第一杯 → 第二杯 → 结果
    CalibrationViewModel.swift   校准逻辑（1.2 秒静止采集平均重力、看门狗、佩戴侧/反转选项）
    DeviceCheckViewModel.swift   早期"设备检查页"的逻辑；改成弹窗后流程并入 ThrowFlowViewModel，此文件保留备用
    HomeViewModel.swift          问题输入长度上限（≤120 字）
    HistoryViewModel.swift       历史页逻辑
    SettingsViewModel.swift      设置（输入方式、杯子材质、触觉、音效、减少动画）
  Views/
    RootView.swift               弹窗外壳：模糊背景 + 白色圆角卡片 + 开始/会话切换；历史与设置以 sheet 打开
    PopupCard.swift              PopupBackdrop（模糊背景）与 PopupCard（白色圆角卡片、弹出动画）
    PopupTheme.swift             弹窗配色（白卡/深字/蓝色主按钮）、按钮样式、胶囊标签、圆形图标按钮
    PopupIntroView.swift         卡片第一屏：圣杯 / 可以，就现在。/ 圆环 / 问题输入 / 输入方式 / 现在开始
    PopupSessionView.swift       卡片内的掷筊流程：正在连接 → 校准 → 两掷 → 结果 / 暂停与降级
    PopupCalibrationView.swift   卡片内的校准内容（1.2 秒静止采集、佩戴侧 / 反转方向）
    PopupResultView.swift        卡片内的结果内容
    JiaobeiCupView.swift         2D 兜底绘制（形状、平面/凸面）、Cup2DRingView、CupRingView（3D 舞台 + 随腾空高度变化的接触阴影 + 圆标）
    CupMeshBuilder.swift         程序化生成月牙筊杯网格（外缘标准圆、内缘杏仁缺口、平面/凸面截面、平面浅刻槽、镜像版本）
    CupProjection.swift          与 3D 相机一致的投影 + 杯底轮廓形状（用来画贴合杯子的接触阴影）
    Cup3DStageView.swift         RealityKit 场景：两只立体杯、主光 / 补光 / 轮廓光 / 顶部柔光、虚拟相机、材质外观、抛掷腾空翻滚与落地回弹
    SettingsView.swift           设置面板
    HistoryView.swift            历史记录面板
    DebugMotionView.swift        开发者调试面板（从卡片右上角波形图标进入）
    Theme.swift                  设置 / 历史面板仍在使用的配色与通用小组件（浅/深色自适应）
Config/Info.plist               含 NSMotionUsageDescription、竖屏、显示名「圣杯」
Resources/jiaobei.glb           筊杯模型文件（带 UV、AO 顶点色、木纹/粗糙度/法线贴图），打包进 App
ShengBeiTests/                  单元测试（规则、动作识别、立体杯网格、模型文件解析）
tools/make_xcodeproj.js         生成 Xcode 工程（新增顶层目录 / 改构建设置时运行 node tools/make_xcodeproj.js）
tools/build_cup_model.js        建模脚本：生成 Resources/jiaobei.glb 和预览用的 base64 包装（改了形状/贴图后重新运行）
preview/index.html              可点击的 HTML 界面预览（加载模型文件渲染真 3D 杯子；仅预览，不参与 iOS 工程）
preview/models/jiaobei.glb.js   Resources/jiaobei.glb 的 base64 包装（file:// 下也能加载）
preview/vendor/three.min.js     预览用的 Three.js（本地文件，不联网）
preview/vendor/GLTFLoader.js    预览用的 GLTFLoader（本地文件，不联网）
prototype/                      更早期的 Three.js 视觉原型，仅供对照，不参与 iOS 工程
```

---

## 4. 它是怎么工作的

### 4.1 三种输入方式（界面始终标明当前方式）

| 方式 | 行为 | 来源标注 |
| --- | --- | --- |
| AirPods 动作 | 用 `CMHeadphoneMotionManager` 读取一只耳机的 `CMDeviceMotion`（attitude / rotationRate / gravity / userAcceleration），翻转并停稳后判定该杯平/凸 | 「AirPods 动作」 |
| iPhone 陀螺仪 | 降级方案：用 `CMMotionManager` 读 iPhone 自身的同一组数据，走同一个分析器 | 「iPhone 陀螺仪」 |
| 按钮模拟 | **不读取任何传感器**，点「模拟掷一次」用随机数生成结果，弹窗与历史都标注「模拟结果」 | 「模拟」 |

- **随机数只出现在** `TossDecision.simulated(face:)`（由 `ThrowFlowViewModel.simulateThrow()` 调用）。AirPods / iPhone 模式下没有任何随机兜底：收不到数据、权限被拒、耳机断开、进入后台时一律暂停并给出中文说明。
- 之所以是"一只 AirPods 驱动两次掷杯"：`CMHeadphoneMotionManager` 同一时刻只提供**一只**耳机的运动数据，系统也不提供"左耳/右耳各自的落地朝向"。第一版不假装能做左右耳双耳检测，也不用麦克风做声学回声。

### 4.2 判定规则（唯一来源）

`DivinationRules.judge(cupA:cupB:)` 是纯函数，不依赖 UI、传感器或随机数；`HistoryRecord`、结果弹窗、历史页和单元测试都只调用它。

- 一平一凸 → `.sheng`（圣杯）
- 两平 → `.xiao`（笑杯）
- 两凸 → `.yin`（阴杯）

### 4.3 动作识别（`TossMotionAnalyzer`，纯值类型、可单测）

1. **动作开始**：角速度 > 0.9 rad/s 或用户加速度 > 0.12 g，并持续 ≥ 0.16 s → `started`（掷筊页切到"翻转中…"）。
2. **积分与实时显示**：`signedFlipDegrees(calibration:gravity:)` 用基准重力、当前重力和翻转轴算出有符号角度（低通滤波后驱动屏幕翻转）；同时把 `rotationRate` 投影到翻转轴上积分出累计翻转角。
3. **停稳确认**：角速度 < 0.24 rad/s 且加速度 < 0.06 g 连续 0.70 s → 尝试判定。
4. **判定平/凸**：末态重力与基准重力点积绝对值 ≥ 0.20 时，按重力方向判（同向 = 平面，反向 = 凸面）；接近侧立（点积接近 0）时退回用累计翻转角判。若峰值角速度不足或累计翻转 < 55° → 丢弃本次动作（`.discarded`）并提示，不会猜一个结果。
5. **超时**：单次动作超过 8 s 未停稳 → 丢弃。

阈值全部集中在 `TossThresholds`，便于真机上调。

### 4.4 校准（`PopupCalibrationView` / `CalibrationViewModel`）

- 进入 AirPods 或 iPhone 模式且尚无校准基准时，卡片会自动切换到校准内容（不是另外弹出一页）。
- 校准只需：让设备保持静止约 1.2 s（`CalibrationAccumulator` 要求 ≥ 12 帧、角速度 < 0.35 rad/s、加速度 < 0.08 g）→ 记录平均重力方向作为"平面朝上"基准。
- 可选项：**佩戴侧**（未指定 / 左耳 / 右耳）与**反转翻转方向**。左右耳内部坐标轴方向可能不同，所以翻转方向做成可配置项；它只改变屏幕翻转方向，不改变平/凸规则。若方向反了，重新校准时换佩戴侧或打开反转。
- 已保存的校准可在设置里单独清除或全部清除。

### 4.5 可用性检测（运行时判断，不靠型号/蓝牙名称）

- AirPods：`CMHeadphoneMotionManager.authorizationStatus()` → `isDeviceMotionAvailable` → 启动更新后**最多等 6 秒看是否真的收到第一帧数据**。只有收到真实数据才判为"可用"。
- iPhone：`CMMotionManager.isDeviceMotionAvailable` 并实际等第一帧（1.8 秒）。
- 失败原因都有中文说明与后续建议（重新检查 / 改用 iPhone 陀螺仪 / 按钮模拟）。
- 掷筊页还有 2.5 秒"无数据看门狗"：传感器启动后一帧都没来 → 暂停并解释。

### 4.6 隐私与数据

- 不联网、不登录、无第三方 SDK。
- 问题、结果、输入方式保存在 `Documents/shengbei-history.json`；设置与校准在 `UserDefaults`。
- 只申请运动权限（`NSMotionUsageDescription` 已写入中文说明）；**不申请**麦克风、网络等权限。
- 传感器数据只在内存中用于当次判定，不上传。

### 4.7 立体筊杯（模型文件 + `Cup3DStageView`，RealityKit）

- 杯子是一个**真正的模型文件** `Resources/jiaobei.glb`，由 `tools/build_cup_model.js` 建模：月牙形杯身——外缘半径恒定（两杯并排正好围成圆环）、内缘收出杏仁形缺口、截面一侧近乎平（平面，正中刻一道浅槽）一侧隆起（凸面）、两端收得**圆润**（收尖指数 0.78，不是刀锋尖）；细分 192 × 112（21809 个顶点）。模型里带 UV、烘焙 AO 顶点色，以及三张程序化烘焙的贴图（木纹明暗 / 粗糙度 / 法线）。木纹频率压低并用低频噪声扭弯，避免变成等距的"拉丝金属"细条纹。
- App 端由 `CupModelLoader` 解析这个 GLB（只读位置 / 法线 / 索引），再交给 RealityKit；**模型没被打包或解析失败时，自动退回 `CupMeshBuilder` 的程序化网格**，再失败才退回 2D 绘制。
- **落定时是抛掷动画**：杯子被抛起来，沿抛物线腾空（最高约 0.78 个世界单位）、绕长轴连转 2 圈多，空中带一点歪头和自转，落地后有一次很轻的回弹；翻转过程中（跟随实时角度）则只是缓动滚转并按 |sin(角度)| 抬起。参数在 `CupMeshBuilder.tumble*`，与预览里的 `TUMBLE` 一一对应。
- 滚过 90° / 270°（杯子侧立）时把网格换成左右镜像的那一份（多圈翻滚时按角度对 2π 取模判断），所以翻面之后月牙朝向不变、杯子也不会跑出位置。
- 材质外观由 `CupFinish` 决定（**默认深棕木**，可在「设置 → 杯子材质」里换成朱红漆 / 灰白 / 白瓷）：底色 + **偏高的粗糙度** + **很薄的一层清漆**（粗糙度 0.5 左右）；场景里有主光、补光、轮廓光和顶部柔光共四盏方向光，整体按"打磨过的实物"调校——清漆薄、高光是柔和大渐变，不像镜面拉丝的塑料 / 金属（**不开阴影贴图**——内缘近乎垂直的侧壁在阴影贴图下会出现锯齿状自阴影）。预览端还把环境反射换成了大面积低对比柔光板。
- **辨识度**（浅色杯子放在白卡片上容易糊成一片，所以做了三件事）：
  - 每只杯子拆成三份网格：平面一侧（`CupFinish.flatTint`，更暗）、凸面一侧（`tint`）、**描边壳**（`CupMeshBuilder.expanded` 沿法线外扩 0.022，材质 `faceCulling = .front` 只画背面，轮廓处露出一圈深色边）。
  - 杯体底色比卡片暗一档，接触阴影也加重。
  - 预览里对应的是：`FINISH[...].flat`（顶点色压暗平面一侧）和 `FINISH[...].edge` + `OUTLINE`（描边壳）。
- 接触阴影由 `CupRingView` 用 `CupFootprintShape` 画：按杯底轮廓 + 与 3D 相机完全相同的投影（`CupProjection`）生成两层阴影（柔影 + 贴地阴影），杯子抬得越高越淡越大——抬起程度由 `CupSceneRig.lifts` 实时给出（抛掷腾空时也会跟着变）。相机参数改动时必须同步改 `CupProjection`。
- **iOS 端目前只用到了模型的几何，贴图还没接上**（RealityKit 的贴图 API 没法在这个环境里编译验证，所以先留空，材质用纯色漆面）。想加贴图：在 `Cup3DStageView.makeCupMaterial` 里把模型里的 PNG 读成 `TextureResource`，并把 UV 填进 `MeshDescriptor.textureCoordinates`。
- **这一块没有在真机编译运行过**：RealityKit 里没有环境贴图，高光比 HTML 预览里的摄影棚柔光箱环境要"硬"一些；光强、相机取景、阴影参数都是按预览估的初值，上真机后很可能需要微调（见第 6 节）。

---

## 5. 使用步骤（真机）

1. **连接 AirPods 4**：戴上或拿在手里，确认已与这台 iPhone 连接。
2. 打开 App：屏幕上只有一张弹窗卡片。可填写想问的事（可留空）、在胶囊里选输入方式（默认「AirPods 动作」），点蓝色「现在开始」。
3. **正在连接**：首次会弹出系统「运动与健身」权限请求，点**允许**。卡片会等待最多 6 秒确认收到 AirPods 运动数据：
   - 收到数据 → 自动进入掷杯（若还没校准，会先在卡片里进入校准）。
   - 无数据 / 被拒 / 不支持 → 卡片如实说明原因，并给出「重新检测」「改用 iPhone 陀螺仪」「按钮模拟」。
4. **首次校准**（在同一张卡片里）：把拿着 AirPods 的手（或戴着耳机）保持静止约 1.2 秒，进度到 100% 后点「保存并开始」。若正式掷时发现屏幕翻转方向与动作相反，点「重新校准」并切换佩戴侧或打开「反转方向」。
5. **第一掷**：像翻书一样把设备翻转约半圈（180°），然后保持不动约 0.7 秒 → 第 1 只虚拟杯翻面落定，圆环下方的圆标由「1」变成「平」或「凸」。
6. **第二掷**：再翻转一次并停稳 → 第 2 只虚拟杯落定 → 卡片切换为结果（结果大字、传统名与组合、判词、两杯最终朝向、所问之事、来源标注），同时写入历史并触发触觉/音效。
7. 结果里可以「再掷一次」（清空两杯重新开始）或「返回首页」。
8. 掷杯阶段底部：**重新校准**、**重新掷**、**结束**；卡片右上角波形图标打开**开发者调试面板**（实时重力/角速度/加速度/四元数、翻转角、动作强度、停稳进度、累计翻转角、校准基准、最近一次判定依据）。

### 降级模式怎么用

- **iPhone 陀螺仪**：在卡片第一屏的输入方式里选，或从暂停提示里点「改用 iPhone 陀螺仪」。同样需要一次校准，然后把 iPhone 翻转半圈再停稳。
- **按钮模拟**：选「按钮模拟」→ 在卡片里点两次「模拟掷一次」。不需要传感器、不需要校准；结果与历史均标注「模拟结果」。

### 关于手持 AirPods 的提示

如果拿起耳机后收不到运动数据，把一只耳机**戴回耳中**，用轻轻转头（低头 ↔ 抬头）代替手持翻转，判定逻辑相同。不建议真的把耳机抛出去。

---

## 6. 真机验证清单（都还没在本环境验证）

- [ ] Xcode 16 打开工程后能无错误编译（App target + `ShengBeiTests`）。
- [ ] ⌘U 运行单元测试通过。
- [ ] 首次进入 AirPods 检查时弹出「运动与健身」权限请求；允许后 6 秒内显示"运动数据可用"。
- [ ] 拒绝权限 / 未连接耳机 / AirPods 1、2 时，检查页如实说明并给出降级入口。
- [ ] AirPods 模式下校准页 1.2 秒静止采集成功并保存；晃动时进度会重置。
- [ ] 手持或佩戴 AirPods 做半圈翻转 + 停稳，第一、二只虚拟杯依次落定；实时角度与动作强度条随动作变化。
- [ ] 翻转方向与屏幕方向一致；若相反，佩戴侧 / 反转选项能纠正。
- [ ] 动作太轻或只转一点点时提示"翻转幅度不足"，不会出结果。
- [ ] 两杯落定后弹窗内容正确（圣/笑/阴与一平一凸 / 两平 / 两凸一致），历史记录新增一条。
- [ ] 掷筊中途摘下耳机 / 断开蓝牙 / 切到后台：传感器停止、当前掷暂停并提示；回到前台按说明恢复。
- [ ] iPhone 陀螺仪模式完整走通同样流程。
- [ ] 按钮模拟模式只靠点按完成两次，弹窗与历史明确标注"模拟结果"。
- [ ] 设置里的触觉、音效、减少动画、清除校准、清除历史生效；深色模式、动态字体、小屏布局正常。
- [ ] 离开掷筊页后不再读取传感器（可在调试面板或 Xcode 日志确认）。
- [ ] 立体杯子正常渲染：两只杯子成圆环、能看到明暗高光与贴合杯底的接触阴影、平面一侧有浅刻槽而凸面是光滑鼓面；翻转时杯子滚转并抬起（不被卡片裁掉），落定后朝向正确并有一次轻微回弹。
- [ ] 辨识度：杯子外圈有一圈深色描边（没有把整个杯子盖住）、平面一侧明显比凸面暗；切换材质后描边和平面暗色跟着变。
- [ ] 抛掷动画：每掷落定时杯子抛起、在空中多翻几圈再落下，腾空最高点不被舞台裁掉，接触阴影随腾空变淡变大；「重新掷」时杯子翻回平面朝上。
- [ ] 杯子材质：默认是深棕木；「设置 → 杯子材质」切换朱红漆 / 灰白 / 白瓷后杯子立即变色，重开 App 后保持。
- [ ] 模型文件确实被打包：`ShengBeiTests` 里的 `CupModelLoaderTests` 通过（解析、绕序朝外、与程序化网格同一套坐标）；界面上的杯子是灰白而不是白色的兜底网格。
- [ ] 立体杯子观感调参：若偏暗/过曝/取景太紧，调 `Cup3DStageView` 的光强、相机视场角与位置，以及 `CupRingView` 的接触阴影；**改相机参数时同步改 `CupProjection`**。
- [ ] 真机手感调参：按实测情况调整 `TossThresholds`（尤其是 `minimumRotationDegrees`、`settleHold`、`activationAngularSpeed`）。

## 7. 已知限制

- 只支持"一只耳机/手机 → 两次虚拟掷杯"，不识别左右耳各自朝向，不检测真实落地；不包含立杯（两杯均以某面着地之外的特殊情形），规则只有圣 / 笑 / 阴三种。
- `CMHeadphoneMotionManager` 需要耳机支持运动数据（AirPods 3 / 4 / Pro / Max 等）；AirPods 1 / 2 只能走 iPhone 陀螺仪或按钮模拟。
- 是否需要"戴在耳中"或手持即可收到数据，取决于 iOS 与耳机固件行为，需真机确认；拿不到数据时请戴回耳中再试。
- 立体杯子的光照强度、相机取景与阴影参数是按 HTML 预览估的初值，**未在真机验证**，可能需要微调（`Cup3DStageView` 里的 `intensity`、`fieldOfViewInDegrees`、相机位置，以及 `CupRingView` 里接触阴影的透明度与模糊半径）。RealityKit 场景没有环境贴图，所以真机上的高光会比预览里更"硬"，质感略逊于预览。
- iOS 端只用了模型文件的几何，**木纹 / 粗糙度 / 法线贴图和 AO 顶点色还没接上**，所以真机上的杯子是按 `CupFinish` 上的纯色（默认深棕木），没有预览里的木纹细节；深棕木外观在真机上会比预览里更素。平面一侧的压暗在 iOS 端是靠**拆成两份网格、给两种材质**实现的（`CupMeshBuilder.split`），不是顶点色。
- 描边壳用的是会受光照影响的 `PhysicallyBasedMaterial`（深色 + 粗糙度 1 + 只画背面），不是不受光的材质：真机上描边深浅可能和预览有出入，偏亮就把 `CupFinish.outlineColor` 再调暗。
- 阈值是经验初值，不同握持方式与耳机佩戴方式可能需要微调。

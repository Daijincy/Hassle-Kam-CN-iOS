# Hassle Kam CN · iOS

> 把安卓汉化版 **Hassle Kam CN（Hassle-Kam-CN v8.0 Noel）** 的界面与玩法重构为原生 iOS 版本的非官方开源工程。
> 100% SwiftUI + AVFoundation + CoreImage，全离线处理，不上传任何照片。

- App 名称：**Hassle Kam CN**
- Bundle ID：`com.daijincy.hasslekamcn`
- 最低系统：iOS 16.0（iPhone，横屏）
- 应用图标：与安卓版 `ic_fg.png` / `ic_icon_default.png` 同源（`#F7F7F7` 底上的相机徽标）

## 它是什么

安卓原版 Hassle-Kam 是一款越南开发者制作的“哈苏味”手机相机；`Bai-2008/Hassle-Kam-CN` 是它的第三方汉化重打包版。
本项目通过 apktool / jadx 逆向分析该 APK 的界面布局、汉化词条、模式与滤镜列表，再用苹果官方框架从零实现一套 **布局、命名与功能对齐** 的 iOS 应用：

| 安卓版 | iOS 版实现 |
| --- | --- |
| XPAN 宽幅主界面（65:24 横屏 HUD、梯形 HASSELBLAD 铭牌、LUT / XPAN 胶囊、机械白快门、EV 刻度、水平仪） | `XPanHUD.swift` 按原版比例复刻 |
| Hasselblad X2D II 机身皮肤界面（实拍 1:1：银灰机身 + 黑色屏幕框 + 底部 HASSELBLAD 条 + 右侧皮革握柄、LUT / 横向 EV 刻度条 / 光圈钮 / 普通模式胶囊 / 77·52·26 焦段圆钮 / 红点录像键 / 金色 H 快门 / 原版压印） | `X2DHUD.swift` 按安卓 2388×1080 截图等比复刻，使用 APK 原版 `x2d_leather / x2d_shutter / x2d_engrave` 素材 |
| 安卓原版开机 / 演示动画（`intro_luna_fr.mp4`、`intro_starburst.mp4`） | APK `res/raw` 原样搬运：首次启动自动播放，使用指南中也可随时回看 |
| 安卓原版字体与音效（`xpan_mech.ttf`、`shutter_classic.wav`、`shutter_mech_hq.wav` 等 13 个 WAV） | 原样打包进 App，HUD 数字使用 XPANMech-Medium，快门播放原版 WAV |
| 8 种拍摄模式：普通 / LUNA 高质量 / LUNA 高质量 RAW / LUNA UP / LUNA 夜景 ART / LUNA 动态照片 / 双重曝光 / 快速拍摄 | AVFoundation 拍照、多帧曝光合成（HDR Merge）、ProRAW（设备支持时）、Lanczos 超分、夜景降噪提亮、3 秒短片录制、滤色双重曝光 |
| LUNA.4I · AI 色彩 + 19 款胶片滤镜（哈苏电影、徕卡 M9、XPAN 正片、CineStill 800T、Ektar 100、Tri-X 400、Velvia 50、Portra 400、富士胶片…） | `FilmFilter` 19 套 CoreImage 配方（曝光/色温/高光阴影/自然饱和度/对比度/颗粒/暗角/褪色/柔光），实时取景预览 + 成片套用 |
| 调色面板（色彩风格 2D pad、滤镜强度 100% 滑杆） | `PalettePanel`，另附对比度 / 饱和度 / 颗粒微调 |
| 相框与水印：经典、画廊、参数栏、标志+机型名、仅标志、照片底色、luna 系列、圣诞飘雪 | `ImagePipeline.composeFrame` 全部本地离屏绘制 |
| 顶部 ⚙ / ⚡ / ☀(HDR)、LUT、XPAN 切换；右侧缩略图、滤镜胶囊、快门 | 一一对应；X2D 界面用机身按键 + 橙色快门 |
| 中文词条（“拍摄模式/夜景 ART/双重曝光/水印文字/相框样式…”） | 全部沿用汉化版译名，原版漏翻的 “Phơi sáng kép / Chụp nhanh” 补齐为“双重曝光 / 快速拍摄” |

### 操作速览

- **点按取景画面**：对焦 + 自动曝光（橙色对焦框）
- **双指捏合**：1×–8× 变焦；点按倍率圆钮可 1× / 2× 快速切换
- **取景器左侧刻度上下拖动**：曝光补偿 EV（-2.0 ~ +2.0），单击归零
- **顶部**：⚙ 设置 · ⚡ 闪光灯 · ☀ LUNA.HDR · 梯形铭牌 · `LUT` 调色 · `XPAN ›` 切到 X2D 机身
- **右侧列**：缩略图（相册）· 滤镜胶囊 · 白色快门 · 网格开关
- **X2D 界面**：左侧竖排亮度 / 闪光灯 / HDR；屏内右侧竖向曝光尺与底部横滑轨均可拖动调 EV；握柄顶部 EV 刻度条可左右拖动；LUT / 光圈钮 / 「普通」模式胶囊 / 26·52·77 焦段圆钮（1×/2×/3×）/ 红点录像键（切 LUNA 动态照片）/ 金色 H 快门；机身竖排「X2D II」切回 XPAN；机身「三环」开 LUT、滑块开设置、缩略图开相册
- **双重曝光**：第一张拍完后半透明叠加在取景画面上，再按快门自动滤色合成
- **多帧模式**：拍摄过程中再次点击快门可提前结束并合成已捕获帧
- **定时器**：设置中可选 关闭 / 3 秒 / 10 秒

## 构建（GitHub Actions · macOS）

仓库自带工作流 [`.github/workflows/build.yml`](.github/workflows/build.yml)：

1. `macos-15` runner，`xcodebuild -sdk iphoneos -configuration Release CODE_SIGNING_ALLOWED=NO` 编译未签名 App
2. 打包为 `dist/Hassle-Kam-CN-iOS-unsigned.ipa`
3. 上传到 Actions Artifacts；推送 `v*` 标签时自动创建 Release 并附带 IPA

界面素材（图标、相机渲染图、皮革纹理、样张）在 CI 中由 `scripts/prepare_assets.sh` 下载素材包并校验 md5 后放入 `HassleKamCN/Resources/` 与 `AppIcon.appiconset`，仓库内不存放大图二进制。

### 安装说明

Release / Artifacts 中的 IPA 为 **未签名包**，需要自行签名后安装：

- 越狱 / TrollStore 设备：直接导入 IPA 安装
- 普通设备：使用 ESign、爱思助手、AltStore、SideStore 等工具，用你自己的 Apple ID 重签后安装（免费账号 7 天需重签一次；需 iOS 16+）

### 本地构建（需 macOS + Xcode 15/16）

```bash
brew install xcodegen
bash scripts/prepare_assets.sh
xcodegen generate
open HassleKamCN.xcodeproj      # 选择真机运行，在 Signing 里换成你自己的 Team
```

## 目录结构

```
HassleKamCN/
  HassleKamCNApp.swift   入口 + 根视图（横屏、面板/弹层调度）
  Models.swift           机身皮肤、8 种模式、19 款滤镜配方、10 种相框、设置持久化
  CameraEngine.swift     AVCaptureSession：实时帧、拍照、ProRAW、对焦/曝光/变焦、短片录制
  ImagePipeline.swift    CoreImage 调色、多帧 HDR 合并、夜景增强、超分、双重曝光、相框水印
  PhotoLibrary.swift     PHPhotoLibrary 保存到「Hassle Kam CN」相簿 + 应用内相册
  AppState.swift         拍摄流程编排（定时、多帧进度、取消、提示、成片保存）
  Theme.swift            配色、铭牌、角标、对焦框、Toast、水平仪（CoreMotion）
  XPanHUD.swift          XPAN 宽幅主界面
  X2DHUD.swift           X2D II 机身皮肤界面
  Panels.swift           模式 / 调色 / 设置 / 相册 / 使用指南 / 欢迎页
scripts/
  prepare_assets.sh      下载并校验界面素材
  package_ipa.sh         打包未签名 IPA
project.yml              XcodeGen 工程描述
```

## 声明

- 本项目是个人学习交流用途的**非官方** iOS 重构版本，与 Hasselblad / 哈苏无关，请勿商用。
- 界面命名、汉化文案与模式/滤镜清单参考自 `Bai-2008/Hassle-Kam-CN` 的重打包 APK；原版 Hassle-Kam 版权归原作者所有。
- 未在全部 iPhone 型号上做真机回归测试，ProRAW / 闪光灯 / 动态短片等能力取决于具体设备；不可用时会自动降级并给出提示（例如 ProRAW 不可用时 HQ RAW 自动退回多帧 JPEG 合成）。
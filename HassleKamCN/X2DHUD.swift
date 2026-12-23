import SwiftUI
import UIKit

// MARK: - X2D II 中画幅机身界面
//
// 按安卓原版实拍截图 1:1 复刻（设计画布 1194×540，与安卓 2388×1080 截图同比例）：
//   · 左侧竖排：亮度胶囊 / 闪光灯圆钮 / HDR 胶囊
//   · 相机主机身：屏内取景 + 顶部亮度状态 / 电池 / ISO / AF-C / 竖向曝光尺 /
//     底部 P · EV 横滑轨 · f/ 快门值 · LUNA.FR 胶囊 · [编号] · 底部 HASSELBLAD 黑条
//   · 机身右侧按键列：「新」三环(D-LUT) / 滑块(设置) / 相册缩略图+播放 / 竖排 X2D II / 指示灯点
//   · 右侧真皮握柄（原版 leather 贴图）：LUT 圆钮 / 横向 EV 刻度条(EV 胶囊+橙色指针) / 光圈花钮 /
//     模式胶囊 / 26·52·77 焦段圆钮 / 红点录像键 / 原版金色 H 快门 / X2D II 压印

struct X2DHUD: View {
    @EnvironmentObject var app: AppState
    @StateObject private var motion = MotionLevel()
    let size: CGSize

    /// 与安卓截图同比例的设计画布（2388×1080 ÷ 2）
    private let refSize = CGSize(width: 1194, height: 540)

    private var scale: CGFloat {
        min(size.width / refSize.width, size.height / refSize.height)
    }

    var body: some View {
        let s = scale
        let ox = (size.width - refSize.width * s) / 2.0
        let oy = (size.height - refSize.height * s) / 2.0
        ZStack(alignment: .topLeading) {
            metalBackdrop

            ZStack(alignment: .topLeading) {
                leftRail
                cameraBody
                grip

                // 安卓原版 X2D II 开机动画：挂在取景框位置（579.7×434.8），圆角 6
                if app.showX2DBoot {
                    X2DBootOverlay { app.finishX2DBoot() }
                        .frame(width: 579.7, height: 434.8)
                        .offset(x: 74.8, y: 32.0)
                }
            }
            .frame(width: refSize.width, height: refSize.height, alignment: .topLeading)
            .scaleEffect(s, anchor: .topLeading)
            .offset(x: ox, y: oy)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipped()
    }

    // MARK: 银灰金属底板

    private var metalBackdrop: some View {
        // 安卓 onDraw 深灰底（暗色 #1F1F21 / 实拍中灰阶 #858487→#69686B），不再是亮银灰
        ZStack {
            LinearGradient(
                colors: [Color(hex: 0x878689), Color(hex: 0x77767A), Color(hex: 0x646366)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [Color.white.opacity(0.06), Color.clear],
                center: UnitPoint(x: 0.28, y: 0.12),
                startRadius: 20,
                endRadius: size.width * 0.6
            )
        }
        .frame(width: size.width, height: size.height)
    }

    // MARK: 左侧竖排控制（亮度 / 闪光灯 / HDR）

    private var leftRail: some View {
        ZStack(alignment: .topLeading) {
            // 亮度胶囊
            ZStack {
                Capsule(style: .continuous)
                    .fill(LinearGradient(colors: [Color(hex: 0x34373B), Color(hex: 0x1E2023)],
                                         startPoint: .top, endPoint: .bottom))
                Capsule(style: .continuous)
                    .stroke(Color.white.opacity(0.32), lineWidth: 1)
                Image(systemName: "sun.max.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white.opacity(0.92))
            }
            .frame(width: 30, height: 78)
            .position(x: 31, y: 85)

            // 闪光灯圆钮
            Button {
                app.toggleFlash()
            } label: {
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: [Color(hex: 0x393C40), Color(hex: 0x1B1D20)],
                                             startPoint: .top, endPoint: .bottom))
                    Circle().stroke(Color.white.opacity(0.34), lineWidth: 1)
                    Image(systemName: app.settings.flashOn ? "bolt.fill" : "bolt.slash.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(app.settings.flashOn ? HKColor.orange : .white.opacity(0.92))
                }
                .frame(width: 34, height: 34)
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .position(x: 32.5, y: 167)

            // HDR 竖排胶囊
            Button {
                app.toggleHDR()
            } label: {
                ZStack {
                    Capsule(style: .continuous)
                        .fill(Color(hex: 0x202225).opacity(app.settings.hdrEnabled ? 0.9 : 0.6))
                    Capsule(style: .continuous)
                        .stroke(app.settings.hdrEnabled ? HKColor.orange : Color.white.opacity(0.35), lineWidth: 1.6)
                    Text("HDR")
                        .font(.custom("XPANMech-Medium", size: 11))
                        .foregroundColor(app.settings.hdrEnabled ? HKColor.orange : .white.opacity(0.7))
                        .rotationEffect(.degrees(-90))
                }
                .frame(width: 26, height: 90)
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .position(x: 31, y: 403)
        }
        .frame(width: refSize.width, height: refSize.height, alignment: .topLeading)
    }

    // MARK: 相机主机身（屏侧）

    private var cameraBody: some View {
        // 安卓 IlO0I 机身：x 59.3...728.2, y 21.3...516.7（668.9×495.4）
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(bodyGradient)
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(gripStroke, lineWidth: 1.2)

            // 屏幕总成（黑色圆角框）：local x14 y18 w584 h475
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(hex: 0x050607))
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)

                // 取景画面 + 屏内信息叠层：安卓 vf 488×366 网格 = 579.7×434.8 design
                ZStack(alignment: .topLeading) {
                    ViewfinderWindow(corner: 6, showGrid: app.settings.gridEnabled)
                        .frame(width: 579.7, height: 434.8)
                    X2DScreenOverlay(size: CGSize(width: 572, height: 424))
                        .frame(width: 572, height: 424, alignment: .topLeading)
                        .scaleEffect(x: 579.7 / 572.0, y: 434.8 / 424.0, anchor: .topLeading)
                        .frame(width: 579.7, height: 434.8, alignment: .topLeading)
                }
                .frame(width: 579.7, height: 434.8, alignment: .topLeading)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .offset(x: 4.8, y: 4.7)

                // 高光扫边
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(
                        LinearGradient(colors: [Color.white.opacity(0.14), Color.clear, Color.black.opacity(0.4)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 1.2
                    )
            }
            .frame(width: 594, height: 483.6)
            .offset(x: 10.7, y: 6.0)

            // 底部黑条里的 HASSELBLAD 原版字标
            Group {
                if let mark = BrandAssets.wordmarkWhite {
                    Image(uiImage: mark)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 292.3)
                        .opacity(0.95)
                } else {
                    Text("H A S S E L B L A D")
                        .font(.custom("TimesNewRomanPS-BoldItalicMT", size: 21))
                        .kerning(3.4)
                        .foregroundColor(.white.opacity(0.95))
                }
            }
            .frame(width: 292.3, height: 39.2)
            .position(x: 305.35, y: 468.7)

            // 机身右侧按键列（位于屏幕右边框与机身边缘之间）
            sideButtonColumn
                .frame(width: 41.25)
                .position(x: 637.4, y: 232.9)

            // 底部指示灯白点
            Circle()
                .fill(Color.white.opacity(0.85))
                .frame(width: 10.7, height: 10.7)
                .position(x: 637.4, y: 469.5)
        }
        .frame(width: 668.9, height: 495.4)
        .position(x: 59.3 + 668.9 / 2, y: 21.3 + 495.4 / 2)
        .shadow(color: .black.opacity(0.45), radius: 12, x: 3, y: 8)
    }

    private var bodyGradient: LinearGradient {
        if app.settings.bodyGreen {
            return LinearGradient(colors: [Color(hex: 0x515B49), Color(hex: 0x343B2F), Color(hex: 0x22261F)],
                                  startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        return LinearGradient(colors: [Color(hex: 0x4E5155), Color(hex: 0x35373B), Color(hex: 0x25272B)],
                              startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private var gripStroke: Color {
        app.settings.bodyGreen ? Color(hex: 0x7A8A6D).opacity(0.6) : Color.white.opacity(0.30)
    }

    // MARK: 机身右侧四枚竖排按键 + 「新」角标

    private var sideButtonColumn: some View {
        VStack(spacing: 13.7) {
            // 1. D-LUT / 色彩（带「新」角标）
            SideCapsuleButton(height: 95.04, action: { app.sideNewBadgeVisible = false; app.togglePanel(.palette) }) {
                ZStack(alignment: .topLeading) {
                    if app.sideNewBadgeVisible {
                        Text("新")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 5)
                            .frame(height: 14)
                            .background(Capsule().fill(Color(hex: 0xE5342B)))
                            .offset(x: -15, y: -32)
                    }
                    TripleRingIcon()
                        .frame(width: 28, height: 22)
                }
            }

            // 2. 参数调节（打开设置）
            SideCapsuleButton(height: 95.04, action: { app.togglePanel(.settings) }) {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white.opacity(0.9))
            }

            // 3. 相册缩略图 + 播放
            SideCapsuleButton(height: 95.04, action: {
                app.refreshGallery()
                app.togglePanel(.gallery)
            }) {
                VStack(spacing: 5) {
                    Group {
                        if let thumb = app.lastPhoto {
                            Image(uiImage: thumb)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                        } else if let sample = UIImage(named: "sample_x2d.jpg") {
                            Image(uiImage: sample)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                        } else {
                            Color(hex: 0x3A3D41)
                        }
                    }
                    .frame(width: 30, height: 26)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(Color.white.opacity(0.35), lineWidth: 0.7))

                    Image(systemName: "play.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white.opacity(0.92))
                }
            }

            // 4. 竖排 X2D II（XPAN 已移除：改为切换苔绿/黑机身）
            SideCapsuleButton(height: 95.04, action: {
                app.settings.bodyGreen.toggle()
                app.showToast(app.settings.bodyGreen ? "X2D 苔绿机身" : "X2D 经典黑机身")
            }) {
                Text("X2D II")
                    .font(.system(size: 15.5, weight: .bold))
                    .italic()
                    .foregroundColor(HKColor.orange)
                    .rotationEffect(.degrees(-90))
                    .fixedSize()
            }
        }
        .frame(width: 41.25)
    }

    // MARK: 握柄（原版皮革贴图 + 按键）

    private var grip: some View {
        // 安卓 II01 X2D 握柄：x=647+fOl(20)=661...978 网格、y=31...448 网格
        // → 画布 x 753.2...1170.2、y 21.3...516.7（417.0×495.4，圆角 26 网格=30.9）
        let w: CGFloat = 427.5
        let h: CGFloat = 496.5
        let radius: CGFloat = 31.0
        return ZStack(alignment: .topLeading) {
            // 皮革底：原版 x2d_leather 500×260，BitmapShader(MIRROR) scale 0.9 → 平铺 225×117
            ZStack {
                LinearGradient(colors: [Color(hex: 0x1B251F), Color(hex: 0x1F2A24), Color(hex: 0x1E2923)],
                               startPoint: .leading, endPoint: .trailing)
                if app.settings.bodyGreen {
                    Color(hex: 0x4B5A41).opacity(0.20)
                }
                MirroredLeatherView(imageName: "x2d_leather", tileSize: CGSize(width: 225, height: 117))
                    .frame(width: w, height: h)
                    // 安卓 IlO0I：仅 x2d_green 绿色限定版启用 ColorMatrix(0.66, 0.76, 0.56)，默认保持中性灰度
                    .colorMultiply(app.settings.bodyGreen ? Color(red: 0.66, green: 0.76, blue: 0.56) : Color.white)
                // 安卓：顶部 24dp 黑 0.40 渐隐、左侧 18dp 黑 0.33 渐隐（0x66000000 / 0x55000000）
                LinearGradient(colors: [Color.black.opacity(0.40), Color.clear],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: 24 * 1.375)
                    .frame(maxHeight: .infinity, alignment: .top)
                LinearGradient(colors: [Color.black.opacity(0.333), Color.clear],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: 18 * 1.375)
                    .frame(maxWidth: .infinity, alignment: .leading)
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(gripStroke, lineWidth: 1.1)
            }
            .frame(width: w, height: h)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))

            X2DGripControls()
        }
        .frame(width: w, height: h)
        .position(x: 755.0 + w / 2, y: 23.0 + h / 2)
        .shadow(color: .black.opacity(0.50), radius: 12, x: 3, y: 7)
    }
}

// MARK: - 屏内信息叠层（取景框 572×424 局部坐标）

private struct X2DScreenOverlay: View {
    @EnvironmentObject var app: AppState
    let size: CGSize

    private var vw: CGFloat { size.width }
    private var vh: CGFloat { size.height }

    private var batteryLevel: CGFloat {
        let lvl = CGFloat(UIDevice.current.batteryLevel)
        return lvl < 0 ? 0.78 : max(0.05, min(1.0, lvl))
    }

    

    var body: some View {
        ZStack(alignment: .topLeading) {
            // 双重曝光提示（覆盖在取景顶部）
            if app.pendingFirstExposure != nil {
                Button {
                    app.cancelDoubleExposure()
                } label: {
                    Text("照片 1/2 · 拍第二张（点此取消）")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color.black.opacity(0.7)))
                        .overlay(Capsule().stroke(HKColor.orange.opacity(0.7), lineWidth: 0.8))
                }
                .buttonStyle(.plain)
                .position(x: vw / 2, y: 52)
            }

            // 左上：亮度胶囊（圆形明暗 + 信号条 + 中等亮度）
            HStack(spacing: 4) {
                Image(systemName: "circle.lefthalf.filled")
                    .font(.system(size: 9, weight: .semibold))
                SignalBarsIcon()
                    .frame(width: 12, height: 9)
                Text("中等亮度")
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundColor(.white.opacity(0.95))
            .padding(.horizontal, 9)
            .frame(height: 27)
            .background(Capsule(style: .continuous).fill(Color.black.opacity(0.42)))
            .overlay(Capsule(style: .continuous).stroke(Color.white.opacity(0.32), lineWidth: 0.8))
            .position(x: 86, y: 29)

            // 右上：电池图标
            BatteryGlyph(level: batteryLevel)
                .frame(width: 30, height: 15)
                .position(x: vw - 26, y: 18)

            // 右上：ISO（读取相机实时曝光，独立刷新，不重算整个 HUD）
            LiveISOText(feed: app.engine.exposure)
                .frame(width: 96, alignment: .trailing)
                .position(x: vw - 52, y: 54)

            // 右上：AF C 徽标
            HStack(spacing: 4) {
                Text("AF")
                    .font(.system(size: 10.5, weight: .heavy))
                    .foregroundColor(.black)
                    .frame(width: 25, height: 18)
                    .background(RoundedRectangle(cornerRadius: 3.5, style: .continuous).fill(Color.white.opacity(0.95)))
                Text("C")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white.opacity(0.95))
            }
            .position(x: vw - 44, y: 82)

            // 右侧竖向曝光尺（拖动调 EV）
            X2DVerticalEVRuler(height: 190)
                .frame(width: 44, height: 212)
                .position(x: vw - 50, y: 214)

            // 底部：P + EV 读数
            Text("P")
                .font(.custom("XPANMech-Medium", size: 22))
                .foregroundColor(.white.opacity(0.96))
                .position(x: 22, y: 382)

            Text(abs(app.ev) < 0.05 ? "0.0" : String(format: "%.1f", app.ev))
                .font(.custom("XPANMech-Medium", size: 13))
                .foregroundColor(.white.opacity(0.92))
                .frame(width: 46, alignment: .leading)
                .position(x: 68, y: 384)

            // 底部：横向滑轨（拖动调 EV）
            X2DHorizontalEVSlider(width: 210)
                .frame(width: 230, height: 58)
                .position(x: 246, y: 352)

            LiveApertureText(feed: app.engine.exposure)
                .position(x: 222, y: 370)

            LiveShutterText(feed: app.engine.exposure)
                .position(x: 330, y: 370)

            // 右下：LUNA.FR 橙色胶囊
            HStack(spacing: 4) {
                Image(systemName: "sparkle")
                    .font(.system(size: 9, weight: .bold))
                Text("LUNA.FR")
                    .font(.custom("XPANMech-Medium", size: 10.5))
            }
            .foregroundColor(HKColor.orange)
            .padding(.horizontal, 9)
            .frame(height: 26)
            .background(Capsule(style: .continuous).fill(Color.black.opacity(0.52)))
            .overlay(Capsule(style: .continuous).stroke(HKColor.orange.opacity(0.85), lineWidth: 1))
            .position(x: vw - 64, y: 362)

            // 右下：[1731]
            Text("[1731]")
                .font(.custom("XPANMech-Medium", size: 12))
                .foregroundColor(.white.opacity(0.88))
                .frame(width: 90, alignment: .trailing)
                .position(x: vw - 54, y: 384)
        }
        .frame(width: vw, height: vh, alignment: .topLeading)
    }
}

// MARK: - 屏内实时曝光读数（只刷新文字本身）

private struct LiveISOText: View {
    @ObservedObject var feed: ExposureFeed
    var body: some View {
        Text(String(format: "ISO %.0f", feed.iso))
            .font(.custom("XPANMech-Medium", size: 15))
            .foregroundColor(.white.opacity(0.95))
            .monospacedDigit()
    }
}

private struct LiveApertureText: View {
    @ObservedObject var feed: ExposureFeed
    var body: some View {
        Text(String(format: "f/%.1f", feed.aperture))
            .font(.custom("XPANMech-Medium", size: 13))
            .foregroundColor(.white.opacity(0.92))
            .monospacedDigit()
    }
}

private struct LiveShutterText: View {
    @ObservedObject var feed: ExposureFeed
    var body: some View {
        Text(feed.shutterText)
            .font(.custom("XPANMech-Medium", size: 13))
            .foregroundColor(.white.opacity(0.92))
            .monospacedDigit()
    }
}

// MARK: - 右侧竖向曝光尺

private struct X2DVerticalEVRuler: View {
    @EnvironmentObject var app: AppState
    let height: CGFloat

    private var knobY: CGFloat {
        // 画布轨长 190：EV +2 → 顶部，EV -2 → 底部
        let clamped = max(-2.0, min(2.0, app.ev))
        return (2.0 - clamped) / 4.0 * height
    }

    var body: some View {
        GeometryReader { g in
            let cx = g.size.width / 2
            let top: CGFloat = 8
            let len = height
            ZStack(alignment: .topLeading) {
                Path { p in
                    p.move(to: CGPoint(x: cx, y: top))
                    p.addLine(to: CGPoint(x: cx, y: top + len))
                    for i in 0...4 {
                        let y = top + len * CGFloat(i) / 4.0
                        p.move(to: CGPoint(x: cx - 6, y: y))
                        p.addLine(to: CGPoint(x: cx + 6, y: y))
                    }
                }
                .stroke(Color.white.opacity(0.85), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))

                Circle()
                    .fill(Color.black.opacity(0.55))
                    .frame(width: 20, height: 20)
                    .overlay(Circle().stroke(Color.white.opacity(0.95), lineWidth: 3))
                    .position(x: cx, y: top + knobY)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let y = min(max(value.location.y - top, 0), len)
                        let ev = 2.0 - Double(y / len) * 4.0
                        app.setEV(ev)
                    }
            )
        }
    }
}

// MARK: - 底部横向 EV 滑轨

private struct X2DHorizontalEVSlider: View {
    @EnvironmentObject var app: AppState
    let width: CGFloat

    var body: some View {
        GeometryReader { g in
            let cx = g.size.width / 2
            let lineY: CGFloat = 20
            let half = width / 2
            let knobX = cx + CGFloat(max(-2.0, min(2.0, app.ev)) / 2.0) * (half - 14)
            ZStack(alignment: .topLeading) {
                Path { p in
                    p.move(to: CGPoint(x: cx - half, y: lineY))
                    p.addLine(to: CGPoint(x: cx + half, y: lineY))
                    // 两端与中段刻度
                    for dx in [-half, -half * 0.45, 0, half * 0.45, half] {
                        p.move(to: CGPoint(x: cx + dx, y: lineY - 5))
                        p.addLine(to: CGPoint(x: cx + dx, y: lineY + 5))
                    }
                }
                .stroke(Color.white.opacity(0.88), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))

                Circle()
                    .fill(Color.black.opacity(0.55))
                    .frame(width: 22, height: 22)
                    .overlay(Circle().stroke(Color.white.opacity(0.96), lineWidth: 3))
                    .position(x: knobX, y: lineY)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let x = min(max(value.location.x, cx - half), cx + half)
                        let ev = Double((x - cx) / (half - 14)) * 2.0
                        app.setEV(ev)
                    }
            )
        }
    }
}

// MARK: - 握柄按键（局部 430×506 坐标）

private struct X2DGripControls: View {
    @EnvironmentObject var app: AppState
    @State private var evDragStart: Double?

    // 安卓 II01.onLayout X2D 分支按 958×438 设计网格排布，k = 2.376px/网格 ÷ 2 = 1.188 design/网格；
    // 握柄 331+fOl(20)=351 × 417 网格 → 417.0 × 495.4 design。以下坐标均为握柄局部坐标。
    private let gripW: CGFloat = 427.5
    private let gripH: CGFloat = 496.5
    private let k: CGFloat = 1.194
    private let dp: CGFloat = 1.375   // 1dp = density(2.75)/2 design

    var body: some View {
        ZStack(alignment: .topLeading) {
            // 顶部左：LUT 圆钮（OlIO：38 网格圆，暗底 #111113）
            Button {
                app.togglePanel(.palette)
            } label: {
                ZStack {
                    Circle()
                        .fill(Color(hex: 0x111113))
                    Circle()
                        .stroke(app.panel == .palette ? HKColor.orange : Color.white.opacity(0.24),
                                lineWidth: app.panel == .palette ? 1.6 * dp : 1.0 * dp)
                    Text("LUT")
                        .font(.system(size: 11.0 * dp, weight: .bold))
                        .tracking(1.1)
                        .foregroundColor(app.panel == .palette ? HKColor.orange : Color(hex: 0xE8E8EA))
                }
                .frame(width: 38 * k, height: 38 * k)
                .shadow(color: .black.opacity(0.50), radius: 4, x: 0, y: 2.5)
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .position(x: 48.3, y: 59 * k)

            // 顶部中：横向 EV 刻度条（IlO00：220×38 网格）
            evTickBar
                .frame(width: 220 * k, height: 38 * k)
                .position(x: 210.5, y: 59 * k)

            // 顶部右：光圈花形圆钮（IlOOO：38 网格圆 + 六叶片光圈）
            Button {
                app.togglePanel(.settings)
            } label: {
                ApertureGlyph()
                    .frame(width: 38 * k, height: 38 * k)
                    .shadow(color: .black.opacity(0.45), radius: 4, x: 0, y: 2.5)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .position(x: 379.0, y: 59 * k)

            // 模式下拉胶囊（IlO10：124×约30 网格，位于握柄 64% 宽度处）
            Button {
                app.togglePanel(.mode)
            } label: {
                ZStack {
                    Capsule(style: .continuous)
                        .fill(LinearGradient(colors: [Color(hex: 0x2B2C2F), Color(hex: 0x1B1C1E)],
                                             startPoint: .top, endPoint: .bottom))
                    Capsule(style: .continuous)
                        .stroke(Color.white.opacity(0.20), lineWidth: 1.15)
                    Text(app.settings.mode.shortTitle)
                        .font(.system(size: 12.0 * dp, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .offset(x: -0.12 * 30 * k)
                    HStack {
                        Spacer(minLength: 0)
                        Image(systemName: "arrowtriangle.down.fill")
                            .font(.system(size: 7.2, weight: .bold))
                            .foregroundColor(.white.opacity(0.72))
                        Spacer().frame(width: 14)
                    }
                }
                .frame(width: 124 * k, height: 30 * dp)
                .shadow(color: .black.opacity(0.38), radius: 4, x: 0, y: 2.5)
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .position(x: 271.0, y: 120.0)

            // 焦段圆钮：77 mm / 52 / 26（对应 3× / 2× / 1×），l0IO 垂直栈
            focalButton(mm: 77, factor: 3.0, showUnit: true)
                .position(x: 60.5 * k, y: 212 * k - 42 * dp * 1.052)
            focalButton(mm: 52, factor: 2.0, showUnit: false)
                .position(x: 60.5 * k, y: 212 * k)
            focalButton(mm: 26, factor: 1.0, showUnit: false)
                .position(x: 60.5 * k, y: 212 * k + 42 * dp * 1.052)

            // 红点录像键（IlO0l：38 网格视框，实际可见外径 38 网格 − 6dp）
            Button {
                if app.settings.mode == .liveArt {
                    app.selectMode(.normal)
                } else {
                    app.selectMode(.liveArt)
                    app.showToast("红点录像键 · 已切换 LUNA 动态照片")
                }
            } label: {
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: [Color(hex: 0x5D5C60), Color(hex: 0x39383B)],
                                             startPoint: .top, endPoint: .bottom))
                    Circle()
                        .stroke(Color.white.opacity(0.16), lineWidth: 1.2 * dp)
                    Circle()
                        .fill(Color(hex: 0x161517))
                        .frame(width: 0.62 * (38 * k - 6 * dp), height: 0.62 * (38 * k - 6 * dp))
                    Circle()
                        .fill(app.settings.mode == .liveArt ? Color(hex: 0xFF3B30) : Color(hex: 0x9A1B1B))
                        .frame(width: 0.30 * (38 * k - 6 * dp), height: 0.30 * (38 * k - 6 * dp))
                        .shadow(color: (app.settings.mode == .liveArt ? Color(hex: 0xFF3B30) : Color(hex: 0x9A1B1B)).opacity(0.55), radius: 1.5)
                    Circle()
                        .fill(Color.white.opacity(0.10))
                        .frame(width: 0.08 * (38 * k - 6 * dp), height: 0.08 * (38 * k - 6 * dp))
                        .offset(x: -0.09 * (38 * k - 6 * dp), y: -0.10 * (38 * k - 6 * dp))
                }
                .frame(width: 38 * k - 6 * dp, height: 38 * k - 6 * dp)
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .position(x: 242.8, y: 290.0)

            // X2D II 压印（原版 x2d_engrave 素材）：严格按安卓双 Paint 叠加
            // 下层白色 0.235 偏移 +0.9dp 作凹刻高光，上层黑色 0.77
            Group {
                if let engrave = UIImage(named: "x2d_engrave") {
                    ZStack {
                        Image(uiImage: engrave)
                            .resizable()
                            .renderingMode(.template)
                            .foregroundColor(Color.white.opacity(0.24))
                            .aspectRatio(contentMode: .fit)
                            .offset(x: 0.9 * dp, y: 0.9 * dp)
                        Image(uiImage: engrave)
                            .resizable()
                            .renderingMode(.template)
                            .foregroundColor(Color.black.opacity(0.78))
                            .aspectRatio(contentMode: .fit)
                    }
                    .frame(width: 92 * k, height: (110.0 / 132.0) * 92 * k)
                }
            }
            .position(x: 163.0, y: 417.6)

            // 原版金色 H 快门（x2d_shutter 素材）：安卓 f33 = 96/0.92 网格 = 124.0 design
            Button {
                app.shutterPressed()
            } label: {
                ZStack {
                    if let shutter = UIImage(named: "x2d_shutter") {
                        Image(uiImage: shutter)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 114.0, height: 114.0)
                    } else {
                        Circle()
                            .fill(RadialGradient(colors: [Color(hex: 0xFFD27A), Color(hex: 0xFF9A2E), Color(hex: 0xB74E02)],
                                                 center: .init(x: 0.35, y: 0.3), startRadius: 2, endRadius: 62))
                            .frame(width: 102, height: 102)
                        Image(systemName: "h.circle.fill")
                            .font(.system(size: 40, weight: .bold))
                            .foregroundColor(.black.opacity(0.5))
                    }
                    if app.isBusy {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .tint(.white)
                            .padding(10)
                            .background(Circle().fill(Color.black.opacity(0.55)))
                    }
                }
                .frame(width: 132, height: 132)
                .contentShape(Circle())
            }
            .buttonStyle(ShutterPressStyle())
            .position(x: 314.7, y: 351.0)
        }
        .frame(width: gripW, height: gripH, alignment: .topLeading)
    }

    // MARK: 横向 EV 刻度条（IlO00 真实算法：角度步进 8°、cos^1.25 边缘淡出、中心暗胶囊 + 固定橙三角）

    private var evTickBar: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            ZStack {
                Canvas { context, sz in
                    let rect = CGRect(x: 1.5, y: 1.5, width: sz.width - 3, height: sz.height - 3)
                    let capsule = Path(roundedRect: rect, cornerRadius: rect.height / 2)
                    context.fill(capsule, with: .linearGradient(
                        Gradient(stops: [
                            .init(color: Color(hex: 0x333234), location: 0.0),
                            .init(color: Color(hex: 0x454446), location: 0.45),
                            .init(color: Color(hex: 0x2A292B), location: 1.0)
                        ]),
                        startPoint: CGPoint(x: 0, y: rect.minY),
                        endPoint: CGPoint(x: 0, y: rect.maxY)))
                    context.stroke(capsule, with: .color(Color.white.opacity(0.16)), lineWidth: 1.2)

                    // 刻度：裁剪到胶囊内部
                    var tickCtx = context
                    tickCtx.clip(to: capsule)
                    let cx = rect.midX
                    let halfW = rect.width / 2 - 9 * dp
                    let shift = CGFloat(app.ev) * 6.0
                    var deg: CGFloat = -84 + shift.truncatingRemainder(dividingBy: 8.0)
                    while deg <= 84 {
                        let rad = deg * .pi / 180
                        let c = cos(rad)
                        if c > 0.08 {
                            let x = cx + sin(rad) * halfW
                            let alpha = min(1.0, max(0.0, pow(c, 1.25) * 195 + 60) / 255.0)
                            // IlO00: I0lO.Ill(1, cos, 3.5dp, 5dp) → 中心 3.5dp、边缘 5dp 内缩
                            let inset = 5 * dp - (1 - c) * 1.5 * dp
                            let lw = pow(c, 0.2) * 3.3 * dp
                            var p = Path()
                            p.move(to: CGPoint(x: x, y: rect.minY + inset))
                            p.addLine(to: CGPoint(x: x, y: rect.maxY - inset))
                            tickCtx.stroke(p, with: .color(.white.opacity(Double(alpha))),
                                           style: StrokeStyle(lineWidth: lw, lineCap: .round))
                        }
                        deg += 8
                    }
                    // 安卓原版线性高光：两端 0xE6000000 暗角 + 30%~48% 白色镜面高光带
                    tickCtx.fill(Path(rect), with: .linearGradient(
                        Gradient(stops: [
                            .init(color: Color.black.opacity(0.90), location: 0.0),
                            .init(color: .clear, location: 0.22),
                            .init(color: .clear, location: 0.78),
                            .init(color: Color.black.opacity(0.90), location: 1.0)
                        ]),
                        startPoint: CGPoint(x: rect.minX, y: rect.midY),
                        endPoint: CGPoint(x: rect.maxX, y: rect.midY)))
                    tickCtx.fill(Path(rect), with: .linearGradient(
                        Gradient(stops: [
                            .init(color: Color.clear, location: 0.0),
                            .init(color: Color.black.opacity(0.153), location: 0.5),
                            .init(color: Color.clear, location: 1.0)
                        ]),
                        startPoint: CGPoint(x: rect.minX + rect.width * 0.30, y: rect.midY),
                        endPoint: CGPoint(x: rect.minX + rect.width * 0.48, y: rect.midY)))
                }

                // EV 胶囊（中央黑底）：高度 20dp，圆角 10dp
                Text("EV")
                    .font(.system(size: 10.5 * dp, weight: .bold))
                    .tracking(0.8)
                    .foregroundColor(.white)
                    .frame(width: 44, height: 20 * dp)
                    .background(RoundedRectangle(cornerRadius: 10 * dp, style: .continuous)
                        .fill(Color(hex: 0x0B0C0D).opacity(0.94)))
                    .overlay(RoundedRectangle(cornerRadius: 10 * dp, style: .continuous)
                        .stroke(Color.white.opacity(0.22), lineWidth: 0.8))
                    .position(x: w / 2, y: h / 2)

                // 顶部橙色三角指针（安卓固定在刻度条中心）
                DownTriangle()
                    .fill(HKColor.orange)
                    .frame(width: 8 * dp, height: 5 * dp)
                    .position(x: w / 2, y: 4.5 * dp)
            }
            .contentShape(Capsule())
            .gesture(
                DragGesture(minimumDistance: 1)
                    .onChanged { value in
                        if evDragStart == nil { evDragStart = app.ev }
                        let base = evDragStart ?? app.ev
                        app.setEV(base + Double(value.translation.width / 42.0))
                    }
                    .onEnded { _ in evDragStart = nil }
            )
        }
    }

    // MARK: 焦段圆钮（l0IO X2D 样式：33dp 圆 + 42dp 行距 + 橙环）

    private func focalButton(mm: Int, factor: Double, showUnit: Bool) -> some View {
        let selected = abs(app.zoomFactor - factor) < 0.2
        return Button {
            app.setZoomPreset(factor)
        } label: {
            ZStack {
                Circle()
                    .fill(Color(hex: 0x3F3F40))
                    .shadow(color: .black.opacity(0.55), radius: 3, x: 0, y: 2.5 * dp)
                Circle()
                    .stroke(selected ? HKColor.orange : Color(hex: 0x8C5A32).opacity(0.82),
                            lineWidth: (selected ? 2.2 * dp : 1.0 * dp) * 1.052)
                if showUnit {
                    VStack(spacing: -1.0) {
                        Text("\(mm)")
                            .font(.system(size: 11.0 * dp * 1.052, weight: .bold))
                        Text("mm")
                            .font(.system(size: 8.0 * dp * 1.052, weight: .regular))
                    }
                    .foregroundColor(HKColor.orange)
                    .offset(y: -1 * dp)
                } else {
                    Text("\(mm)")
                        .font(.system(size: 11.0 * dp * 1.052, weight: .bold))
                        .foregroundColor(Color(hex: 0xE8E8EA))
                        .offset(y: 2 * dp)
                }
            }
            .frame(width: 33 * dp * 1.052, height: 33 * dp * 1.052)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 光圈图标（IlOOO：38 网格圆 + 六叶片）

private struct ApertureGlyph: View {
    var body: some View {
        Canvas { context, sz in
            let w = sz.width
            let h = sz.height
            let c = CGPoint(x: w / 2, y: h / 2)
            let dp: CGFloat = 1.375
            let R = min(w, h) / 2 - 1.5 * dp
            let outerRect = CGRect(x: c.x - R, y: c.y - R, width: 2 * R, height: 2 * R)
            let outer = Path(ellipseIn: outerRect)
            context.fill(outer, with: .color(Color(hex: 0x141416)))
            context.stroke(outer, with: .color(Color.white.opacity(0.46)), lineWidth: 1.15 * dp)

            let r2 = R * 0.56
            let ring = Path(ellipseIn: CGRect(x: c.x - r2, y: c.y - r2, width: 2 * r2, height: 2 * r2))
            context.stroke(ring, with: .color(Color.white.opacity(0.74)), lineWidth: 1.25 * dp)

            let fIO = r2 * 0.30
            let radians: CGFloat = 0.0
            for i in 0..<6 {
                let ang = CGFloat(i) * (.pi / 3) + radians
                let p0 = CGPoint(x: c.x + cos(ang) * fIO, y: c.y + sin(ang) * fIO)
                let dir = ang + .pi / 2
                let len = sqrt(max(0, r2 * r2 - fIO * fIO))
                let p1 = CGPoint(x: p0.x + cos(dir) * len, y: p0.y + sin(dir) * len)
                var p = Path()
                p.move(to: p0)
                p.addLine(to: p1)
                context.stroke(p, with: .color(Color.white.opacity(0.88)),
                               style: StrokeStyle(lineWidth: 1.15 * dp, lineCap: .round))
            }
        }
    }
}

// MARK: - 小组件：胶囊按键 / 三环 / 电池 / 信号条 / 三角

private struct SideCapsuleButton<Content: View>: View {
    let height: CGFloat
    let action: () -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(LinearGradient(colors: [Color(hex: 0x3E4044), Color(hex: 0x25272A), Color(hex: 0x17181B)],
                                         startPoint: .top, endPoint: .bottom))
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(Color.white.opacity(0.16), lineWidth: 1.1)
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(LinearGradient(colors: [Color.white.opacity(0.22), Color.clear],
                                           startPoint: .top, endPoint: .bottom), lineWidth: 0.8)
                    .padding(1.2)
                content()
            }
            .frame(width: 41.25, height: height)
            .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct TripleRingIcon: View {
    var body: some View {
        Canvas { context, sz in
            // 安卓 IlO1O shape0：底部两圆 + 顶部一圆交叠
            let r = sz.height * 0.25
            let cx = sz.width / 2
            let cy = sz.height / 2
            let dx = 0.72 * r
            let centers = [CGPoint(x: cx - dx, y: cy + 0.5 * r),
                           CGPoint(x: cx + dx, y: cy + 0.5 * r),
                           CGPoint(x: cx, y: cy - 0.78 * r)]
            for c in centers {
                let rect = CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)
                context.stroke(Path(ellipseIn: rect), with: .color(.white.opacity(0.95)), lineWidth: 2.2)
            }
        }
    }
}

private struct SignalBarsIcon: View {
    var body: some View {
        Canvas { context, sz in
            let heights: [CGFloat] = [0.35, 0.62, 1.0]
            let bw: CGFloat = 2.4
            let gap: CGFloat = 1.6
            for (i, h) in heights.enumerated() {
                let x = CGFloat(i) * (bw + gap)
                let rect = CGRect(x: x, y: sz.height * (1 - h), width: bw, height: sz.height * h)
                context.fill(Path(roundedRect: rect, cornerRadius: 0.8), with: .color(.white.opacity(0.95)))
            }
        }
    }
}

private struct BatteryGlyph: View {
    let level: CGFloat

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(Color.white.opacity(0.9), lineWidth: 1.3)
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(Color.white.opacity(0.92))
                    .frame(width: max(2, (w - 6) * level), height: h - 6)
                    .offset(x: 3)
                RoundedRectangle(cornerRadius: 1)
                    .fill(Color.white.opacity(0.9))
                    .frame(width: 2.2, height: h * 0.42)
                    .offset(x: w + 1.5)
            }
        }
    }
}

private struct DownTriangle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

// MARK: - 原版皮革贴图平铺（复刻安卓 BitmapShader TileMode.MIRROR）

struct MirroredLeatherView: UIViewRepresentable {
    let imageName: String
    let tileSize: CGSize

    func makeUIView(context: Context) -> LeatherTiledUIView {
        let v = LeatherTiledUIView()
        v.backgroundColor = .clear
        v.isOpaque = false
        v.contentMode = .redraw
        v.image = UIImage(named: imageName)
        v.tileSize = tileSize
        return v
    }

    func updateUIView(_ uiView: LeatherTiledUIView, context: Context) {
        uiView.image = UIImage(named: imageName)
        uiView.tileSize = tileSize
        uiView.setNeedsDisplay()
    }
}

final class LeatherTiledUIView: UIView {
    var image: UIImage? { didSet { setNeedsDisplay() } }
    var tileSize: CGSize = CGSize(width: 225, height: 117) { didSet { setNeedsDisplay() } }

    override func draw(_ rect: CGRect) {
        guard let cg = image?.cgImage, let ctx = UIGraphicsGetCurrentContext() else { return }
        let tw = max(1, tileSize.width)
        let th = max(1, tileSize.height)
        let cols = Int(ceil(bounds.width / tw))
        let rows = Int(ceil(bounds.height / th))
        for r in 0..<rows {
            for c in 0..<cols {
                let x = CGFloat(c) * tw
                let y = CGFloat(r) * th
                ctx.saveGState()
                ctx.translateBy(x: x + (c % 2 == 1 ? tw : 0), y: y + (r % 2 == 1 ? th : 0))
                ctx.scaleBy(x: c % 2 == 1 ? -1 : 1, y: r % 2 == 1 ? -1 : 1)
                ctx.draw(cg, in: CGRect(x: 0, y: 0, width: tw, height: th))
                ctx.restoreGState()
            }
        }
    }
}

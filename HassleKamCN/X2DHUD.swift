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
        // 机身矩形：画布坐标 x 59...730, y 17...522（671×505）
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

                // 取景画面 + 屏内信息叠层（local 基坐标系：屏总成）
                ZStack(alignment: .topLeading) {
                    ViewfinderWindow(corner: 6, showGrid: app.settings.gridEnabled)
                        .frame(width: 572, height: 424)
                    X2DScreenOverlay(size: CGSize(width: 572, height: 424))
                }
                .frame(width: 572, height: 424, alignment: .topLeading)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .offset(x: 6, y: 6)

                // 高光扫边
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(
                        LinearGradient(colors: [Color.white.opacity(0.14), Color.clear, Color.black.opacity(0.4)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 1.2
                    )
            }
            .frame(width: 584, height: 475)
            .offset(x: 14, y: 18)

            // 底部黑条里的 HASSELBLAD 原版字标
            Group {
                if let mark = BrandAssets.wordmarkWhite {
                    Image(uiImage: mark)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 336)
                        .opacity(0.95)
                } else {
                    Text("H A S S E L B L A D")
                        .font(.custom("TimesNewRomanPS-BoldItalicMT", size: 21))
                        .kerning(3.4)
                        .foregroundColor(.white.opacity(0.95))
                }
            }
            .frame(width: 584, height: 42)
            .position(x: 14 + 292, y: 18 + 475 - 21)

            // 机身右侧按键列（位于屏幕右边框与机身边缘之间）
            sideButtonColumn
                .frame(width: 52)
                .position(x: 637, y: 247)

            // 底部指示灯白点
            Circle()
                .fill(Color.white.opacity(0.85))
                .frame(width: 8, height: 8)
                .position(x: 637, y: 480)
        }
        .frame(width: 671, height: 505)
        .position(x: 394.5, y: 269.5)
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
        VStack(spacing: 12) {
            // 1. D-LUT / 色彩（带「新」角标）
            SideCapsuleButton(height: 88, action: { app.sideNewBadgeVisible = false; app.togglePanel(.palette) }) {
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
            SideCapsuleButton(height: 88, action: { app.togglePanel(.settings) }) {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white.opacity(0.9))
            }

            // 3. 相册缩略图 + 播放
            SideCapsuleButton(height: 86, action: {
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

            // 4. 竖排 X2D II（切换回 XPAN 皮肤）
            SideCapsuleButton(height: 96, action: { app.selectSkin(.xpan) }) {
                Text("X2D II")
                    .font(.custom("XPANMech-Medium", size: 11))
                    .foregroundColor(HKColor.orange)
                    .rotationEffect(.degrees(-90))
                    .fixedSize()
            }
        }
        .frame(width: 52)
    }

    // MARK: 握柄（原版皮革贴图 + 按键）

    private var grip: some View {
        // 握柄矩形：画布坐标 x 750...1180, y 16...522（430×506）
        ZStack(alignment: .topLeading) {
            // 皮革底：严格按安卓 BitmapShader(MIRROR) 平铺原版 x2d_leather 贴图
            // （原图 500×260 px，Shader 缩放 0.9；本设计画布为实拍 1/2 比例 → 平铺块 225×117）
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color(hex: 0x1F1F21))
                MirroredLeatherView(imageName: "x2d_leather", tileSize: CGSize(width: 225, height: 117))
                    .frame(width: 430, height: 506)
                // 轻微上缘受光 / 底部压暗，保留原版贴图亮度（均值约 52）
                RadialGradient(colors: [Color.white.opacity(0.07), Color.clear],
                               center: UnitPoint(x: 0.56, y: 0.30),
                               startRadius: 10, endRadius: 230)
                    .blendMode(.screen)
                LinearGradient(colors: [Color.white.opacity(0.03), Color.clear, Color.black.opacity(0.16)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                if app.settings.bodyGreen {
                    Color(hex: 0x4B5A41).opacity(0.20)
                }
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(gripStroke, lineWidth: 1.2)
            }
            .frame(width: 430, height: 506)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

            X2DGripControls()
        }
        .frame(width: 430, height: 506)
        .position(x: 965, y: 269)
        .shadow(color: .black.opacity(0.45), radius: 12, x: 4, y: 8)
    }
}

// MARK: - 屏内信息叠层（取景框 572×424 局部坐标）

private struct X2DScreenOverlay: View {
    @EnvironmentObject var app: AppState
    let size: CGSize

    private var vw: CGFloat { size.width }
    private var vh: CGFloat { size.height }

    private var batteryLevel: CGFloat {
        UIDevice.current.isBatteryMonitoringEnabled = true
        let lvl = CGFloat(UIDevice.current.batteryLevel)
        return lvl < 0 ? 0.78 : max(0.05, min(1.0, lvl))
    }

    private var isoText: String {
        String(format: "ISO %.0f", app.engine.currentISO)
    }

    private var shutterText: String {
        app.engine.currentShutterText
    }

    private var apertureText: String {
        String(format: "f/%.1f", app.engine.currentAperture)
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

            // 右上：ISO
            Text(isoText)
                .font(.custom("XPANMech-Medium", size: 15))
                .foregroundColor(.white.opacity(0.95))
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
                .position(x: 22, y: 396)

            Text(abs(app.ev) < 0.05 ? "0.0" : String(format: "%.1f", app.ev))
                .font(.custom("XPANMech-Medium", size: 13))
                .foregroundColor(.white.opacity(0.92))
                .frame(width: 46, alignment: .leading)
                .position(x: 68, y: 398)

            // 底部：横向滑轨（拖动调 EV）
            X2DHorizontalEVSlider(width: 210)
                .frame(width: 230, height: 58)
                .position(x: 246, y: 352)

            Text(apertureText)
                .font(.custom("XPANMech-Medium", size: 13))
                .foregroundColor(.white.opacity(0.92))
                .position(x: 222, y: 378)

            Text(shutterText)
                .font(.custom("XPANMech-Medium", size: 13))
                .foregroundColor(.white.opacity(0.92))
                .position(x: 330, y: 378)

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
                .position(x: vw - 54, y: 398)
        }
        .frame(width: vw, height: vh, alignment: .topLeading)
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

    var body: some View {
        ZStack(alignment: .topLeading) {
            // 顶部左：LUT 圆钮
            Button {
                app.togglePanel(.palette)
            } label: {
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: [Color(hex: 0x3B3D42), Color(hex: 0x18191C)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                    Circle().stroke(Color.white.opacity(0.35), lineWidth: 1.2)
                    Text("LUT")
                        .font(.custom("XPANMech-Medium", size: 12))
                        .foregroundColor(.white.opacity(0.95))
                }
                .frame(width: 50, height: 50)
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .position(x: 46, y: 74)

            // 顶部中：横向 EV 刻度条（可左右拖动）
            evTickBar
                .frame(width: 267, height: 52)
                .position(x: 211.5, y: 74)

            // 顶部右：光圈花形圆钮
            Button {
                app.togglePanel(.settings)
            } label: {
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: [Color(hex: 0x3B3D42), Color(hex: 0x18191C)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                    Circle().stroke(Color.white.opacity(0.35), lineWidth: 1.2)
                    Image(systemName: "camera.aperture")
                        .font(.system(size: 21, weight: .semibold))
                        .foregroundColor(.white.opacity(0.95))
                }
                .frame(width: 50, height: 50)
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .position(x: 385, y: 74)

            // 模式下拉胶囊
            Button {
                app.togglePanel(.mode)
            } label: {
                HStack(spacing: 6) {
                    Spacer(minLength: 0)
                    Text(app.settings.mode.shortTitle)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(.white.opacity(0.95))
                        .lineLimit(1)
                    Image(systemName: "arrowtriangle.down.fill")
                        .font(.system(size: 6.5, weight: .bold))
                        .foregroundColor(.white.opacity(0.75))
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .frame(width: 152, height: 34)
                .background(Capsule(style: .continuous).fill(Color(hex: 0x1B1D20).opacity(0.86)))
                .overlay(Capsule(style: .continuous).stroke(Color.white.opacity(0.22), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .position(x: 265, y: 128)

            // 焦段圆钮：77 mm / 52 / 26（分别对应 3× / 2× / 1×）
            focalButton(mm: 77, factor: 3.0, showUnit: true)
                .position(x: 70, y: 194)
            focalButton(mm: 52, factor: 2.0, showUnit: false)
                .position(x: 70, y: 250)
            focalButton(mm: 26, factor: 1.0, showUnit: false)
                .position(x: 70, y: 306)

            // 红点录像键：切到 LUNA 动态照片模式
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
                        .fill(LinearGradient(colors: [Color(hex: 0x33363A), Color(hex: 0x141517)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                    Circle().stroke(Color.white.opacity(0.28), lineWidth: 1)
                    Circle()
                        .fill(app.settings.mode == .liveArt ? Color(hex: 0xFF3B30) : Color(hex: 0xC9302C))
                        .frame(width: 6, height: 6)
                        .shadow(color: Color(hex: 0xFF3B30).opacity(0.8), radius: 3)
                }
                .frame(width: 32, height: 32)
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .position(x: 243, y: 304)

            // X2D II 压印（原版 x2d_engrave 素材）：严格按安卓双 Paint 叠加
            // 下层白色 0.235 偏移 +1.1 作凹刻高光，上层黑色 0.77（PorterDuff SRC_IN）
            Group {
                if let engrave = UIImage(named: "x2d_engrave") {
                    ZStack {
                        Image(uiImage: engrave)
                            .resizable()
                            .renderingMode(.template)
                            .foregroundColor(Color.white.opacity(0.24))
                            .aspectRatio(contentMode: .fit)
                            .offset(x: 1.1, y: 1.1)
                        Image(uiImage: engrave)
                            .resizable()
                            .renderingMode(.template)
                            .foregroundColor(Color.black.opacity(0.78))
                            .aspectRatio(contentMode: .fit)
                    }
                    .frame(width: 109, height: 91)
                }
            }
            .position(x: 164, y: 418)

            // 原版金色 H 快门（x2d_shutter 素材）
            Button {
                app.shutterPressed()
            } label: {
                ZStack {
                    if let shutter = UIImage(named: "x2d_shutter") {
                        Image(uiImage: shutter)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 138, height: 138)
                    } else {
                        Circle()
                            .fill(RadialGradient(colors: [Color(hex: 0xFFD27A), Color(hex: 0xFF9A2E), Color(hex: 0xB74E02)],
                                                 center: .init(x: 0.35, y: 0.3), startRadius: 2, endRadius: 70))
                            .frame(width: 124, height: 124)
                        Image(systemName: "h.circle.fill")
                            .font(.system(size: 44, weight: .bold))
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
                .frame(width: 142, height: 142)
                .contentShape(Circle())
            }
            .buttonStyle(ShutterPressStyle())
            .position(x: 312, y: 384)
        }
        .frame(width: 430, height: 506, alignment: .topLeading)
    }

    // MARK: 横向 EV 刻度条

    private var evTickBar: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            let span = w - 32
            let pointerX = w / 2 + CGFloat(max(-2.0, min(2.0, app.ev)) / 2.0) * (span * 0.30)
            ZStack(alignment: .topLeading) {
                Capsule(style: .continuous)
                    .fill(Color(hex: 0x17181B).opacity(0.82))
                Capsule(style: .continuous)
                    .stroke(Color.white.opacity(0.28), lineWidth: 1)

                Canvas { context, sz in
                    let count = 27
                    let pad: CGFloat = 12
                    let usable = sz.width - pad * 2
                    for i in 0..<count {
                        let x = pad + usable * CGFloat(i) / CGFloat(count - 1)
                        let dist = abs(i - count / 2)
                        let tickH: CGFloat = dist < 4 ? 24 : (dist < 8 ? 18 : 11)
                        var p = Path()
                        p.move(to: CGPoint(x: x, y: sz.height / 2 - tickH / 2))
                        p.addLine(to: CGPoint(x: x, y: sz.height / 2 + tickH / 2))
                        let near = abs(CGFloat(i) / CGFloat(count - 1) - 0.5 + CGFloat(app.ev) / 2.0 * 0.30) < 0.10
                        context.stroke(p, with: .color(.white.opacity(near ? 0.95 : 0.62)),
                                       style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
                    }
                }

                // EV 胶囊（中央黑底）
                Text("EV")
                    .font(.custom("XPANMech-Medium", size: 11))
                    .foregroundColor(.white)
                    .frame(width: 40, height: 26)
                    .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color(hex: 0x0B0C0D)))
                    .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(Color.white.opacity(0.22), lineWidth: 0.8))
                    .position(x: w / 2, y: h / 2)

                // 顶部橙色三角指针
                DownTriangle()
                    .fill(HKColor.orange)
                    .frame(width: 11, height: 6)
                    .position(x: min(max(pointerX, 16), w - 16), y: -1)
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

    // MARK: 焦段圆钮

    private func focalButton(mm: Int, factor: Double, showUnit: Bool) -> some View {
        let selected = abs(app.zoomFactor - factor) < 0.2
        return Button {
            app.setZoomPreset(factor)
        } label: {
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: [Color(hex: 0x36393D), Color(hex: 0x161719)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                Circle()
                    .stroke(selected ? HKColor.orange : Color.white.opacity(0.26), lineWidth: selected ? 2.2 : 1.2)
                VStack(spacing: -1) {
                    Text("\(mm)")
                        .font(.custom("XPANMech-Medium", size: showUnit ? 17 : 15))
                    if showUnit {
                        Text("mm")
                            .font(.custom("XPANMech-Medium", size: 8))
                    }
                }
                .foregroundColor(selected ? HKColor.orange : .white.opacity(0.92))
            }
            .frame(width: 56, height: 56)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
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
                RoundedRectangle(cornerRadius: 17, style: .continuous)
                    .fill(LinearGradient(colors: [Color(hex: 0x46494E), Color(hex: 0x232528), Color(hex: 0x17181B)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                RoundedRectangle(cornerRadius: 17, style: .continuous)
                    .stroke(
                        LinearGradient(colors: [Color.white.opacity(0.34), Color.white.opacity(0.08)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 1
                    )
                content()
            }
            .frame(width: 52, height: height)
            .contentShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct TripleRingIcon: View {
    var body: some View {
        Canvas { context, sz in
            let r = sz.height * 0.30
            let cy = sz.height / 2
            let centers = [CGPoint(x: sz.width * 0.28, y: cy),
                           CGPoint(x: sz.width * 0.50, y: cy),
                           CGPoint(x: sz.width * 0.72, y: cy)]
            for c in centers {
                let rect = CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)
                context.stroke(Path(ellipseIn: rect), with: .color(.white.opacity(0.92)), lineWidth: 1.4)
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
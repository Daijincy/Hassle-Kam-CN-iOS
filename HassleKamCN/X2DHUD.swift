import SwiftUI
import UIKit

// MARK: - X2D II 中画幅机身界面（复刻安卓版相机皮肤模式）

struct X2DHUD: View {
    @EnvironmentObject var app: AppState
    @StateObject private var motion = MotionLevel()
    @State private var wheelDragStart: Double?
    let size: CGSize

    // 机身几何
    private var bodyRect: CGRect {
        let W = size.width
        let H = size.height
        return CGRect(x: W * 0.045, y: H * 0.055, width: W * 0.60, height: H * 0.89)
    }

    private var gripRect: CGRect {
        let b = bodyRect
        return CGRect(x: b.maxX - 3, y: b.minY, width: size.width * 0.275, height: b.height)
    }

    private var bezelRect: CGRect {
        bodyRect.insetBy(dx: 11, dy: 11)
    }

    /// 机身屏幕内的取景区域（保持当前画幅比例）
    private var previewRect: CGRect {
        let inner = bezelRect.insetBy(dx: 9, dy: 9)
        let wordH: CGFloat = 22
        let availW = inner.width
        let availH = inner.height - wordH
        let aspect = app.currentAspect
        var pw = availW
        var ph = pw / aspect
        if ph > availH {
            ph = availH
            pw = ph * aspect
        }
        return CGRect(x: inner.midX - pw / 2.0, y: inner.minY + (availH - ph) / 2.0, width: pw, height: ph)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            bodyLayer
            screenTopLayer
            screenBottomLayer
            pendingLayer
            gripLayer
        }
        .frame(width: size.width, height: size.height)
    }

    // MARK: 机身与屏幕层

    private var bodyLayer: some View {
        ZStack(alignment: .topLeading) {
            Color(hex: 0x131416)
            if app.settings.bodyGreen {
                RadialGradient(colors: [Color(hex: 0x263024), Color(hex: 0x131416)], center: .center, startRadius: 40, endRadius: size.width * 0.7)
            }

            // 相机主机身（屏侧）
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(bodyGradient)
                .frame(width: bodyRect.width, height: bodyRect.height)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(gripStroke, lineWidth: 1.2)
                )
                .shadow(color: .black.opacity(0.6), radius: 14, x: 0, y: 8)
                .position(x: bodyRect.midX, y: bodyRect.midY)

            // 屏幕外框
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(hex: 0x060708))
                .frame(width: bezelRect.width, height: bezelRect.height)
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.white.opacity(0.10), lineWidth: 1)
                )
                .position(x: bezelRect.midX, y: bezelRect.midY)

            // 屏内实时取景
            ViewfinderWindow(corner: 3, showGrid: app.settings.gridEnabled)
                .frame(width: previewRect.width, height: previewRect.height)
                .position(x: previewRect.midX, y: previewRect.midY)

            // 屏幕下方 HASSELBLAD 铭文（原版字标，暗底保持白色）
            if let mark = BrandAssets.wordmarkWhite {
                Image(uiImage: mark)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(height: 9.5)
                    .opacity(0.5)
                    .position(x: bezelRect.midX, y: bezelRect.maxY - 15)
            } else {
                Text("H A S S E L B L A D")
                    .font(.custom("TimesNewRomanPSMT", size: 9.5))
                    .kerning(1.6)
                    .foregroundColor(Color.white.opacity(0.5))
                    .position(x: bezelRect.midX, y: bezelRect.maxY - 15)
            }

            // 水平仪（屏内底部）
            if app.settings.levelEnabled && !app.engine.usingSample {
                LevelIndicator(motion: motion, width: min(110, previewRect.width * 0.28))
                    .position(x: previewRect.midX, y: previewRect.maxY - 13)
            }
        }
        .frame(width: size.width, height: size.height)
    }

    // MARK: 屏内顶部控件（缩略图 / 返回 XPAN / 设置）

    private var screenTopLayer: some View {
        HStack(spacing: 6) {
            ThumbButton(size: 30)
            Button {
                app.selectSkin(.xpan)
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: "chevron.left").font(.system(size: 8, weight: .bold))
                    Text("XPAN").font(.system(size: 9.5, weight: .bold, design: .monospaced)).kerning(0.6)
                }
                .foregroundColor(HKColor.orange)
                .padding(.horizontal, 9)
                .frame(height: 24)
                .background(Capsule().fill(Color.black.opacity(0.55)))
                .overlay(Capsule().stroke(HKColor.orange.opacity(0.7), lineWidth: 0.8))
            }
            .buttonStyle(.plain)
            Spacer(minLength: 0)
            CircleIconButton(system: "gearshape.fill", size: 28) {
                app.togglePanel(.settings)
            }
        }
        .frame(width: previewRect.width - 14, height: 30)
        .position(x: previewRect.midX, y: previewRect.minY + 20)
    }

    // MARK: 屏内底部控件（模式 / 变焦 / 滤镜）

    private var screenBottomLayer: some View {
        HStack(spacing: 6) {
            ModeChipButton()
            Spacer(minLength: 0)
            Button {
                app.toggleZoom()
            } label: {
                Text(app.zoomFactor < 1.05 ? "1×" : String(format: "%.0f×", app.zoomFactor))
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundColor(app.zoomFactor > 1.05 ? HKColor.orange : .white)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Color.black.opacity(0.55)))
                    .overlay(Circle().stroke(Color.white.opacity(0.22), lineWidth: 0.8))
            }
            .buttonStyle(.plain)
            FilterChipButton(width: min(84, previewRect.width * 0.3))
        }
        .frame(width: previewRect.width - 14, height: 30)
        .position(x: previewRect.midX, y: previewRect.maxY - 19)
    }

    // MARK: 双重曝光提示

    @ViewBuilder
    private var pendingLayer: some View {
        if app.pendingFirstExposure != nil {
            Button {
                app.cancelDoubleExposure()
            } label: {
                Text("照片 1/2 · 拍第二张（点此取消）")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color.black.opacity(0.66)))
                    .overlay(Capsule().stroke(HKColor.orange.opacity(0.6), lineWidth: 0.8))
            }
            .buttonStyle(.plain)
            .position(x: previewRect.midX, y: previewRect.minY + 48)
        }
    }

    // MARK: 握柄与按键

    private var gripLayer: some View {
        ZStack(alignment: .topLeading) {
            gripView
            gripControls
        }
        .frame(width: size.width, height: size.height)
    }

    // MARK: 机身渐变与描边

    private var bodyGradient: LinearGradient {
        if app.settings.bodyGreen {
            return LinearGradient(colors: [Color(hex: 0x454F3F), Color(hex: 0x2C3328), Color(hex: 0x1D221B)],
                                  startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        return LinearGradient(colors: [Color(hex: 0x33353A), Color(hex: 0x212226), Color(hex: 0x17181B)],
                              startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private var gripStroke: Color {
        app.settings.bodyGreen ? Color(hex: 0x6E7D62).opacity(0.55) : Color.white.opacity(0.2)
    }

    // MARK: 握柄（皮革纹理）

    private var gripView: some View {
        let grip = gripRect
        return ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0x2B2D31), Color(hex: 0x18191C)],
                                     startPoint: .top, endPoint: .bottom))
            if let leather = UIImage(named: "x2d_leather") {
                Image(uiImage: leather)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: grip.width - 2, height: grip.height - 2)
                    .clipped()
                    .opacity(0.55)
                    .blendMode(.overlay)
            }
            // 高光与底色
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(colors: [Color.white.opacity(0.10), Color.clear, Color.black.opacity(0.42)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                )
            if app.settings.bodyGreen {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color(hex: 0x4B5A41).opacity(0.38))
            }
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(gripStroke, lineWidth: 1.2)
            // 握柄与屏幕之间的分界高光
            Rectangle()
                .fill(Color.white.opacity(0.10))
                .frame(width: 1.2, height: grip.height - 30)
                .position(x: 2, y: grip.height / 2)
        }
        .frame(width: grip.width, height: grip.height)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .position(x: grip.midX, y: grip.midY)
        .shadow(color: .black.opacity(0.55), radius: 12, x: 4, y: 8)
    }

    // MARK: 握柄按键布局

    private var gripControls: some View {
        let grip = gripRect
        let cx = grip.midX
        let modeY = grip.minY + grip.height * 0.27
        let filterY = modeY + 74
        let shutterY = grip.maxY - grip.height * 0.20

        return ZStack {
            // 顶部拨轮（上下拖动调 EV）
            wheelControl
                .position(x: cx, y: grip.minY + 42)

            // 模式按键
            gripRoundButton(symbol: "camera.aperture", label: app.settings.mode.shortTitle, size: 38) {
                app.togglePanel(.mode)
            }
            .position(x: cx, y: modeY)

            // 滤镜按键
            gripRoundButton(symbol: "camera.filters", label: app.settings.filter == .original ? "滤镜" : app.settings.filter.name, size: 38) {
                app.togglePanel(.palette)
            }
            .position(x: cx, y: filterY)

            // 橙色机械快门
            Button {
                app.shutterPressed()
            } label: {
                ZStack {
                    Circle()
                        .fill(Color.black.opacity(0.55))
                        .frame(width: 88, height: 88)
                    Circle()
                        .stroke(
                            LinearGradient(colors: [Color.white.opacity(0.5), Color.white.opacity(0.05)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            lineWidth: 2
                        )
                        .frame(width: 88, height: 88)
                    if let shutter = UIImage(named: "x2d_shutter") {
                        Image(uiImage: shutter)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 76, height: 76)
                    } else {
                        Circle()
                            .fill(
                                RadialGradient(colors: [Color(hex: 0xFFD27A), Color(hex: 0xFF8A1E), Color(hex: 0xB74E02)],
                                               center: .init(x: 0.35, y: 0.3), startRadius: 2, endRadius: 40)
                            )
                            .frame(width: 70, height: 70)
                        Image(systemName: "h.circle.fill")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundColor(.black.opacity(0.5))
                    }
                    if app.isBusy {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .tint(.white)
                            .scaleEffect(1.0)
                            .padding(8)
                            .background(Circle().fill(Color.black.opacity(0.55)))
                    }
                }
                .frame(width: 92, height: 92)
                .contentShape(Circle())
            }
            .buttonStyle(ShutterPressStyle())
            .position(x: cx, y: shutterY)

            // 拨轮旁的 EV 读数
            Text(String(format: "EV %+.1f", app.ev))
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundColor(HKColor.orange)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Capsule().fill(Color.black.opacity(0.5)))
                .position(x: cx + 48, y: grip.minY + 42)
        }
    }

    private var wheelControl: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(colors: [Color(hex: 0x3E4046), Color(hex: 0x202226), Color(hex: 0x101113)],
                                   center: .init(x: 0.4, y: 0.35), startRadius: 2, endRadius: 30)
                )
            Circle()
                .stroke(Color.white.opacity(0.25), lineWidth: 1.2)
            // 滚花刻度
            Canvas { context, sz in
                let c = CGPoint(x: sz.width / 2, y: sz.height / 2)
                let r1 = sz.width / 2 - 3
                let r2 = sz.width / 2 - 7
                var p = Path()
                for i in 0..<24 {
                    let a = Double(i) / 24.0 * Double.pi * 2.0
                    p.move(to: CGPoint(x: c.x + CGFloat(cos(a)) * r1, y: c.y + CGFloat(sin(a)) * r1))
                    p.addLine(to: CGPoint(x: c.x + CGFloat(cos(a)) * r2, y: c.y + CGFloat(sin(a)) * r2))
                }
                context.stroke(p, with: .color(.white.opacity(0.4)), lineWidth: 1)
            }
            Image(systemName: "plus.forwardslash.minus")
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.white.opacity(0.7))
        }
        .frame(width: 46, height: 46)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 1)
                .onChanged { value in
                    if wheelDragStart == nil { wheelDragStart = app.ev }
                    let base = wheelDragStart ?? app.ev
                    app.setEV(base - Double(value.translation.height) / 30.0)
                }
                .onEnded { _ in
                    wheelDragStart = nil
                }
        )
        .onTapGesture {
            app.setEV(0)
        }
    }

    private func gripRoundButton(symbol: String, label: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        VStack(spacing: 4) {
            Button(action: action) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(colors: [Color(hex: 0x44464C), Color(hex: 0x232428)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing)
                        )
                    Circle()
                        .stroke(Color.white.opacity(0.3), lineWidth: 1.2)
                    Image(systemName: symbol)
                        .font(.system(size: size * 0.42, weight: .semibold))
                        .foregroundColor(.white.opacity(0.88))
                }
                .frame(width: size, height: size)
                .contentShape(Circle())
            }
            .buttonStyle(.plain)

            Text(label)
                .font(.system(size: 8.5, weight: .medium))
                .foregroundColor(HKColor.textSecondary)
                .lineLimit(1)
                .frame(maxWidth: 76)
        }
    }
}
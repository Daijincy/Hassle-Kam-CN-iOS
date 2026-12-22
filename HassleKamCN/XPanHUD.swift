import SwiftUI
import UIKit

// MARK: - 取景视窗（实时预览 + 相框叠层 + 点按对焦）

/// 仅订阅预览帧通道的取景画面：30fps 的预览刷新只重绘本视图，不触发整个 HUD 刷新
struct PreviewFrameView: View {
    @ObservedObject var feed: PreviewFeed

    var body: some View {
        GeometryReader { g in
            if let img = feed.image {
                Image(uiImage: img)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: g.size.width, height: g.size.height)
                    .clipped()
            }
        }
    }
}

struct ViewfinderWindow: View {
    @EnvironmentObject var app: AppState
    let corner: CGFloat
    let showGrid: Bool
    var showOverlayChips: Bool = false

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .topLeading) {
                Color.black

                PreviewFrameView(feed: app.engine.preview)

                // 双重曝光：第一张半透明叠在取景画面上
                if let first = app.pendingFirstExposure {
                    Image(uiImage: first)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: g.size.width, height: g.size.height)
                        .clipped()
                        .opacity(0.45)
                }

                if showGrid {
                    GridOverlay()
                }

                // 仅在相机不可用且没有示例画面时提示；模拟器里已有 sample_xpan 示例画面，不再叠这行字（否则会盖住顶部控件）
                if app.engine.usingSample && app.engine.preview.image == nil {
                    Text(app.engine.authorized ? "正在启动相机…" : "示例画面 · 请在系统设置中允许访问相机")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.white.opacity(0.86))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.black.opacity(0.46)))
                        .padding(8)
                }

                if let fp = app.focusPoint {
                    FocusReticle()
                        .frame(width: 56, height: 56)
                        .position(x: fp.x * g.size.width, y: fp.y * g.size.height)
                        .id(app.focusTick)
                        .allowsHitTesting(false)
                }

                if app.shutterFlash {
                    Color.black.opacity(0.82)
                }
            }
            .frame(width: g.size.width, height: g.size.height)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onEnded { value in
                        guard g.size.width > 0, g.size.height > 0 else { return }
                        let loc = value.location
                        // 对焦框显示位置：取景框内的归一化坐标
                        let viewP = CGPoint(x: min(1, max(0, loc.x / g.size.width)),
                                            y: min(1, max(0, loc.y / g.size.height)))
                        // 传给相机的位置：按 preview 的 aspect-fill 居中等比裁切换算回画面坐标
                        var deviceP = viewP
                        if let img = app.engine.preview.image, img.size.width > 0, img.size.height > 0 {
                            let imgAspect = img.size.width / img.size.height
                            let viewAspect = g.size.width / g.size.height
                            var dispW = g.size.width
                            var dispH = g.size.height
                            if imgAspect > viewAspect {
                                dispW = g.size.height * imgAspect   // 画面更宽：按高度撑满，左右两侧被裁掉
                            } else {
                                dispH = g.size.width / imgAspect    // 画面更高：按宽度撑满，上下两侧被裁掉
                            }
                            let originX = (g.size.width - dispW) / 2.0
                            let originY = (g.size.height - dispH) / 2.0
                            let u = (loc.x - originX) / dispW
                            let v = (loc.y - originY) / dispH
                            deviceP = CGPoint(x: min(1, max(0, u)), y: min(1, max(0, v)))
                        }
                        app.handleTapFocus(at: viewP, devicePoint: deviceP)
                    }
            )
            .simultaneousGesture(
                MagnificationGesture()
                    .onEnded { value in
                        app.adjustZoom(by: Double(value - 1.0))
                    }
            )
        }
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .stroke(Color.white.opacity(0.16), lineWidth: 1)
        )
    }
}

// MARK: - 快门按钮（白色机械快门 / 橙色 X2D 快门）

struct ShutterButton: View {
    let diameter: CGFloat
    var orange: Bool = false
    var recording: Bool = false
    var busy: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.08))
                    .frame(width: diameter + 12, height: diameter + 12)
                Circle()
                    .stroke(Color.white.opacity(0.55), lineWidth: 2)
                    .frame(width: diameter, height: diameter)
                if orange {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [Color(hex: 0xFFD27A), Color(hex: 0xFF8A1E), Color(hex: 0xC05604)],
                                center: .init(x: 0.35, y: 0.3),
                                startRadius: 2,
                                endRadius: diameter * 0.7
                            )
                        )
                        .frame(width: diameter - 10, height: diameter - 10)
                    Image(systemName: "h.circle.fill")
                        .font(.system(size: diameter * 0.34, weight: .bold))
                        .foregroundColor(.black.opacity(0.55))
                } else {
                    Circle()
                        .fill(Color(hex: 0xF3F3F1))
                        .frame(width: diameter - 12, height: diameter - 12)
                    if busy {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .tint(.black.opacity(0.7))
                            .scaleEffect(0.8)
                    } else if recording {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(HKColor.danger)
                            .frame(width: diameter * 0.3, height: diameter * 0.3)
                    }
                }
            }
            .frame(width: diameter + 14, height: diameter + 14)
            .contentShape(Circle())
        }
        .buttonStyle(ShutterPressStyle())
    }
}

struct ShutterPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// 相册缩略图按钮
struct ThumbButton: View {
    @EnvironmentObject var app: AppState
    var size: CGFloat = 40

    var body: some View {
        Button {
            app.openPanel(.gallery)
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.white.opacity(0.07))
                if let img = app.lastPhoto {
                    Image(uiImage: img)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: size - 4, height: size - 4)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                } else {
                    Image(systemName: "photo.on.rectangle")
                        .font(.system(size: size * 0.42, weight: .semibold))
                        .foregroundColor(HKColor.textSecondary)
                }
            }
            .frame(width: size, height: size)
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color.white.opacity(0.3), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

/// 滤镜胶囊按钮（显示当前滤镜名）
struct FilterChipButton: View {
    @EnvironmentObject var app: AppState
    var width: CGFloat = 78

    var body: some View {
        Button {
            app.togglePanel(.palette)
        } label: {
            HStack(spacing: 3) {
                Text(app.settings.filter == .original ? "滤镜" : app.settings.filter.name)
                    .font(.system(size: 10.5, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
                Image(systemName: "chevron.down")
                    .font(.system(size: 7, weight: .bold))
            }
            .foregroundColor(app.settings.filter == .original ? HKColor.textPrimary : HKColor.orange)
            .padding(.horizontal, 8)
            .frame(width: width, height: 26)
            .background(Capsule().fill(Color.white.opacity(0.07)))
            .overlay(
                Capsule().stroke(app.settings.filter == .original ? Color.white.opacity(0.22) : HKColor.orange.opacity(0.85), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

/// 模式胶囊按钮（显示当前拍摄模式）
struct ModeChipButton: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        Button {
            app.togglePanel(.mode)
        } label: {
            HStack(spacing: 4) {
                Circle()
                    .fill(app.settings.mode == .normal ? HKColor.textSecondary : HKColor.orange)
                    .frame(width: 5, height: 5)
                Text(app.settings.mode.shortTitle)
                    .font(.system(size: 10.5, weight: .semibold))
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: 7, weight: .bold))
            }
            .foregroundColor(.white)
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(Capsule().fill(Color.black.opacity(0.55)))
            .overlay(Capsule().stroke(Color.white.opacity(0.2), lineWidth: 0.8))
        }
        .buttonStyle(.plain)
    }
}

/// 取景器内左侧 EV 刻度尺（上下拖动调整曝光补偿）
struct EVLadder: View {
    @EnvironmentObject var app: AppState
    @State private var dragStart: Double?

    var body: some View {
        VStack(spacing: 2) {
            Text(String(format: "%+.1f", app.ev))
                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                .foregroundColor(.white)
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
                .background(Capsule().fill(Color.black.opacity(0.35)))
            Canvas { context, sz in
                let midY = sz.height / 2.0
                let step = sz.height / 22.0
                var ticks = Path()
                for i in -10...10 {
                    let y = midY + CGFloat(i) * step
                    let major = i % 5 == 0
                    let len: CGFloat = major ? 13 : 6
                    ticks.move(to: CGPoint(x: 26 - len, y: y))
                    ticks.addLine(to: CGPoint(x: 26, y: y))
                }
                context.stroke(ticks, with: .color(.white.opacity(0.5)), lineWidth: 1)

                var majorTicks = Path()
                for i in stride(from: -10, through: 10, by: 5) {
                    let y = midY + CGFloat(i) * step
                    majorTicks.move(to: CGPoint(x: 13, y: y))
                    majorTicks.addLine(to: CGPoint(x: 26, y: y))
                }
                context.stroke(majorTicks, with: .color(.white.opacity(0.85)), lineWidth: 1.2)

                let ty = midY - CGFloat(max(-2.0, min(2.0, app.ev))) * 5.5 * step
                var tri = Path()
                tri.move(to: CGPoint(x: 29, y: ty))
                tri.addLine(to: CGPoint(x: 36, y: ty - 4.5))
                tri.addLine(to: CGPoint(x: 36, y: ty + 4.5))
                tri.closeSubpath()
                context.fill(tri, with: .color(HKColor.orange))
            }
            .frame(width: 38, height: 92)
        }
        .frame(width: 46)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 1)
                .onChanged { value in
                    if dragStart == nil { dragStart = app.ev }
                    let base = dragStart ?? app.ev
                    app.setEV(base - Double(value.translation.height) / 46.0)
                }
                .onEnded { _ in
                    dragStart = nil
                }
        )
        .onTapGesture {
            app.setEV(0)
        }
    }
}

// MARK: - XPAN 宽幅 HUD（复刻安卓版主界面布局）

struct XPanHUD: View {
    @EnvironmentObject var app: AppState
    @StateObject private var motion = MotionLevel()
    let size: CGSize

    private var vf: CGRect {
        let W = size.width
        let H = size.height
        let vfW = min(W * 0.845, max(260, (H - 88) * 65.0 / 24.0))
        let vfH = vfW * 24.0 / 65.0
        return CGRect(x: 14, y: (H - vfH) / 2.0 + 2, width: vfW, height: vfH)
    }

    private var colX: CGFloat {
        (vf.maxX + size.width) / 2.0
    }

    private var colW: CGFloat {
        max(70, size.width - vf.maxX - 8)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // 机身底色（炭黑渐变）
            LinearGradient(colors: [Color(hex: 0x191A1D), Color(hex: 0x121315), Color(hex: 0x16171A)],
                           startPoint: .top, endPoint: .bottom)

            // 取景视窗 + 角标
            ViewfinderWindow(corner: 10, showGrid: app.settings.gridEnabled)
                .frame(width: vf.width, height: vf.height)
                .position(x: vf.midX, y: vf.midY)

            FrameBrackets(rect: vf)

            // 取景器内叠层（模式胶囊 / EV 尺 / 水平仪 / 变焦 / 双重曝光提示）
            viewfinderOverlays

            // 顶部栏
            topBar

            // 右侧操控列
            rightColumn

            // 底部栏
            bottomBar
        }
        .frame(width: size.width, height: size.height)
    }

    // MARK: 取景器叠层

    private var viewfinderOverlays: some View {
        ZStack(alignment: .topLeading) {
            // 模式胶囊（顶部居中）
            ModeChipButton()
                .position(x: vf.midX, y: vf.minY + 21)

            // EV 刻度尺（左侧）
            EVLadder()
                .position(x: vf.minX + 34, y: vf.midY)

            // 水平仪
            if app.settings.levelEnabled && !app.engine.usingSample {
                LevelIndicator(motion: motion, width: min(140, vf.width * 0.24))
                    .position(x: vf.midX, y: vf.maxY - 16)
            }

            // 变焦倍率
            Button {
                app.toggleZoom()
            } label: {
                Text(app.zoomFactor < 1.05 ? "1×" : String(format: "%.0f×", app.zoomFactor))
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(app.zoomFactor > 1.05 ? HKColor.orange : .white)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Color.black.opacity(0.52)))
                    .overlay(Circle().stroke(Color.white.opacity(0.22), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .position(x: vf.maxX - 30, y: vf.maxY - 30)

            // 双重曝光第一张提示
            if app.pendingFirstExposure != nil {
                HStack(spacing: 8) {
                    Text("照片 1/2 · 现在拍第二张")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(.white)
                    Button {
                        app.cancelDoubleExposure()
                    } label: {
                        Text("取消")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(HKColor.orange)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.black.opacity(0.62)))
                .overlay(Capsule().stroke(HKColor.orange.opacity(0.6), lineWidth: 0.8))
                .position(x: vf.midX, y: vf.minY + 46)
            }
        }
        .frame(width: size.width, height: size.height)
    }

    // MARK: 右侧操控列

    private var rightColumn: some View {
        ZStack(alignment: .topLeading) {
            ThumbButton(size: 40)
                .position(x: colX, y: vf.minY + 28)
            FilterChipButton(width: min(88, colW + 4))
                .position(x: colX, y: vf.minY + 68)
            ShutterButton(diameter: 64, recording: app.engine.isRecordingMovie, busy: app.isBusy) {
                app.shutterPressed()
            }
            .position(x: colX, y: vf.midY + 34)
            gridButton
                .position(x: colX, y: vf.maxY - 18)
        }
        .frame(width: size.width, height: size.height)
    }

    // MARK: 顶部栏

    private var topBar: some View {
        let W = size.width
        let plateW: CGFloat = min(196, W * 0.25)
        let plateCenter = W / 2.0
        return ZStack {
            // 顶部装饰细线
            Rectangle()
                .fill(Color.white.opacity(0.07))
                .frame(width: W, height: 1)
                .position(x: W / 2, y: 49)

            CircleIconButton(system: "gearshape.fill") {
                app.togglePanel(.settings)
            }
            .position(x: 26, y: 25)

            CircleIconButton(system: app.settings.flashOn ? "bolt.fill" : "bolt.slash.fill", active: app.settings.flashOn) {
                app.toggleFlash()
            }
            .position(x: 64, y: 25)

            CircleIconButton(system: "sun.max.fill", active: app.settings.hdrEnabled) {
                app.toggleHDR()
            }
            .position(x: 102, y: 25)

            BrandPlate(width: plateW, height: 30)
                .position(x: plateCenter, y: 24)

            PillButton(text: "LUT", active: app.settings.filter != .original) {
                app.togglePanel(.palette)
            }
            .position(x: plateCenter + plateW / 2 + 28, y: 24)

            PillButton(text: "XPAN ›", orangeText: true) {
                app.selectSkin(.x2d)
            }
            .position(x: plateCenter + plateW / 2 + 94, y: 24)
        }
    }

    // MARK: 底部栏

    private var bottomBar: some View {
        let W = size.width
        let H = size.height
        return ZStack {
            Button {
                app.openPanel(.gallery)
            } label: {
                Image(systemName: "photo.on.rectangle")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(HKColor.textSecondary)
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)
            .position(x: 26, y: H - 26)

            Text(app.aspectLabel)
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .kerning(2.6)
                .foregroundColor(HKColor.textSecondary)
                .padding(.horizontal, 16)
                .padding(.vertical, 4)
                .overlay(
                    PlateShape().stroke(Color.white.opacity(0.14), lineWidth: 1)
                        .frame(width: 172, height: 24)
                )
                .position(x: W / 2, y: H - 22)

            HStack(spacing: 8) {
                Circle()
                    .fill(app.engine.cameraReady ? HKColor.green : Color.white.opacity(0.25))
                    .frame(width: 6, height: 6)
                Text(String(format: "%.0fmm", 23.0 * app.zoomFactor))
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(HKColor.textSecondary)
            }
            .position(x: W - 48, y: H - 24)
        }
    }

    private var gridButton: some View {
        Button {
            app.settings.gridEnabled.toggle()
            app.showToast(app.settings.gridEnabled ? "构图网格：开启" : "构图网格：关闭")
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(app.settings.gridEnabled ? HKColor.orange.opacity(0.18) : Color.white.opacity(0.06))
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(app.settings.gridEnabled ? HKColor.orange : Color.white.opacity(0.2), lineWidth: 1)
                Image(systemName: "grid")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(app.settings.gridEnabled ? HKColor.orange : HKColor.textSecondary)
            }
            .frame(width: 30, height: 30)
        }
        .buttonStyle(.plain)
    }
}
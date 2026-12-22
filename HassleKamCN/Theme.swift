import SwiftUI
import UIKit

// MARK: - 视觉规范（取自安卓版 HUD 配色：炭黑 + 橙色高亮 + 白色图标）

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

enum HKColor {
    static let background = Color(hex: 0x131416)
    static let panel = Color(hex: 0x1D1E21)
    static let panelLight = Color(hex: 0x282A2E)
    static let card = Color(hex: 0x2A2C30)
    static let stroke = Color.white.opacity(0.14)
    static let orange = Color(hex: 0xFF8A1E)
    static let orangeDeep = Color(hex: 0xE06D0A)
    static let textPrimary = Color.white.opacity(0.94)
    static let textSecondary = Color.white.opacity(0.58)
    static let textTertiary = Color.white.opacity(0.38)
    static let green = Color(hex: 0x3CD07E)
    static let danger = Color(hex: 0xFF4D4F)
}

// MARK: - 通用小组件

struct CircleIconButton: View {
    let system: String
    var active: Bool = false
    var size: CGFloat = 30
    var tint: Color = HKColor.textPrimary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(active ? HKColor.orange.opacity(0.22) : Color.white.opacity(0.06))
                Circle()
                    .stroke(active ? HKColor.orange : Color.white.opacity(0.18), lineWidth: 1)
                Image(systemName: system)
                    .font(.system(size: size * 0.44, weight: .semibold))
                    .foregroundColor(active ? HKColor.orange : tint)
            }
            .frame(width: size, height: size)
        }
        .buttonStyle(.plain)
    }
}

struct PillButton: View {
    let text: String
    var active: Bool = false
    var orangeText: Bool = false
    var height: CGFloat = 24
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .kerning(0.6)
                .foregroundColor(orangeText ? HKColor.orange : (active ? HKColor.orange : HKColor.textPrimary))
                .padding(.horizontal, 11)
                .frame(height: height)
                .background(
                    Capsule(style: .continuous)
                        .fill(active ? HKColor.orange.opacity(0.16) : Color.white.opacity(0.06))
                )
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(active || orangeText ? HKColor.orange.opacity(0.8) : Color.white.opacity(0.18), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

/// HASSELBLAD 顶部铭牌（梯形金属牌）
struct PlateShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let cut = rect.height * 0.34
        p.move(to: CGPoint(x: 0, y: 0))
        p.addLine(to: CGPoint(x: rect.maxX, y: 0))
        p.addLine(to: CGPoint(x: rect.maxX - cut, y: rect.maxY))
        p.addLine(to: CGPoint(x: cut, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

struct BrandPlate: View {
    var width: CGFloat = 190
    var height: CGFloat = 30

    var body: some View {
        ZStack {
            PlateShape()
                .fill(
                    LinearGradient(colors: [Color(hex: 0x3A3B40), Color(hex: 0x232428), Color(hex: 0x1B1C1F)],
                                   startPoint: .top, endPoint: .bottom)
                )
            PlateShape()
                .stroke(
                    LinearGradient(colors: [Color.white.opacity(0.32), Color.white.opacity(0.08)],
                                   startPoint: .top, endPoint: .bottom),
                    lineWidth: 1
                )
            if let mark = BrandAssets.wordmarkWhite {
                // 原版 HASSELBLAD 字标（金属铭牌为暗底 → 白色原样）
                Image(uiImage: mark)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(height: height * 0.40)
                    .opacity(0.93)
                    .shadow(color: .black.opacity(0.6), radius: 1, x: 0, y: 1)
            } else {
                Text("HASSELBLAD")
                    .font(.custom("TimesNewRomanPS-BoldItalicMT", size: height * 0.52))
                    .kerning(2.2)
                    .foregroundColor(Color(white: 0.93))
                    .shadow(color: .black.opacity(0.6), radius: 1, x: 0, y: 1)
            }
        }
        .frame(width: width, height: height)
    }
}

/// 视窗内四个角的取景框角标 + 上下中心刻度
struct FrameBrackets: View {
    let rect: CGRect

    var body: some View {
        Canvas { context, _ in
            let len: CGFloat = 20
            let inset: CGFloat = 10
            let x0 = rect.minX + inset
            let x1 = rect.maxX - inset
            let y0 = rect.minY + inset
            let y1 = rect.maxY - inset
            var path = Path()
            // 左上
            path.move(to: CGPoint(x: x0, y: y0 + len)); path.addLine(to: CGPoint(x: x0, y: y0)); path.addLine(to: CGPoint(x: x0 + len, y: y0))
            // 右上
            path.move(to: CGPoint(x: x1 - len, y: y0)); path.addLine(to: CGPoint(x: x1, y: y0)); path.addLine(to: CGPoint(x: x1, y: y0 + len))
            // 左下
            path.move(to: CGPoint(x: x0, y: y1 - len)); path.addLine(to: CGPoint(x: x0, y: y1)); path.addLine(to: CGPoint(x: x0 + len, y: y1))
            // 右下
            path.move(to: CGPoint(x: x1 - len, y: y1)); path.addLine(to: CGPoint(x: x1, y: y1)); path.addLine(to: CGPoint(x: x1, y: y1 - len))
            // 上下中心短刻度
            path.move(to: CGPoint(x: rect.midX - 26, y: rect.minY + 6)); path.addLine(to: CGPoint(x: rect.midX + 26, y: rect.minY + 6))
            path.move(to: CGPoint(x: rect.midX - 26, y: rect.maxY - 6)); path.addLine(to: CGPoint(x: rect.midX + 26, y: rect.maxY - 6))
            context.stroke(path, with: .color(.white.opacity(0.58)), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
        }
        .allowsHitTesting(false)
    }
}

/// 九宫格构图线
struct GridOverlay: View {
    var body: some View {
        GeometryReader { g in
            Path { p in
                let w = g.size.width, h = g.size.height
                p.move(to: CGPoint(x: w / 3, y: 0)); p.addLine(to: CGPoint(x: w / 3, y: h))
                p.move(to: CGPoint(x: w * 2 / 3, y: 0)); p.addLine(to: CGPoint(x: w * 2 / 3, y: h))
                p.move(to: CGPoint(x: 0, y: h / 3)); p.addLine(to: CGPoint(x: w, y: h / 3))
                p.move(to: CGPoint(x: 0, y: h * 2 / 3)); p.addLine(to: CGPoint(x: w, y: h * 2 / 3))
            }
            .stroke(Color.white.opacity(0.26), lineWidth: 0.8)
        }
    }
}

/// 对焦框
struct FocusReticle: View {
    @State private var scale: CGFloat = 1.35
    @State private var opacity: Double = 1.0
    @State private var animate = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .stroke(HKColor.orange, lineWidth: 1.6)
            Rectangle().fill(HKColor.orange).frame(width: 1.4, height: 9)
            Rectangle().fill(HKColor.orange).frame(width: 9, height: 1.4)
        }
        .scaleEffect(scale)
        .opacity(opacity)
        .onAppear {
            scale = 1.35
            opacity = 1.0
            withAnimation(.easeOut(duration: 0.22)) {
                scale = 1.0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                withAnimation(.easeIn(duration: 0.35)) {
                    opacity = 0.0
                }
            }
        }
    }
}

/// 顶部提示 Toast
struct ToastView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .medium))
            .foregroundColor(.white)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(
                Capsule(style: .continuous)
                    .fill(Color.black.opacity(0.78))
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(Color.white.opacity(0.16), lineWidth: 0.8)
            )
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: 420)
    }
}

/// 处理中（多帧合成 / 保存）
struct BusyOverlay: View {
    @EnvironmentObject var app: AppState
    let size: CGSize

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                ProgressView()
                    .progressViewStyle(.circular)
                    .tint(HKColor.orange)
                    .scaleEffect(0.9)
                Text(app.busyText)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white)
            }
            if let p = app.busyProgress {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.14))
                        Capsule().fill(HKColor.orange)
                            .frame(width: max(6, g.size.width * CGFloat(max(0, min(1, p)))))
                    }
                }
                .frame(width: 190, height: 4)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(hex: 0x1B1C1F, opacity: 0.92))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.white.opacity(0.14), lineWidth: 0.8)
        )
        .position(x: size.width / 2, y: 54)
        .allowsHitTesting(false)
    }
}

struct CountdownOverlay: View {
    let value: Int

    var body: some View {
        ZStack {
            Color.black.opacity(0.35)
            Text("\(value)")
                .font(.system(size: 86, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
                .shadow(color: .black.opacity(0.6), radius: 10)
                .transition(.scale.combined(with: .opacity))
                .id(value)
        }
    }
}

/// 动态照片录制中角标
struct RecordingBadge: View {
    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(HKColor.danger).frame(width: 7, height: 7)
            Text("动态照片录制中")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.white)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Capsule().fill(Color.black.opacity(0.62)))
        .overlay(Capsule().stroke(HKColor.danger.opacity(0.7), lineWidth: 0.8))
    }
}

// MARK: - 水平仪（CoreMotion 加速度计）

import CoreMotion

final class MotionLevel: ObservableObject {
    @Published var tilt: Double = 0.0

    private let manager = CMMotionManager()

    init() {
        if manager.isAccelerometerAvailable {
            manager.accelerometerUpdateInterval = 1.0 / 25.0
            manager.startAccelerometerUpdates(to: OperationQueue.main) { [weak self] data, _ in
                guard let a = data?.acceleration, let self = self else { return }
                // 横屏握持：重力沿 X 轴反映左右倾斜
                let angle = atan2(Double(a.x), sqrt(Double(a.y * a.y + a.z * a.z)))
                let normalized = max(-1.0, min(1.0, angle / 0.45))
                self.tilt = normalized
            }
        }
    }

    deinit {
        manager.stopAccelerometerUpdates()
    }
}

struct LevelIndicator: View {
    @ObservedObject var motion: MotionLevel
    var width: CGFloat = 128

    private var level: Bool { abs(motion.tilt) < 0.08 }

    var body: some View {
        ZStack {
            Capsule()
                .fill(Color.white.opacity(0.22))
                .frame(width: width, height: 1.2)
            Rectangle()
                .fill(Color.white.opacity(0.55))
                .frame(width: 1.2, height: 9)
            RoundedRectangle(cornerRadius: 2)
                .fill(level ? HKColor.green : HKColor.orange)
                .frame(width: 18, height: 4.5)
                .offset(x: CGFloat(max(-1, min(1, motion.tilt))) * (width / 2 - 9))
        }
        .frame(width: width, height: 14)
        .animation(.easeOut(duration: 0.12), value: motion.tilt)
    }
}

// MARK: - 取景视窗（实时预览 + 点按对焦）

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


struct ShutterPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

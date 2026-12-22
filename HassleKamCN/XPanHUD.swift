import SwiftUI
import UIKit

// MARK: - XPAN 65:24 经典机身界面
//
// 1:1 按安卓原版 smali/Java 反编译绘制逻辑复刻（设计画布 1194×540，即安卓 2388×1080 截图的 1/2）：
//   · Il0l.onDraw 经典分支：深灰底 #1F1F21、上下折线机身装饰、65:24 取景窗金属渐变边框 + 黑色内衬、
//     上下 HASSELBLAD 拉丝金属刻字铭牌、底部居中「XPAN · 65:24」、右下角 H 金属圆徽
//   · lIOl 金属镜头旋钮：左上 设置(齿轮) / 闪光灯 / 明暗主题，左下 切换相机
//   · Ill11 / OlIO / IlIl1 / IlOOO / I0Ol / lII1：右上 XPAN 切换胶囊、LUT 胶囊、指示灯、星芒钮、
//     滤镜片、曝光补偿、相册缩略图、右下 HDR
//   · II110 经典快门：右中大型金属扫光快门
//   · Il01I 焦段梯：右缘 0.6× / 1× / 3×（上下夹着快门，与安卓坐标一致）
//   · IO00 曝光标尺：取景窗左侧竖排刻度 + 三角指针 + 0.0

struct XPanHUD: View {
    @EnvironmentObject var app: AppState
    let size: CGSize

    /// 与安卓截图同比例的设计画布（2388×1080 ÷ 2）
    private let refSize = CGSize(width: 1194, height: 540)
    /// 模拟安卓屏幕左右安全边距（设计单位）
    private let safeX: CGFloat = 12

    private var scale: CGFloat {
        min(size.width / refSize.width, size.height / refSize.height)
    }

    private var vf: CGRect {
        // 安卓 II01.onLayout 经典分支：f50 = 0.835 * 可用宽；f51 = 左安全边 + 0.008 * 可用宽；高 = 宽 / (65:24)
        let avail = refSize.width - safeX * 2
        let w = avail * 0.835
        let h = w * 24.0 / 65.0
        return CGRect(x: safeX + avail * 0.008, y: (refSize.height - h) / 2.0, width: w, height: h)
    }

    /// 右侧主控制列 x（安卓 f87 = 0.943 * 可用宽度 + 左安全边距）
    private var rightX: CGFloat {
        (refSize.width - safeX * 2) * 0.943 + safeX
    }

    var body: some View {
        let s = scale
        let ox = (size.width - refSize.width * s) / 2.0
        let oy = (size.height - refSize.height * s) / 2.0
        ZStack(alignment: .topLeading) {
            Color(hex: 0x1F1F21)

            ZStack(alignment: .topLeading) {
                // 机身绘制层
                XPanBodyCanvas(vf: vf, safeX: safeX)
                    .frame(width: refSize.width, height: refSize.height)

                // 实时取景预览（65:24，裁切在金属边框内）
                ViewfinderWindow(corner: 13, showGrid: app.settings.gridEnabled)
                    .frame(width: vf.width - 4, height: vf.height - 4)
                    .position(x: vf.midX, y: vf.midY)

                // 左侧三个金属镜头钮：设置 / 闪光 / 主题
                XPanLensButton(kind: .gear, size: 51.3) { app.togglePanel(.settings) }
                    .position(x: dialX(0), y: dialY)
                XPanLensButton(kind: .flash(on: app.settings.flashOn), size: 51.3) { app.toggleFlash() }
                    .position(x: dialX(1), y: dialY)
                XPanLensButton(kind: .sun(on: true), size: 51.3) { }
                    .position(x: dialX(2), y: dialY)
                XPanLensButton(kind: .camera, size: 51.3) { app.settings.skin = .x2d }
                    .position(x: dialX(0), y: refSize.height - dialY)

                // 右上：XPAN 切换胶囊
                xpanPill
                    .position(x: vf.maxX - 57.75, y: 45.9)
                // LUT 胶囊
                lutPill
                    .position(x: vf.maxX - 104.5 - 11 - 38.5, y: 45.9)
                // 指示灯
                ledDot
                    .position(x: vf.maxX - 104.5 - 11 - 38.5 - 38.5 - 5.5 - 11, y: 45.9)

                // 星芒按钮
                Button { } label: {
                    XPanStarButton(size: 41.25, active: false)
                }
                .buttonStyle(.plain)
                .position(x: rightX, y: 45.9)

                // 右列：滤镜片 / 拨盘 / 快门 / 焦段梯 / EV 标尺 / 相册 / HDR
                filterChip
                    .position(x: rightX, y: 0.215 * refSize.height)
                XPanLensButton(kind: .sliders, size: 51.3) { }
                    .position(x: rightX, y: 0.334 * refSize.height)

                // 焦段梯（被快门遮住中间，上下露出 0.6× / 3×）
                XPanZoomLadder(selected: zoomLadderIndex)
                    .frame(width: 77, height: 214.5)
                    .position(x: vf.maxX - 46.75, y: refSize.height / 2.0)

                // 经典金属快门
                XPanShutter(size: 102.6) { app.shutterPressed() }
                    .position(x: rightX, y: refSize.height / 2.0)

                // EV 竖标尺
                XPanEVRuler()
                    .frame(width: 123.75, height: 0.55 * vf.height)
                    .position(x: vf.minX + 0.02 * vf.width + 61.9,
                              y: refSize.height / 2.0 - 0.35 * (0.55 * vf.height) + 0.55 * vf.height / 2.0)

                // 相册缩略图
                Button { app.togglePanel(.gallery) } label: {
                    albumThumb
                }
                .buttonStyle(.plain)
                .position(x: rightX, y: 0.8 * refSize.height)

                // HDR
                Button { app.toggleHDR() } label: {
                    hdrPill
                }
                .buttonStyle(.plain)
                .position(x: vf.maxX - 33 - 5.5, y: refSize.height - 45.9)
            }
            .frame(width: refSize.width, height: refSize.height, alignment: .topLeading)
            .scaleEffect(s, anchor: .topLeading)
            .offset(x: ox, y: oy)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipped()
    }

    private var dialY: CGFloat { 0.085 * refSize.height }
    private func dialX(_ index: Int) -> CGFloat {
        safeX + 11.0 + 0.72 * 51.3 + CGFloat(index) * 1.3 * 51.3
    }

    private var zoomLadderIndex: Int {
        switch app.zoomFactor {
        case ..<0.9: return 0
        case ..<1.8: return 1
        default: return 2
        }
    }

    // MARK: 右上 XPAN 胶囊（Ill11）

    private var xpanPill: some View {
        Button { app.settings.skin = .x2d } label: {
            ZStack {
                Capsule(style: .continuous)
                    .fill(Color(hex: 0x111113))
                Capsule(style: .continuous)
                    .stroke(Color.white.opacity(0.14), lineWidth: 1.35)
                Text("XPAN")
                    .font(.system(size: 16.5, weight: .bold))
                    .italic()
                    .tracking(2.0)
                    .foregroundColor(HKColor.orange)
                    .offset(x: -4.5)
                // 右侧小箭头
                Path { p in
                    p.move(to: CGPoint(x: -2.5, y: -5.2))
                    p.addLine(to: CGPoint(x: 2.7, y: 0))
                    p.addLine(to: CGPoint(x: -2.5, y: 5.2))
                }
                .stroke(Color.white.opacity(0.92), style: StrokeStyle(lineWidth: 2.3, lineCap: .round, lineJoin: .round))
                .frame(width: 10, height: 12)
                .offset(x: 30)
            }
            .frame(width: 88, height: 38.5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: LUT 胶囊（OlIO）

    private var lutPill: some View {
        Button { app.togglePanel(.palette) } label: {
            ZStack {
                Capsule(style: .continuous)
                    .fill(Color(hex: 0x111113))
                Capsule(style: .continuous)
                    .stroke(app.settings.filter != .original ? HKColor.orange : Color.white.opacity(0.16), lineWidth: 1.6)
                Text("LUT")
                    .font(.system(size: 16.5, weight: .bold))
                    .tracking(1.6)
                    .foregroundColor(app.settings.filter != .original ? HKColor.orange : Color.white.opacity(0.92))
            }
            .frame(width: 71.5, height: 38.5)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: 录制指示灯（IlIl1）

    private var ledDot: some View {
        ZStack {
            Circle().fill(Color(hex: 0x1A1B1E))
            Circle().stroke(Color.white.opacity(0.22), lineWidth: 1.2)
            Circle()
                .fill(app.settings.mode == .liveArt ? Color(hex: 0xFF3B30) : Color.white.opacity(0.55))
                .frame(width: 9, height: 9)
                .shadow(color: app.settings.mode == .liveArt ? Color.red.opacity(0.9) : .clear, radius: 6)
        }
        .frame(width: 22, height: 22)
    }

    // MARK: 滤镜片（I0Ol 经典样式）

    private var filterChip: some View {
        Button { app.togglePanel(.palette) } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 19.25, style: .continuous)
                    .fill(Color(hex: 0x0E0D0D))
                RoundedRectangle(cornerRadius: 19.25, style: .continuous)
                    .stroke(Color(hex: 0x3A3A3D), lineWidth: 1.375)
                // 上下两条橙色釉线
                VStack {
                    LinearGradient(colors: [Color(hex: 0xF47C20).opacity(0), Color(hex: 0xF47C20), Color(hex: 0xF7D36A), Color(hex: 0xF47C20), Color(hex: 0xF47C20).opacity(0)],
                                   startPoint: .leading, endPoint: .trailing)
                        .frame(width: 71.5, height: 2.4)
                    Spacer()
                    LinearGradient(colors: [Color(hex: 0xF47C20).opacity(0), Color(hex: 0xF47C20), Color(hex: 0xF7D36A), Color(hex: 0xF47C20), Color(hex: 0xF47C20).opacity(0)],
                                   startPoint: .leading, endPoint: .trailing)
                        .frame(width: 71.5, height: 2.4)
                }
                .padding(.vertical, 9.5)
                Text(shortFilterLabel)
                    .font(.system(size: 13.2, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                    .padding(.horizontal, 12)
            }
            .frame(width: 89.5, height: 51.3)
            .contentShape(RoundedRectangle(cornerRadius: 19))
        }
        .buttonStyle(.plain)
    }

    private var shortFilterLabel: String {
        let n = app.settings.filter.name
        return n.count <= 4 ? n : String(n.prefix(4))
    }

    // MARK: 相册缩略图

    private var albumThumb: some View {
        ZStack {
            if let thumb = app.lastPhoto {
                Image(uiImage: thumb).resizable().aspectRatio(contentMode: .fill)
            } else {
                LinearGradient(colors: [Color(hex: 0x3A3C40), Color(hex: 0x1B1C1F)], startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: "photo")
                    .font(.system(size: 20))
                    .foregroundColor(.white.opacity(0.45))
            }
        }
        .frame(width: 62.1, height: 62.1)
        .clipShape(Circle())
        .overlay(Circle().stroke(Color.white.opacity(0.75), lineWidth: 2))
        .overlay(Circle().stroke(Color.black.opacity(0.55), lineWidth: 4).padding(-2))
        .shadow(color: .black.opacity(0.55), radius: 5, y: 2)
    }

    // MARK: HDR 胶囊（lII1 经典）

    private var hdrPill: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color(hex: 0x111113))
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(app.settings.hdrEnabled ? HKColor.orange.opacity(0.9) : Color.white.opacity(0.25), lineWidth: 1.5)
            HStack(spacing: 3) {
                Text("HDR")
                    .font(.system(size: 13.2, weight: .bold))
                    .tracking(0.6)
                    .foregroundColor(app.settings.hdrEnabled ? HKColor.orange : Color.white.opacity(0.72))
                if app.settings.hdrEnabled {
                    Text("AUTO")
                        .font(.system(size: 6.8, weight: .bold))
                        .foregroundColor(HKColor.orange.opacity(0.9))
                }
            }
        }
        .frame(width: 66, height: 46.8)
        .contentShape(RoundedRectangle(cornerRadius: 11))
    }
}

// MARK: - 机身静态绘制画布（Il0l 经典分支 1:1）

private struct XPanBodyCanvas: View {
    let vf: CGRect
    let safeX: CGFloat

    var body: some View {
        Canvas { ctx, size in
            let W = size.width, H = size.height
            let cx = vf.midX

            // 1) 上下机身折线（Il0l.I1）
            let f17 = W * 0.16
            let f18 = W * 0.03
            let f19 = H * 0.06
            let f20 = H * 0.085
            let f21 = 0.095 * H
            let startX = (f21 * 0.75) + (f21 * 1.3) + 11.0 + (f21 * 0.72) + safeX
            let topPath = trapezoid(startX: startX, y: f20, cx: cx, halfSpan: f17, corner: f18, drop: f19, W: W, down: true)
            let botPath = trapezoid(startX: startX, y: H - f20, cx: cx, halfSpan: f17, corner: f18, drop: f19, W: W, down: false)
            var shadow = topPath
            shadow.addPath(botPath)
            ctx.stroke(shadow.applying(CGAffineTransform(translationX: 0, y: 1.65)),
                       with: .color(Color.black.opacity(0.42)),
                       style: StrokeStyle(lineWidth: 1.65, lineCap: .round, lineJoin: .round))
            ctx.stroke(topPath, with: .color(Color(hex: 0x5A5A60)), style: StrokeStyle(lineWidth: 1.65, lineCap: .round, lineJoin: .round))
            ctx.stroke(botPath, with: .color(Color(hex: 0x5A5A60)), style: StrokeStyle(lineWidth: 1.65, lineCap: .round, lineJoin: .round))

            // 2) 取景窗外框：外圈金属渐变 + 黑色内衬
            let outer = vf.insetBy(dx: -9.9, dy: -9.9)
            let outerPath = Path(roundedRect: outer, cornerRadius: 19.25)
            ctx.fill(outerPath, with: .linearGradient(
                Gradient(stops: [
                    .init(color: Color(hex: 0xB4B4BA), location: 0.0),
                    .init(color: Color(hex: 0x555558), location: 0.35),
                    .init(color: Color(hex: 0x2E2E31), location: 0.70),
                    .init(color: Color(hex: 0x565659), location: 1.0)
                ]),
                startPoint: CGPoint(x: cx, y: outer.minY),
                endPoint: CGPoint(x: cx, y: outer.maxY)
            ))
            let blackFrame = Path(roundedRect: vf.insetBy(dx: -6.875, dy: -6.875), cornerRadius: 16.5)
            ctx.fill(blackFrame, with: .color(.black))

            // 3) 取景画面区域叠一层极淡暗角保证图标可读（预览在上层独立视图）
            ctx.fill(Path(vf), with: .radialGradient(
                Gradient(colors: [Color.clear, Color.black.opacity(0.28)]),
                center: CGPoint(x: vf.midX, y: vf.midY),
                startRadius: vf.height * 0.25,
                endRadius: vf.width * 0.62
            ))

            // 4) 上下 HASSELBLAD 拉丝铭牌
            drawWordmarkPlate(ctx: &ctx, cx: cx, y: f20, height: H)
            drawWordmarkPlate(ctx: &ctx, cx: cx, y: H - f20, height: H)

            // 5) 底部居中场景标签（默认 XPAN · 65:24）
            let labelSize = 0.034 * H
            var label = ctx.resolve(Text("XPAN  ·  65:24")
                .font(.system(size: labelSize, weight: .bold))
                .tracking(labelSize * 0.32))
            label.shading = .color(Color(hex: 0xA9A9B0))
            ctx.draw(label, at: CGPoint(x: cx, y: H - f20 + labelSize * 0.35), anchor: .center)

            // 6) 右下 H 金属圆徽
            let hr = 6.19
            let hc = CGPoint(x: W - W * 0.03, y: H - f20)
            ctx.fill(Path(ellipseIn: CGRect(x: hc.x - hr, y: hc.y - hr, width: hr * 2, height: hr * 2)),
                     with: .radialGradient(
                        Gradient(colors: [Color(hex: 0xD6D6DA), Color(hex: 0x4A4A4E)]),
                        center: CGPoint(x: hc.x - 0.3 * hr, y: hc.y - 0.3 * hr),
                        startRadius: 0, endRadius: hr * 1.3))
            var slash = Path()
            let ang = 35.0 * .pi / 180.0
            let dx = cos(ang) * hr * 0.7, dy = sin(ang) * hr * 0.7
            slash.move(to: CGPoint(x: hc.x - dx, y: hc.y - dy))
            slash.addLine(to: CGPoint(x: hc.x + dx, y: hc.y + dy))
            ctx.stroke(slash, with: .color(Color(hex: 0x16161A)), style: StrokeStyle(lineWidth: hr * 0.28, lineCap: .round))
            ctx.stroke(Path(ellipseIn: CGRect(x: hc.x - hr, y: hc.y - hr, width: hr * 2, height: hr * 2)),
                       with: .color(Color.white.opacity(0.14)), lineWidth: 1.1)
        }
    }

    private func trapezoid(startX: CGFloat, y: CGFloat, cx: CGFloat, halfSpan: CGFloat,
                           corner: CGFloat, drop: CGFloat, W: CGFloat, down: Bool) -> Path {
        let sign: CGFloat = down ? 1 : -1
        let innerY = y + sign * drop
        let lIn = cx - halfSpan
        let rIn = cx + halfSpan
        var p = Path()
        p.move(to: CGPoint(x: startX, y: y))
        p.addLine(to: CGPoint(x: lIn - corner, y: y))
        p.addLine(to: CGPoint(x: lIn, y: innerY))
        p.addLine(to: CGPoint(x: rIn, y: innerY))
        p.addLine(to: CGPoint(x: rIn + corner, y: y))
        p.addLine(to: CGPoint(x: W, y: y))
        return p
    }

    private func drawWordmarkPlate(ctx: inout GraphicsContext, cx: CGFloat, y: CGFloat, height H: CGFloat) {
        let textSize = min(0.052 * H, H * 0.06)
        let plateW: CGFloat = 274
        let plateH = 2.0 * textSize * 0.9
        let rect = CGRect(x: cx - plateW / 2, y: y - plateH / 2, width: plateW, height: plateH)
        let path = Path(roundedRect: rect, cornerRadius: 5.5)
        ctx.fill(path, with: .linearGradient(
            Gradient(colors: [Color(hex: 0x4A4B4E), Color(hex: 0x2A2A2D)]),
            startPoint: CGPoint(x: cx, y: rect.minY), endPoint: CGPoint(x: cx, y: rect.maxY)))
        // 横向拉丝
        var line = Path()
        var ly = rect.minY
        while ly < rect.maxY {
            line.move(to: CGPoint(x: rect.minX, y: ly))
            line.addLine(to: CGPoint(x: rect.maxX, y: ly))
            ly += 3.025
        }
        ctx.stroke(line, with: .color(Color.white.opacity(0.08)), lineWidth: 0.7)
        ctx.stroke(path, with: .linearGradient(
            Gradient(colors: [Color(hex: 0xA8A8AE), Color(hex: 0x45454A)]),
            startPoint: CGPoint(x: cx, y: rect.minY), endPoint: CGPoint(x: cx, y: rect.maxY)), lineWidth: 1.5)
        // 衬线粗斜体字标
        var text = ctx.resolve(Text("HASSELBLAD")
            .font(.custom("TimesNewRomanPS-BoldItalicMT", size: textSize))
            .tracking(textSize * 0.28))
        if UIFont(name: "TimesNewRomanPS-BoldItalicMT", size: textSize) == nil {
            text = ctx.resolve(Text("HASSELBLAD")
                .font(.system(size: textSize, weight: .heavy, design: .serif))
                .italic()
                .tracking(textSize * 0.28))
        }
        text.shading = .color(Color(hex: 0xF2F2F2))
        ctx.draw(text, at: CGPoint(x: cx, y: y + textSize * 0.33), anchor: .center)
    }
}

// MARK: - 金属镜头旋钮（lIOl 经典 1:1）

private struct XPanLensButton: View {
    enum Kind {
        case gear
        case flash(on: Bool)
        case sun(on: Bool)
        case camera
        case sliders
    }
    let kind: Kind
    let size: CGFloat
    let action: () -> Void
    @State private var pressed = false

    var body: some View {
        Button {
            action()
        } label: {
            Canvas { ctx, sz in
                let w = sz.width / 2, h = sz.height / 2
                let R = min(sz.width, sz.height) / 2 * 0.84   // lIOl 经典外圈 0.94*R_min
                let center = CGPoint(x: w, y: h)

                // 底部投影
                ctx.fill(Path(ellipseIn: CGRect(x: w - R, y: h - R + 2, width: R * 2, height: R * 2)),
                         with: .color(Color.black.opacity(0.42)))
                // 表圈渐变（复刻 56 刻度金属环）
                let ringColors: [Color] = ([0x151517, 0x4B4D52, 0x1F2023, 0x4B4D52, 0x151517] as [UInt32]).map { Color(hex: $0) }
                ctx.fill(Path(ellipseIn: CGRect(x: w - R, y: h - R, width: R * 2, height: R * 2)),
                         with: .conicGradient(Gradient(colors: ringColors), center: center))
                // 56 条刻度
                for i in 0..<56 {
                    let a = Double(i) * 2 * .pi / 56
                    let r0 = R * 0.885, r1 = R * 0.985
                    var tick = Path()
                    tick.move(to: CGPoint(x: w + r0 * cos(a), y: h + r0 * sin(a)))
                    tick.addLine(to: CGPoint(x: w + r1 * cos(a), y: h + r1 * sin(a)))
                    let alpha: Double = i % 2 == 0 ? 0.82 : 0.42
                    ctx.stroke(tick, with: .color(Color.white.opacity(alpha)), lineWidth: 0.9)
                }
                // 外缘高光描边
                ctx.stroke(Path(ellipseIn: CGRect(x: w - R, y: h - R, width: R * 2, height: R * 2)),
                           with: .linearGradient(Gradient(colors: [Color.white.opacity(0.55), Color.white.opacity(0.08)]),
                                                 startPoint: CGPoint(x: w, y: h - R), endPoint: CGPoint(x: w, y: h + R)),
                           lineWidth: 1.6)
                // 内圈拉丝盘
                let rIn = R * 0.8
                ctx.fill(Path(ellipseIn: CGRect(x: w - rIn, y: h - rIn, width: rIn * 2, height: rIn * 2)),
                         with: .linearGradient(Gradient(colors: [Color(hex: 0x26282C), Color(hex: 0x121316)]),
                                               startPoint: CGPoint(x: w, y: h - rIn), endPoint: CGPoint(x: w, y: h + rIn)))
                ctx.stroke(Path(ellipseIn: CGRect(x: w - rIn, y: h - rIn, width: rIn * 2, height: rIn * 2)),
                           with: .color(Color.white.opacity(0.14)), lineWidth: 1.3)

                // 图标
                let iconColor = Color(hex: 0xF2F2F2)
                let lw = max(1.8, R * 0.14)
                let g = R * 0.88
                switch kind {
                case .gear:
                    // 8 齿齿轮/光圈环
                    var path = Path()
                    for i in 0..<8 {
                        let a = Double(i) * .pi / 4
                        let outer = g * 0.46, inner = g * 0.35
                        let a0 = a - 0.17, a1 = a + 0.17
                        let p1 = CGPoint(x: w + inner * cos(a0), y: h + inner * sin(a0))
                        let p2 = CGPoint(x: w + outer * cos(a0), y: h + outer * sin(a0))
                        let p3 = CGPoint(x: w + outer * cos(a1), y: h + outer * sin(a1))
                        let p4 = CGPoint(x: w + inner * cos(a1), y: h + inner * sin(a1))
                        if i == 0 { path.move(to: p1) } else { path.addLine(to: p1) }
                        path.addLine(to: p2); path.addLine(to: p3); path.addLine(to: p4)
                    }
                    path.closeSubpath()
                    ctx.stroke(path, with: .color(iconColor), style: StrokeStyle(lineWidth: lw, lineJoin: .round))
                    ctx.stroke(Path(ellipseIn: CGRect(x: w - g * 0.15, y: h - g * 0.15, width: g * 0.3, height: g * 0.3)),
                               with: .color(iconColor), lineWidth: lw)
                case .flash(let on):
                    var p = Path()
                    p.move(to: CGPoint(x: w + g * 0.1, y: h - g * 0.46))
                    p.addLine(to: CGPoint(x: w - g * 0.2, y: h + g * 0.04))
                    p.addLine(to: CGPoint(x: w - g * 0.02, y: h + g * 0.04))
                    p.addLine(to: CGPoint(x: w - g * 0.1, y: h + g * 0.46))
                    p.addLine(to: CGPoint(x: w + g * 0.2, y: h - g * 0.06))
                    p.addLine(to: CGPoint(x: w + g * 0.02, y: h - g * 0.06))
                    p.closeSubpath()
                    let col: Color = on ? HKColor.orange : iconColor
                    if on { ctx.fill(p, with: .color(col)) }
                    ctx.stroke(p, with: .color(col), style: StrokeStyle(lineWidth: lw, lineJoin: .round))
                case .sun(let on):
                    // 明亮 / 暗色主题（原版为明暗切换；经典暗色下画亮度图标）
                    ctx.stroke(Path(ellipseIn: CGRect(x: w - g * 0.2, y: h - g * 0.2, width: g * 0.4, height: g * 0.4)),
                               with: .color(on ? iconColor : iconColor.opacity(0.7)), lineWidth: lw * 0.8)
                    for i in 0..<8 {
                        let a = Double(i) * .pi / 4
                        var ray = Path()
                        ray.move(to: CGPoint(x: w + g * 0.34 * cos(a), y: h + g * 0.34 * sin(a)))
                        ray.addLine(to: CGPoint(x: w + g * 0.5 * cos(a), y: h + g * 0.5 * sin(a)))
                        ctx.stroke(ray, with: .color(iconColor.opacity(0.8)), style: StrokeStyle(lineWidth: lw * 0.7, lineCap: .round))
                    }
                case .camera:
                    let rect = CGRect(x: w - g * 0.46, y: h - g * 0.28, width: g * 0.92, height: g * 0.64)
                    ctx.stroke(Path(roundedRect: rect, cornerRadius: g * 0.1), with: .color(iconColor), lineWidth: lw * 0.75)
                    var hump = Path()
                    hump.move(to: CGPoint(x: w - g * 0.24, y: rect.minY))
                    hump.addLine(to: CGPoint(x: w - g * 0.14, y: rect.minY - g * 0.13))
                    hump.addLine(to: CGPoint(x: w + g * 0.14, y: rect.minY - g * 0.13))
                    hump.addLine(to: CGPoint(x: w + g * 0.24, y: rect.minY))
                    ctx.stroke(hump, with: .color(iconColor), style: StrokeStyle(lineWidth: lw * 0.75, lineJoin: .round))
                    ctx.stroke(Path(ellipseIn: CGRect(x: w - g * 0.17, y: rect.midY - g * 0.17, width: g * 0.34, height: g * 0.34)),
                               with: .color(iconColor), lineWidth: lw * 0.75)
                case .sliders:
                    for i in -1...1 {
                        let y = h + CGFloat(i) * g * 0.27
                        var line = Path()
                        line.move(to: CGPoint(x: w - g * 0.42, y: y))
                        line.addLine(to: CGPoint(x: w + g * 0.42, y: y))
                        ctx.stroke(line, with: .color(iconColor), style: StrokeStyle(lineWidth: lw * 0.7, lineCap: .round))
                        let kx = w + g * 0.22 * CGFloat([ -0.6, 0.1, 0.7 ][i + 1])
                        ctx.fill(Path(ellipseIn: CGRect(x: kx - g * 0.085, y: y - g * 0.085, width: g * 0.17, height: g * 0.17)),
                                 with: .color(iconColor))
                    }
                }
            }
            .frame(width: size, height: size)
            .scaleEffect(pressed ? 0.94 : 1.0)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { _ in pressed = true }.onEnded { _ in pressed = false })
    }
}

// MARK: - 星芒按钮（IlOOO）

private struct XPanStarButton: View {
    let size: CGFloat
    let active: Bool

    var body: some View {
        Canvas { ctx, sz in
            let w = sz.width / 2, h = sz.height / 2
            let R = min(sz.width, sz.height) / 2 - 1
            let col: Color = active ? HKColor.orange : Color.white.opacity(0.55)
            ctx.stroke(Path(ellipseIn: CGRect(x: w - R, y: h - R, width: R * 2, height: R * 2)),
                       with: .color(col), lineWidth: 1.6)
            let r2 = R * 0.56
            ctx.stroke(Path(ellipseIn: CGRect(x: w - r2, y: h - r2, width: r2 * 2, height: r2 * 2)),
                       with: .color(col.opacity(0.85)), lineWidth: 1.6)
            let inner = r2 * 0.42
            for i in 0..<6 {
                let a = Double(i) * .pi / 3 - .pi / 2
                var ray = Path()
                ray.move(to: CGPoint(x: w + inner * cos(a), y: h + inner * sin(a)))
                ray.addLine(to: CGPoint(x: w + r2 * cos(a), y: h + r2 * sin(a)))
                ctx.stroke(ray, with: .color(col), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - 经典金属快门（II110 classic）

private struct XPanShutter: View {
    let size: CGFloat
    let action: () -> Void
    @State private var pressed = false

    var body: some View {
        Button { action() } label: {
            Canvas { ctx, sz in
                let w = sz.width / 2, h = sz.height / 2
                let R = min(sz.width, sz.height) / 2 * 0.9
                let rect = CGRect(x: w - R, y: h - R, width: R * 2, height: R * 2)
                // 投影
                ctx.fill(Path(ellipseIn: rect.offsetBy(dx: 0, dy: R * 0.06)), with: .color(Color.black.opacity(0.5)))
                // 扫光金属表圈
                let sweep: [Color] = ([0x1E1E1F, 0x56585C, 0x19191B, 0x44464A, 0x1E1E1F] as [UInt32]).map { Color(hex: $0) }
                ctx.fill(Path(ellipseIn: rect), with: .conicGradient(Gradient(colors: sweep), center: CGPoint(x: w, y: h)))
                // 内凹金属环
                let r2 = R * 0.86
                ctx.fill(Path(ellipseIn: CGRect(x: w - r2, y: h - r2, width: r2 * 2, height: r2 * 2)), with: .color(Color(hex: 0x17181A)))
                // 半球玻璃高光
                let r3 = R * 0.8
                ctx.fill(Path(ellipseIn: CGRect(x: w - r3, y: h - r3, width: r3 * 2, height: r3 * 2)),
                         with: .radialGradient(
                            Gradient(colors: [Color(hex: 0xD9DCE2), Color(hex: 0x6E7279), Color(hex: 0x303236)]),
                            center: CGPoint(x: w - r3 * 0.28, y: h - r3 * 0.3),
                            startRadius: 1, endRadius: r3 * 1.5))
                ctx.stroke(Path(ellipseIn: CGRect(x: w - r3, y: h - r3, width: r3 * 2, height: r3 * 2)),
                           with: .color(Color.white.opacity(0.28)), lineWidth: 1.2)
            }
            .frame(width: size, height: size)
            .scaleEffect(pressed ? 0.88 : 1.0)
            .animation(.spring(response: 0.26, dampingFraction: 0.55), value: pressed)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { _ in pressed = true }.onEnded { _ in pressed = false })
    }
}

// MARK: - 右缘焦段梯（Il01I）

private struct XPanZoomLadder: View {
    let selected: Int
    private let labels = ["0.6×", "1×", "3×"]

    var body: some View {
        Canvas { ctx, sz in
            let count = labels.count
            let hItem = sz.height / CGFloat(count)
            let cx = sz.width / 2
            for i in 0..<count {
                let y = (CGFloat(i) + 0.5) * hItem
                let isSel = i == selected
                if isSel {
                    ctx.fill(Path(ellipseIn: CGRect(x: cx - 27.5, y: y - 27.5, width: 55, height: 55)),
                             with: .color(Color.black.opacity(0.62)))
                }
                var text = ctx.resolve(Text(labels[i])
                    .font(.system(size: isSel ? 22 : 20.6, weight: isSel ? .bold : .regular)))
                text.shading = .color(isSel ? HKColor.orange : Color.white.opacity(0.92))
                ctx.draw(text, at: CGPoint(x: cx, y: y), anchor: .center)
            }
        }
    }
}

// MARK: - 左侧 EV 标尺（IO00）

private struct XPanEVRuler: View {
    var body: some View {
        Canvas { ctx, sz in
            let pad: CGFloat = 11
            let x0: CGFloat = 0
            let top = pad, bottom = sz.height - pad
            let steps = 12
            for i in 0...steps {
                let t = CGFloat(i) / CGFloat(steps)
                let y = bottom - t * (bottom - top)
                let major = i % 3 == 0
                let len: CGFloat = major ? 19.25 : 6.9
                var tick = Path()
                tick.move(to: CGPoint(x: x0 + 5.5, y: y))
                tick.addLine(to: CGPoint(x: x0 + 5.5 + len, y: y))
                ctx.stroke(tick, with: .color(Color.white.opacity(0.95)), style: StrokeStyle(lineWidth: 1.9, lineCap: .round))
            }
            // 三角指针（0 位）
            let py = (top + bottom) / 2
            var tri = Path()
            tri.move(to: CGPoint(x: x0 + 30, y: py))
            tri.addLine(to: CGPoint(x: x0 + 44, y: py - 8.2))
            tri.addLine(to: CGPoint(x: x0 + 44, y: py + 8.2))
            tri.closeSubpath()
            ctx.fill(tri, with: .color(.white))
            var text = ctx.resolve(Text("0.0").font(.system(size: 19, weight: .semibold)))
            text.shading = .color(.white)
            ctx.draw(text, at: CGPoint(x: x0 + 52, y: py + 1), anchor: .leading)
        }
    }
}
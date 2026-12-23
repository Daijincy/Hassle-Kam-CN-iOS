import SwiftUI
import UIKit
import QuartzCore

// MARK: - X2D II 原版开机动画（按安卓 IlOO0.onDraw 逐行复刻）
//
// 安卓原版不是 APK 里的两个演示 mp4（那两个只在“使用指南”里播放），而是
// MainActivity 在首次启动时挂到取景框上的自绘 View：
//   ValueAnimator 0 → 1，LinearInterpolator，时长 5600ms（0x15e0）
//   0.00–0.60  三条快门叶片从暗处浮现、发光并出现多层描边
//   0.62–1.00  HASSELBLAD 字标从中间横向展开（clipRect 由窄变宽），随后黑幕在 0.92–1.00 淡出
// 下面的数学、颜色、stop、时间点均与 jadx 反编译的 o/IlOO0.java 一致。

private let x2dBootDuration: CFTimeInterval = 5.6

private func bootClamp(_ v: CGFloat, _ lo: CGFloat = 0, _ hi: CGFloat = 1) -> CGFloat {
    min(hi, max(lo, v))
}

private func bootSmooth(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
    let d = b - a
    guard abs(d) > 0.000001 else { return t >= b ? 1 : 0 }
    let p = bootClamp((t - a) / d)
    return (3.0 - 2.0 * p) * p * p
}

private func bootColor(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat) -> CGColor {
    CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(),
            components: [bootClamp(r), bootClamp(g), bootClamp(b), bootClamp(a)])!
}

final class X2DBootCanvasView: UIView {

    var onFinish: (() -> Void)?

    private var displayLink: CADisplayLink?
    private var startTime: CFTimeInterval = 0
    private(set) var progress: CGFloat = 0
    private var finished = false

    private static let wordmark: UIImage? = UIImage(named: "hb_wordmark")

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        contentMode = .redraw
        isUserInteractionEnabled = true
        isAccessibilityElement = true
        accessibilityLabel = "X2D II 开机动画"
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        displayLink?.invalidate()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            stop()
        } else {
            startIfNeeded()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        setNeedsDisplay()
    }

    func startIfNeeded() {
        guard !finished, displayLink == nil, window != nil else { return }
        if startTime == 0 {
            startTime = CACurrentMediaTime() - Double(progress) * x2dBootDuration
        }
        let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    func stop() {
        displayLink?.invalidate()
        displayLink = nil
    }

    @objc private func tick(_ link: CADisplayLink) {
        let now = CACurrentMediaTime()
        if startTime == 0 {
            startTime = now - Double(progress) * x2dBootDuration
        }
        let t = CGFloat((now - startTime) / x2dBootDuration)
        progress = bootClamp(t)
        setNeedsDisplay()
        if progress >= 1 {
            finish()
        }
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        stop()
        onFinish?()
    }

    // MARK: 绘制

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let w = bounds.width
        let h = bounds.height
        guard w > 0, h > 0 else { return }
        let f = progress
        let cx = w * 0.5
        let cy = h * 0.5

        // 与安卓 getCornerR() 对应的取景框圆角（iOS 设计坐标 6）
        let cornerR: CGFloat = 6.0
        let clip = UIBezierPath(roundedRect: bounds, cornerRadius: cornerR)
        ctx.saveGState()
        clip.addClip()

        // 黑幕：state=3 时按 smooth(0.92, 1, f) 淡出
        let blackAlpha = 1.0 - bootSmooth(0.92, 1.0, f)
        ctx.setFillColor(UIColor.black.withAlphaComponent(blackAlpha).cgColor)
        ctx.fill(bounds)

        // 0.00–0.60：快门叶片
        if f < 0.60 {
            drawBlades(ctx: ctx, w: w, h: h, cx: cx, cy: cy, f: f)
        }

        // 0.62–1.00：HASSELBLAD 原版字标横向展开
        if f >= 0.62 {
            drawWordmark(ctx: ctx, w: w, h: h, cx: cx, cy: cy, f: f)
        }

        ctx.restoreGState()
    }

    private func addBlade(to path: UIBezierPath, cx: CGFloat, cy: CGFloat,
                          x: CGFloat, y: CGFloat, ww: CGFloat, hh: CGFloat) {
        // 安卓 IlOO0.II：平行四边形叶片，左右边按 -y*0.255 / -hh*0.255 倾斜
        let k: CGFloat = 0.255
        let yShift = -y * k
        let hShift = -hh * k
        let x0 = cx + x
        let y0 = cy + y
        let x1 = cx + x + ww
        let y1 = cy + y + hh
        path.move(to: CGPoint(x: x0 + yShift, y: y0))
        path.addLine(to: CGPoint(x: x1 + yShift, y: y0))
        path.addLine(to: CGPoint(x: x1 + hShift, y: y1))
        path.addLine(to: CGPoint(x: x0 + hShift, y: y1))
        path.close()
    }

    private func makeBladePath(w: CGFloat, h: CGFloat, cx: CGFloat, cy: CGFloat) -> UIBezierPath {
        let fMin = min(w, h) * 0.255
        let f9 = 0.195 * fMin          // 叶片宽度
        let f10 = fMin * 0.255
        let f11 = 0.145 * fMin
        let f12 = fMin * 0.5
        let f13 = (-f10 * 0.5) - f9
        let f14 = f10 * 0.5
        let f16 = fMin * 0.01

        let path = UIBezierPath()
        // ① 左上叶片
        addBlade(to: path, cx: cx, cy: cy, x: f13, y: -f12, ww: f9, hh: f12)
        // ② 右上叶片
        addBlade(to: path, cx: cx, cy: cy, x: f14, y: -f12, ww: f9, hh: f12)
        // ③ 下方斜叶片
        addBlade(to: path, cx: cx, cy: cy,
                 x: f13 - f11, y: f16 - f11 * 0.5,
                 ww: f9 * 0.5 + f14, hh: f16 + f11 * 0.5)
        // 安卓：path.computeBounds → offset 到中心 (cx, cy)
        let b = path.bounds
        path.apply(CGAffineTransform(translationX: cx - b.midX, y: cy - b.midY))
        return path
    }

    private func drawBlades(ctx: CGContext, w: CGFloat, h: CGFloat, cx: CGFloat, cy: CGFloat, f: CGFloat) {
        let fMin = min(w, h) * 0.255
        let path = makeBladePath(w: w, h: h, cx: cx, cy: cy)

        let glowIn = bootSmooth(0.2, 0.4, f)               // A
        let glowLevel = (1 - bootSmooth(0.49, 0.58, f)) * glowIn   // B
        let core = bootSmooth(0.28, 0.41, f) * (1 - bootSmooth(0.41, 0.51, f)) // C

        // 1) 背后径向光晕
        if glowLevel > 0.005 {
            let d = 1 - bootSmooth(0.2, 0.42, f)
            let center = CGPoint(x: cx - 0.12 * fMin * d, y: cy - 0.10 * fMin * d)
            let radius = max((glowIn * 0.28 + 0.48) * max(w, h), 1.0)

            let a0 = core * 0.30 + glowLevel * 0.52
            let a1 = core * 0.14 + glowLevel * 0.22
            let a2 = glowLevel * 0.08
            let colors = [
                bootColor(224.0 / 255.0, 232.0 / 255.0, 240.0 / 255.0, a0),
                bootColor(118.0 / 255.0, 130.0 / 255.0, 145.0 / 255.0, a1),
                bootColor(38.0 / 255.0, 44.0 / 255.0, 52.0 / 255.0, a2),
                bootColor(0, 0, 0, 0)
            ] as CFArray
            let locations: [CGFloat] = [0.0, 0.36, 0.72, 1.0]
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locations) {
                ctx.saveGState()
                ctx.addRect(bounds)
                ctx.clip()
                ctx.drawRadialGradient(grad, startCenter: center, startRadius: 0,
                                       endCenter: center, endRadius: radius, options: [])
                ctx.restoreGState()
            }
        }

        let appear = (1 - bootSmooth(0.51, 0.58, f)) * bootSmooth(0.03, 0.17, f) // E
        if appear > 0.005 {
            let fillSoft = bootSmooth(0.3, 0.44, f)       // F
            let outline = (1 - bootSmooth(0.48, 0.57, f)) * bootSmooth(0.28, 0.41, f) // G

            // 2) 多层圆角描边（3 → 2 → 1，由宽到窄）
            if outline > 0.01 {
                ctx.saveGState()
                ctx.setLineJoin(.round)
                ctx.setLineCap(.round)
                for i in stride(from: 3, through: 1, by: -1) {
                    let fi = CGFloat(i)
                    let lineW = 0.055 * fMin * fi
                    let alpha = bootClamp((core * 0.10 + 0.14 * outline) / fi)
                    ctx.setLineWidth(lineW)
                    ctx.setStrokeColor(bootColor(235.0 / 255.0, 242.0 / 255.0, 252.0 / 255.0, alpha))
                    ctx.addPath(path.cgPath)
                    ctx.strokePath()
                }
                ctx.restoreGState()
            }

            // 3) 叶片本体：沿左下 → 右上的线性渐变
            let f21 = 0.95 * fMin
            let fIl8 = bootSmooth(0.04, 0.43, f) * fMin
            let p0 = CGPoint(x: cx - f21 + 1.4 * fIl8, y: cy - 0.65 * fMin + 0.85 * fIl8)
            let p1 = CGPoint(x: p0.x + f21, y: p0.y + 0.70 * fMin)
            let fillColors = [
                bootColor(10.0 / 255.0, 12.0 / 255.0, 15.0 / 255.0, appear),
                bootColor(246.0 / 255.0, 250.0 / 255.0, 255.0 / 255.0, appear),
                bootColor(165.0 / 255.0, 174.0 / 255.0, 186.0 / 255.0, appear),
                bootColor(22.0 / 255.0, 25.0 / 255.0, 30.0 / 255.0, appear)
            ] as CFArray
            let fillStops: [CGFloat] = [0.0, 0.28, 0.58, 1.0]
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: fillColors, locations: fillStops) {
                ctx.saveGState()
                ctx.addPath(path.cgPath)
                ctx.clip()
                ctx.drawLinearGradient(grad, start: p0, end: p1,
                                       options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                ctx.restoreGState()
            }

            // 4) 叶片斜向高光描边
            let highlightA = bootClamp((1 - 0.8 * fillSoft) * appear * 190.0 / 255.0)
            if highlightA * 255.0 > 4.0 {
                let r = 0.55 * fMin
                let r2 = fMin * 0.45
                let h0 = CGPoint(x: cx - r, y: cy - r)
                let h1 = CGPoint(x: cx + r2, y: cy + r2)
                let hlColors = [
                    bootColor(240.0 / 255.0, 246.0 / 255.0, 1.0, highlightA),
                    bootColor(240.0 / 255.0, 246.0 / 255.0, 1.0, 0.0)
                ] as CFArray
                if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: hlColors, locations: [0, 1]) {
                    ctx.saveGState()
                    ctx.addPath(path.cgPath)
                    ctx.setLineWidth(max(1.2, 0.014 * fMin))
                    ctx.setLineJoin(.round)
                    ctx.setLineCap(.round)
                    ctx.replacePathWithStrokedPath()
                    ctx.clip()
                    ctx.drawLinearGradient(grad, start: h0, end: h1,
                                           options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                    ctx.restoreGState()
                }
            }

            // 5) 白色核心提亮
            if fillSoft > 0.005 {
                ctx.setFillColor(UIColor.white.withAlphaComponent(bootClamp(appear * fillSoft)).cgColor)
                ctx.addPath(path.cgPath)
                ctx.fillPath()
            }
        }
    }

    private func drawWordmark(ctx: CGContext, w: CGFloat, h: CGFloat, cx: CGFloat, cy: CGFloat, f: CGFloat) {
        let visibility = (1 - bootSmooth(0.89, 0.96, f)) * bootSmooth(0.62, 0.83, f) // H
        guard visibility > 0.005 else { return }
        let alpha = bootClamp(visibility)

        // 字标宽度 = 画布宽 × 0.42，高度按 1600×130 原图比例
        let markW = w * 0.42
        if let bmp = Self.wordmark, bmp.size.width > 0, bmp.size.height > 0 {
            let markH = bmp.size.height * markW / bmp.size.width
            let target = CGRect(x: cx - markW * 0.5, y: cy - markH * 0.5, width: markW, height: markH)
            let clipHalfW = ((bootSmooth(0.62, 0.81, f) * 0.32) + 0.20) * markW
            let clipHalfH = ((bootSmooth(0.64, 0.84, f) * 0.36) + 0.18) * markH
            let clipRect = CGRect(x: cx - clipHalfW, y: cy - clipHalfH - 2,
                                  width: clipHalfW * 2, height: (clipHalfH + 2) * 2)
            ctx.saveGState()
            ctx.clip(to: clipRect)
            bmp.draw(in: target, blendMode: .normal, alpha: alpha)
            ctx.restoreGState()
        } else {
            // 素材缺失时按安卓原版回退：衬线斜体居中 + 字距 0.34em
            let fontSize = w * 0.044
            let font = UIFont(name: "TimesNewRomanPS-BoldItalicMT", size: fontSize)
                ?? UIFont.boldSystemFont(ofSize: fontSize)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: UIColor.white.withAlphaComponent(alpha),
                .kern: fontSize * 0.34
            ]
            let text = "HASSELBLAD" as NSString
            let size = text.size(withAttributes: attrs)
            text.draw(at: CGPoint(x: cx - size.width * 0.5, y: cy - size.height * 0.5),
                      withAttributes: attrs)
        }
    }
}

struct X2DBootOverlay: UIViewRepresentable {
    let onFinish: () -> Void

    func makeUIView(context: Context) -> X2DBootCanvasView {
        let view = X2DBootCanvasView()
        view.onFinish = onFinish
        return view
    }

    func updateUIView(_ uiView: X2DBootCanvasView, context: Context) {
        uiView.onFinish = onFinish
    }

    static func dismantleUIView(_ uiView: X2DBootCanvasView, coordinator: ()) {
        uiView.stop()
    }
}
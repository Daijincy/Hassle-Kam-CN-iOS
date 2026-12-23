import UIKit
import CoreImage

// MARK: - 图像处理管线（滤镜 / 多帧合成 / 双重曝光 / 超分 / 相框水印）

final class ImagePipeline {

    static let context: CIContext = CIContext(options: nil)

    static let colorSpace = CGColorSpaceCreateDeviceRGB()

    // MARK: 配方

    static func effectiveRecipe(for grade: GradeSettings) -> FilterRecipe {
        var r = grade.filter.recipe
        let s = max(0.0, min(1.0, grade.strength))

        // 滤镜强度：把各项参数向“原图”靠拢
        r.exposure *= s
        r.contrast = 1.0 + (r.contrast - 1.0) * s
        if r.mono {
            // 黑白滤镜的“去饱和”也要随强度线性退回：s=1 全黑白，s=0 原图彩色。
            // 旧实现只在 mono=true 时强制饱和度为 0，导致强度滑块对黑白滤镜完全失效。
            r.saturation = 1.0 - s
            r.mono = false
        } else {
            r.saturation = 1.0 + (r.saturation - 1.0) * s
        }
        r.vibrance *= s
        r.temperature = 6500.0 + (r.temperature - 6500.0) * s
        r.tint *= s
        r.highlight = 1.0 - (1.0 - r.highlight) * s
        r.shadow *= s
        r.grain *= s
        r.vignette *= s
        r.sepia *= s
        r.fade *= s
        r.bloom *= s

        // LUNA.HDR 开关：关闭时不做高光压制与阴影提亮
        if !grade.hdr {
            r.highlight = 1.0
            r.shadow = 0.0
        }

        // 调色滑块
        r.contrast += grade.contrastBias * 0.35
        r.saturation += grade.saturationBias * 0.55
        r.temperature += grade.temperatureBias * 2400.0
        r.grain = max(0.0, r.grain + grade.grainBias * 0.45)

        r.contrast = max(0.55, min(1.7, r.contrast))
        r.saturation = max(0.0, min(1.9, r.saturation))
        r.temperature = max(3800.0, min(9800.0, r.temperature))
        r.grain = max(0.0, min(0.85, r.grain))
        r.vignette = max(0.0, min(0.9, r.vignette))
        r.exposure = max(-1.2, min(1.2, r.exposure))
        return r
    }

    // MARK: 基础工具

    /// 归一化图片方向，返回方向朝上的新图（若本身朝上则原样返回）
    static func normalized(_ image: UIImage) -> UIImage {
        if image.imageOrientation == .up && image.scale == 1.0 { return image }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }

    static func toCIImage(_ image: UIImage) -> CIImage {
        let up = normalized(image)
        if let cg = up.cgImage {
            return CIImage(cgImage: cg)
        }
        return CIImage(color: CIColor(red: 0.1, green: 0.1, blue: 0.1)).cropped(to: CGRect(origin: .zero, size: up.size))
    }

    static func render(_ ci: CIImage, targetWidth: CGFloat? = nil) -> UIImage? {
        let extent = ci.extent
        guard extent.width > 1, extent.height > 1, !extent.isInfinite else { return nil }
        var out = ci
        if let tw = targetWidth, extent.width > tw {
            let scale = tw / extent.width
            out = ci.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        }
        guard let cg = context.createCGImage(out, from: out.extent) else { return nil }
        return UIImage(cgImage: cg)
    }

    private static func apply(_ name: String, _ image: CIImage, _ params: [String: Any]) -> CIImage {
        guard let f = CIFilter(name: name) else { return image }
        f.setValue(image, forKey: kCIInputImageKey)
        for (k, v) in params { f.setValue(v, forKey: k) }
        return f.outputImage ?? image
    }

    private static func mix(_ top: CIImage, with bottom: CIImage, amount: Double) -> CIImage {
        let a = max(0.0, min(1.0, amount))
        if a <= 0.001 { return bottom }
        if a >= 0.999 { return top.cropped(to: bottom.extent) }
        let mask = CIImage(color: CIColor(red: a, green: a, blue: a, alpha: 1.0)).cropped(to: bottom.extent)
        let mixed = apply("CIBlendWithMask", top, [
            kCIInputBackgroundImageKey: bottom,
            kCIInputMaskImageKey: mask
        ])
        return mixed.cropped(to: bottom.extent)
    }

    // MARK: 核心调色

    static func grade(ci input: CIImage, recipe: FilterRecipe) -> CIImage {
        let extent = input.extent
        var img = input

        if abs(recipe.exposure) > 0.002 {
            img = apply("CIExposureAdjust", img, [kCIInputEVKey: recipe.exposure])
        }

        if abs(recipe.temperature - 6500.0) > 25.0 || abs(recipe.tint) > 0.5 {
            img = apply("CITemperatureAndTint", img, [
                "inputNeutral": CIVector(x: CGFloat(recipe.temperature), y: CGFloat(recipe.tint)),
                "inputTargetNeutral": CIVector(x: 6500, y: 0)
            ])
        }

        if recipe.highlight < 0.999 || recipe.shadow > 0.001 {
            img = apply("CIHighlightShadowAdjust", img, [
                "inputHighlightAmount": recipe.highlight,
                "inputShadowAmount": recipe.shadow
            ])
        }

        if abs(recipe.vibrance) > 0.002 {
            img = apply("CIVibrance", img, ["inputAmount": recipe.vibrance])
        }

        let sat = recipe.mono ? 0.0 : recipe.saturation
        if abs(sat - 1.0) > 0.002 || abs(recipe.contrast - 1.0) > 0.002 {
            img = apply("CIColorControls", img, [
                kCIInputSaturationKey: sat,
                kCIInputContrastKey: recipe.contrast,
                kCIInputBrightnessKey: 0.0
            ])
        }

        if recipe.sepia > 0.002 && !recipe.mono {
            img = apply("CISepiaTone", img, [kCIInputIntensityKey: recipe.sepia])
        }

        if recipe.fade > 0.002 {
            let f = recipe.fade
            img = apply("CIToneCurve", img, [
                "inputPoint0": CIVector(x: 0.0, y: 0.055 * f),
                "inputPoint1": CIVector(x: 0.25, y: 0.25 + 0.035 * f),
                "inputPoint2": CIVector(x: 0.5, y: 0.5),
                "inputPoint3": CIVector(x: 0.75, y: 0.75 + 0.012 * f),
                "inputPoint4": CIVector(x: 1.0, y: 1.0 - 0.025 * f)
            ])
        }

        if recipe.bloom > 0.002 {
            img = apply("CIBloom", img, [
                kCIInputRadiusKey: 14.0,
                kCIInputIntensityKey: recipe.bloom
            ])
        }

        if recipe.vignette > 0.002 {
            img = apply("CIVignette", img, [
                kCIInputIntensityKey: recipe.vignette * 1.15,
                kCIInputRadiusKey: 1.55
            ])
        }

        if recipe.grain > 0.004 {
            if let noise = CIFilter(name: "CIRandomGenerator")?.outputImage?.cropped(to: extent) {
                let gray = apply("CIColorControls", noise, [
                    kCIInputSaturationKey: 0.0,
                    kCIInputContrastKey: 1.05,
                    kCIInputBrightnessKey: 0.0
                ])
                let grained = apply("CISoftLightBlendMode", gray, [kCIInputBackgroundImageKey: img])
                img = mix(grained, with: img, amount: min(1.0, recipe.grain * 1.6))
            }
        }

        return img.cropped(to: extent)
    }

    // MARK: 预览帧

    /// 对相机视频帧做实时调色，返回可直接显示的低分辨率图片
    static func previewFrame(from pixelBuffer: CVPixelBuffer, grade: GradeSettings, maxWidth: CGFloat) -> UIImage? {
        let base = CIImage(cvPixelBuffer: pixelBuffer)
        let recipe = effectiveRecipe(for: grade)
        let graded = self.grade(ci: base, recipe: recipe)
        return render(graded, targetWidth: maxWidth)
    }

    // MARK: 静态照片

    static func processPhoto(_ image: UIImage, grade: GradeSettings) -> UIImage {
        let ci = toCIImage(image)
        let recipe = effectiveRecipe(for: grade)
        let graded = self.grade(ci: ci, recipe: recipe)
        return render(graded) ?? normalized(image)
    }

    static func crop(_ image: UIImage, toAspect aspect: CGFloat) -> UIImage {
        let up = normalized(image)
        guard let cg = up.cgImage else { return up }
        let w = CGFloat(cg.width)
        let h = CGFloat(cg.height)
        let current = w / h
        var rect = CGRect(x: 0, y: 0, width: w, height: h)
        if current > aspect {
            let nw = (h * aspect).rounded()
            rect = CGRect(x: ((w - nw) / 2.0).rounded(), y: 0, width: nw, height: h)
        } else if current < aspect {
            let nh = (w / aspect).rounded()
            rect = CGRect(x: 0, y: ((h - nh) / 2.0).rounded(), width: w, height: nh)
        }
        guard let cropped = cg.cropping(to: rect) else { return up }
        return UIImage(cgImage: cropped)
    }

    // MARK: 多帧 HDR 合成（LUNA 高质量 / 夜景 / LUNA UP 共用）

    static func mergeHDR(frames: [UIImage]) -> UIImage? {
        let valid = frames.compactMap { normalized($0).cgImage.map { UIImage(cgImage: $0) } }
        guard let first = valid.first else { return nil }
        if valid.count == 1 { return first }
        let firstCI = toCIImage(first)
        let extent = firstCI.extent
        // 各帧权重之和归一化为 1.0。Core Image 是预乘 alpha 工作流：
        // RGB 与 alpha 必须乘以同一个权重（旧代码 alpha 固定为 1，累加后 alpha=N，
        // 显示端反预乘会把合成结果压暗约 1/N，夜景/HQ 多帧亮度异常）。
        let weight = min(0.72, 1.0 / Double(valid.count))
        var acc: CIImage?
        for frame in valid {
            var ci = toCIImage(frame)
            if abs(ci.extent.width - extent.width) > 2 || abs(ci.extent.height - extent.height) > 2 {
                let sx = extent.width / max(1, ci.extent.width)
                let sy = extent.height / max(1, ci.extent.height)
                ci = ci.transformed(by: CGAffineTransform(scaleX: sx, y: sy))
            }
            let scaled = apply("CIColorMatrix", ci, [
                "inputRVector": CIVector(x: CGFloat(weight), y: 0, z: 0, w: 0),
                "inputGVector": CIVector(x: 0, y: CGFloat(weight), z: 0, w: 0),
                "inputBVector": CIVector(x: 0, y: 0, z: CGFloat(weight), w: 0),
                "inputAVector": CIVector(x: 0, y: 0, z: 0, w: CGFloat(weight))
            ])
            if let previous = acc {
                acc = apply("CIAdditionCompositing", scaled, [kCIInputBackgroundImageKey: previous])
            } else {
                acc = scaled
            }
        }
        guard let result = acc?.cropped(to: extent) else { return first }
        return render(result) ?? first
    }

    /// 夜景：降噪 + 提亮暗部 + 艺术调色
    static func nightEnhance(_ image: UIImage, grade: GradeSettings) -> UIImage {
        let ci = toCIImage(image)
        var recipe = effectiveRecipe(for: grade)
        recipe.shadow = max(recipe.shadow, 0.48)
        recipe.highlight = min(recipe.highlight, 0.72)
        recipe.exposure += 0.28
        recipe.vibrance = max(recipe.vibrance, 0.22)
        recipe.vignette = max(recipe.vignette, 0.2)
        var img = self.grade(ci: ci, recipe: recipe)
        img = apply("CINoiseReduction", img, ["inputNoiseLevel": 0.035, "inputSharpness": 0.45])
        return render(img.cropped(to: ci.extent)) ?? normalized(image)
    }

    /// LUNA UP：复刻安卓原版「100MP 插值」的像素目标逻辑
    /// - 竖幅 / 4:3（h × 5 > w × 3）：目标约 1 亿像素；宽幅：目标约 5800 万像素（原版文案「超高像素 · 55.8 MP」）
    /// - 线性倍率 = min(1.5, √(目标 ÷ 原像素))，上限 1.5×（与原版 smali 中 0x5f5e100 / 0x3750280 及 1.5f 一致）
    /// - 原版本质是插值放大（「100MP 插值」），并非 AI 超分；这里用 Lanczos 重采样 + UnsharpMask 细节增强
    /// 返回放大后的图、实际线性倍率、目标像素数
    static func upsampleLunaUp(_ image: UIImage) -> (image: UIImage, factor: CGFloat, targetPixels: Int) {
        let base = normalized(image)
        guard let cg = base.cgImage else { return (base, 1, 0) }
        let w = CGFloat(cg.width), h = CGFloat(cg.height)
        guard w > 0, h > 0 else { return (base, 1, 0) }
        let target: Double = (h * 5 > w * 3) ? 100_000_000 : 58_000_000
        let factor = CGFloat(min(1.5, sqrt(target / Double(w * h))))
        guard factor > 1.001 else { return (base, 1, Int(w * h)) }
        let ci = toCIImage(base)
        let scaled = apply("CILanczosScaleTransform", ci, [
            kCIInputScaleKey: factor,
            kCIInputAspectRatioKey: 1.0
        ])
        let sharp = apply("CIUnsharpMask", scaled, [
            kCIInputRadiusKey: 2.2,
            kCIInputIntensityKey: 0.38
        ])
        let ext = scaled.extent
        let out = render(sharp.cropped(to: ext).transformed(by: CGAffineTransform(translationX: -ext.origin.x, y: -ext.origin.y)))
        guard let final = out else { return (base, 1, Int(w * h)) }
        return (final, factor, Int(final.cgImage.map { CGFloat($0.width * $0.height) } ?? target))
    }

    /// LUNA UP：超分辨率放大（Lanczos）+ 轻度锐化（旧接口，保留兼容）
    static func upscale(_ image: UIImage, factor: CGFloat = 1.6) -> UIImage {
        let ci = toCIImage(image)
        let scaled = apply("CILanczosScaleTransform", ci, [
            kCIInputScaleKey: factor,
            kCIInputAspectRatioKey: 1.0
        ])
        let sharp = apply("CIUnsharpMask", scaled, [
            kCIInputRadiusKey: 2.2,
            kCIInputIntensityKey: 0.38
        ])
        let target = scaled.extent
        return render(sharp.cropped(to: target).transformed(by: CGAffineTransform(translationX: -target.origin.x, y: -target.origin.y))) ?? normalized(image)
    }

    /// 双重曝光：滤色叠加两次曝光
    static func blendDoubleExposure(first: UIImage, second: UIImage) -> UIImage {
        let a = toCIImage(first)
        let b = toCIImage(second)
        let extent = a.extent
        var adjusted = b
        if abs(b.extent.width - extent.width) > 2 || abs(b.extent.height - extent.height) > 2 {
            let sx = extent.width / max(1, b.extent.width)
            let sy = extent.height / max(1, b.extent.height)
            adjusted = b.transformed(by: CGAffineTransform(scaleX: sx, y: sy))
        }
        let screened = apply("CIScreenBlendMode", adjusted, [kCIInputBackgroundImageKey: a])
        return render(screened.cropped(to: extent)) ?? normalized(second)
    }

    // MARK: - 相框 / 水印

    /// 快门时间格式化为 "1/60s" 或 "2.5s"
    static func formatShutter(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds > 0 else { return "" }
        if seconds >= 1.0 { return String(format: "%.1fs", seconds) }
        let denom = max(1, Int((1.0 / seconds).rounded()))
        return "1/\(denom)s"
    }

    /// 信息行：画幅比例 · 真实快门 · 真实光圈 · 真实 ISO · EV（缺少实测参数时省略对应项，不再写死假 EXIF）
    static func infoLine(skin: CameraSkin, mode: CaptureMode, grade: GradeSettings, wide169: Bool, exif: ExifSnapshot?) -> String {
        let ratio = wide169 ? "16:9" : "4:3"
        var parts: [String] = [ratio]
        if let exif = exif {
            if let t = exif.exposureTime, t > 0 {
                let s = formatShutter(t)
                if !s.isEmpty { parts.append(s) }
            }
            if let f = exif.fNumber, f > 0 { parts.append(String(format: "f/%.1f", f)) }
            if let iso = exif.iso, iso > 0 { parts.append(String(format: "ISO %.0f", iso)) }
        }
        parts.append("EV " + String(format: "%+.1f", grade.ev))
        return parts.joined(separator: " · ")
    }

    private static func drawText(_ text: String, font: UIFont, color: UIColor, tracking: CGFloat = 0, alignment: NSTextAlignment = .center, rect: CGRect) {
        let para = NSMutableParagraphStyle()
        para.alignment = alignment
        para.lineBreakMode = .byTruncatingTail
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .kern: tracking,
            .paragraphStyle: para
        ]
        (text as NSString).draw(in: rect, withAttributes: attrs)
    }

    private static func serifBoldItalic(_ size: CGFloat) -> UIFont {
        return UIFont(name: "TimesNewRomanPS-BoldItalicMT", size: size) ?? UIFont.boldSystemFont(ofSize: size)
    }

    private static func serifRegular(_ size: CGFloat) -> UIFont {
        return UIFont(name: "TimesNewRomanPSMT", size: size) ?? UIFont.systemFont(ofSize: size)
    }

    // MARK: - 品牌字标素材（安卓原版 APK 素材：透明底 PNG + 矢量 PDF）

    static let inkColor = UIColor(red: 0.10, green: 0.10, blue: 0.11, alpha: 1.0)
    static let softInkColor = UIColor(red: 0.36, green: 0.36, blue: 0.38, alpha: 1.0)

    /// 给单色透明底蒙版着色：保留字形 alpha，把颜色替换为指定颜色（纯颜色 × 字形蒙版）。
    /// 亮底（相纸）传深墨色 = 反色；暗底 / 照片上传白色。
    static func tintedMask(cg: CGImage, size: CGSize, color: UIColor) -> UIImage? {
        guard size.width > 0, size.height > 0 else { return nil }
        let fmt = UIGraphicsImageRendererFormat.default()
        fmt.scale = 1.0
        fmt.opaque = false
        return UIGraphicsImageRenderer(size: size, format: fmt).image { ctx in
            let rect = CGRect(origin: .zero, size: size)
            ctx.cgContext.saveGState()
            // 1) 用目标颜色铺满整张画布
            ctx.cgContext.setFillColor(color.cgColor)
            ctx.cgContext.fill(rect)
            // 2) destinationIn：只保留字标有像素（alpha）的地方 → 结果 = 目标颜色 × 字形蒙版
            ctx.cgContext.translateBy(x: 0, y: size.height)
            ctx.cgContext.scaleBy(x: 1, y: -1)
            ctx.cgContext.setBlendMode(.destinationIn)
            ctx.cgContext.draw(cg, in: rect)
            ctx.cgContext.restoreGState()
        }
    }

    /// 给单色（白字透明底）位图 PNG 字标着色（用于白色原版字标）
    static func tintedMark(_ name: String, color: UIColor) -> UIImage? {
        guard let base = UIImage(named: name), let cg = base.cgImage else { return nil }
        return tintedMask(cg: cg, size: base.size, color: color)
    }

    /// 从矢量 PDF 字标（透明底、纯黑填充）渲染指定像素高度的锐利蒙版，再按目标颜色着色。
    /// 用于反色后的黑色 / 灰色字标：矢量路径按目标像素重新光栅化，不受位图分辨率限制。
    /// - Parameter height: 蒙版像素高度（应不小于成片里字标的最大绘制高度）
    static func vectorTintedMark(_ name: String, color: UIColor, height: CGFloat) -> UIImage? {
        guard let vec = UIImage(named: name), vec.size.width > 0, vec.size.height > 0 else { return nil }
        let aspect = vec.size.width / vec.size.height
        let h = max(1.0, height.rounded())
        let w = max(1.0, (h * aspect).rounded())
        let size = CGSize(width: w, height: h)
        let fmt = UIGraphicsImageRendererFormat.default()
        fmt.scale = 1.0
        fmt.opaque = false
        // PDF 矢量子图按 size 重新绘制，边缘保持锐利；只取 alpha 作为字形蒙版
        let mask = UIGraphicsImageRenderer(size: size, format: fmt).image { _ in
            vec.draw(in: CGRect(origin: .zero, size: size))
        }
        guard let cg = mask.cgImage else { return nil }
        return tintedMask(cg: cg, size: size, color: color)
    }

    /// 按等比矩形绘制字标图片（不拉伸）
    static func drawMark(_ image: UIImage?, in rect: CGRect, alpha: CGFloat = 1.0) {
        guard let image = image else { return }
        image.draw(in: rect, blendMode: .normal, alpha: alpha)
    }

    /// 生成带相框 / 水印的成片（纯值参数，可在后台线程安全调用）
    static func composeFrame(image: UIImage, style: FrameStyle, mode: CaptureMode, aspect: CGFloat, ev: Double,
                             grade gradeIn: GradeSettings, skin: CameraSkin, wide169: Bool,
                             watermarkEnabled: Bool, model name: String, exif: ExifSnapshot?) -> UIImage {
        if style == .none { return image }
        let photo = normalized(image)
        let W = photo.size.width
        let H = photo.size.height
        var grade = gradeIn
        grade.ev = ev
        let info = infoLine(skin: skin, mode: mode, grade: grade, wide169: wide169, exif: exif)
        let model = name.isEmpty ? "Hassle Kam CN" : name
        let paper = UIColor(red: 0.957, green: 0.945, blue: 0.925, alpha: 1.0)
        let ink = inkColor
        let softInk = softInkColor

        // 原版素材宽高比：HASSELBLAD 字标 1600×130；字标 + CREATE TO INSPIRE 1600×275；
        // XPAN 线稿标 738×260；luna. 手写标 2338×868
        let markAspect: CGFloat = 1600.0 / 130.0
        let tagAspect: CGFloat = 1600.0 / 275.0
        let xpanAspect: CGFloat = 738.0 / 260.0
        let lunaAspect: CGFloat = 2338.0 / 868.0

        switch style {

        case .logoModel:
            let format = UIGraphicsImageRendererFormat.default()
            format.scale = 1.0
            format.opaque = true
            return UIGraphicsImageRenderer(size: CGSize(width: W, height: H), format: format).image { _ in
                photo.draw(in: CGRect(x: 0, y: 0, width: W, height: H))
                let sh = max(14.0, W * 0.030)
                let markW = sh * markAspect
                let right = W * 0.95
                let markRect = CGRect(x: right - markW, y: H - sh * 1.95, width: markW, height: sh)
                if let mark = BrandAssets.wordmarkWhite {
                    // 照片上 → 保持白色原版字标
                    drawMark(mark, in: markRect, alpha: 0.92)
                    if watermarkEnabled {
                        let fs = sh * 0.74
                        let th = fs * 1.5
                        let x0 = W * 0.05
                        let gap = sh * 0.55
                        drawText("\(model)   |", font: serifRegular(fs), color: UIColor.white.withAlphaComponent(0.92), tracking: 1.0, alignment: .right,
                                 rect: CGRect(x: x0, y: markRect.midY - th / 2.0, width: max(10, markRect.minX - gap - x0), height: th))
                    }
                } else {
                    let text = watermarkEnabled ? "\(model)   |   HASSELBLAD" : "HASSELBLAD"
                    let sh2 = max(14.0, W * 0.026)
                    drawText(text, font: serifRegular(sh2), color: UIColor.white.withAlphaComponent(0.92), tracking: 1.2, alignment: .right,
                             rect: CGRect(x: W * 0.05, y: H - sh2 * 2.4, width: W * 0.9, height: sh2 * 1.6))
                }
            }

        case .logoOnly:
            let format = UIGraphicsImageRendererFormat.default()
            format.scale = 1.0
            format.opaque = true
            return UIGraphicsImageRenderer(size: CGSize(width: W, height: H), format: format).image { _ in
                photo.draw(in: CGRect(x: 0, y: 0, width: W, height: H))
                if let tag = BrandAssets.wordmarkTagWhite {
                    // 原版「HASSELBLAD + CREATE TO INSPIRE」组合字标，白色直出
                    let th = max(28.0, W * 0.050)
                    let tw = th * tagAspect
                    drawMark(tag, in: CGRect(x: (W - tw) / 2.0, y: H - th * 1.35, width: tw, height: th), alpha: 0.9)
                } else {
                    let sh = max(13.0, W * 0.022)
                    drawText("H A S S E L B L A D", font: serifRegular(sh), color: UIColor.white.withAlphaComponent(0.9), tracking: 2.2,
                             rect: CGRect(x: W * 0.1, y: H - sh * 2.6, width: W * 0.8, height: sh * 1.6))
                    drawText("CREATE TO INSPIRE", font: UIFont.systemFont(ofSize: sh * 0.52, weight: .medium), color: UIColor.white.withAlphaComponent(0.75), tracking: 3.0,
                             rect: CGRect(x: W * 0.1, y: H - sh * 1.6, width: W * 0.8, height: sh))
                }
            }

        case .classic, .lunaClassic, .noel:
            let top = H * 0.080
            let bottom = H * 0.120
            let side = W * 0.030
            let canvas = CGSize(width: W + side * 2, height: top + H + bottom)
            let format = UIGraphicsImageRendererFormat.default()
            format.scale = 1.0
            format.opaque = true
            return UIGraphicsImageRenderer(size: canvas, format: format).image { ctx in
                paper.setFill()
                ctx.cgContext.fill(CGRect(origin: .zero, size: canvas))
                photo.draw(in: CGRect(x: side, y: top, width: W, height: H))
                if style == .lunaClassic, let luna = BrandAssets.luna {
                    // luna. 原版手写字标（深墨 + 红点），浅色相纸上原色直出
                    let lh = top * 0.66
                    let lw = lh * lunaAspect
                    drawMark(luna, in: CGRect(x: (canvas.width - lw) / 2.0, y: top * 0.5 - lh / 2.0, width: lw, height: lh))
                } else if style != .lunaClassic, let mark = BrandAssets.wordmarkInk {
                    // 相纸为浅色底 → 字标反色成深墨
                    let mh = top * 0.40
                    let mw = mh * markAspect
                    drawMark(mark, in: CGRect(x: (canvas.width - mw) / 2.0, y: top * 0.5 - mh / 2.0, width: mw, height: mh))
                } else {
                    // 素材缺失时回退到系统衬线字
                    let titleFont = serifBoldItalic(top * 0.46)
                    let brand = style == .lunaClassic ? "luna." : "H A S S E L B L A D"
                    drawText(brand, font: style == .lunaClassic ? UIFont.italicSystemFont(ofSize: top * 0.52) : titleFont,
                             color: ink, tracking: style == .lunaClassic ? 0 : 2.0,
                             rect: CGRect(x: side, y: top * 0.16, width: W, height: top * 0.68))
                }
                if style == .noel {
                    // 雪点装饰
                    let dots: [(CGFloat, CGFloat, CGFloat, UIColor)] = [
                        (0.06, 0.24, 0.30, UIColor(red: 0.80, green: 0.16, blue: 0.18, alpha: 0.85)),
                        (0.94, 0.24, 0.30, UIColor(red: 0.20, green: 0.42, blue: 0.72, alpha: 0.85)),
                        (0.10, 0.76, 0.22, UIColor(red: 0.20, green: 0.42, blue: 0.72, alpha: 0.75)),
                        (0.90, 0.76, 0.22, UIColor(red: 0.80, green: 0.16, blue: 0.18, alpha: 0.75))
                    ]
                    for d in dots {
                        let r = canvas.width * 0.012 + top * d.2 * 0.2
                        let c = CGPoint(x: canvas.width * d.0, y: d.1 < 0.5 ? top * 0.52 : canvas.height - bottom * 0.55)
                        d.3.setFill()
                        ctx.cgContext.fillEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
                    }
                }
                if watermarkEnabled {
                    let line = "\(model)  ·  \(info)"
                    drawText(line, font: UIFont.systemFont(ofSize: bottom * 0.24, weight: .regular), color: softInk, tracking: 0.6,
                             rect: CGRect(x: side, y: top + H + bottom * 0.12, width: W, height: bottom * 0.36))
                    drawText("CREATE TO INSPIRE", font: UIFont.systemFont(ofSize: bottom * 0.17, weight: .medium), color: softInk.withAlphaComponent(0.8), tracking: 2.4,
                             rect: CGRect(x: side, y: top + H + bottom * 0.50, width: W, height: bottom * 0.28))
                }
            }

        case .gallery, .lunaSpecBar:
            let side = W * 0.055
            let top = H * 0.055 + side
            let bottom = H * 0.07 + side
            let canvas = CGSize(width: W + side * 2, height: top + H + bottom)
            let format = UIGraphicsImageRendererFormat.default()
            format.scale = 1.0
            format.opaque = true
            return UIGraphicsImageRenderer(size: canvas, format: format).image { ctx in
                UIColor(red: 0.985, green: 0.98, blue: 0.972, alpha: 1.0).setFill()
                ctx.cgContext.fill(CGRect(origin: .zero, size: canvas))
                photo.draw(in: CGRect(x: side, y: top, width: W, height: H))
                // 左上角品牌标：luna 用原版手写字标；XPAN 用原版线稿字标（浅底反色为深墨）
                if style == .lunaSpecBar, let luna = BrandAssets.luna {
                    let lh = top * 0.52
                    let lw = lh * lunaAspect
                    drawMark(luna, in: CGRect(x: side, y: top * 0.5 - lh / 2.0, width: lw, height: lh))
                } else if style == .gallery, let xpan = BrandAssets.xpanInk {
                    let lh = top * 0.52
                    let lw = lh * xpanAspect
                    drawMark(xpan, in: CGRect(x: side, y: top * 0.5 - lh / 2.0, width: lw, height: lh))
                } else {
                    let logo = style == .lunaSpecBar ? "luna." : "X P A N"
                    drawText(logo, font: style == .lunaSpecBar ? UIFont.italicSystemFont(ofSize: top * 0.42) : serifBoldItalic(top * 0.40), color: ink, tracking: style == .lunaSpecBar ? 0 : 2.0,
                             alignment: .left, rect: CGRect(x: side, y: top * 0.22, width: W * 0.5, height: top * 0.6))
                }
                // 居中 HASSELBLAD 字标：浅色相纸底 → 反色为软墨
                if let mark = BrandAssets.wordmarkSoftInk {
                    let mh = top * 0.26
                    let mw = mh * markAspect
                    drawMark(mark, in: CGRect(x: (canvas.width - mw) / 2.0, y: top * 0.5 - mh / 2.0, width: mw, height: mh))
                } else {
                    drawText("H A S S E L B L A D", font: serifRegular(top * 0.26), color: softInk, tracking: 1.6, alignment: .center,
                             rect: CGRect(x: side, y: top * 0.28, width: W, height: top * 0.5))
                }
                if watermarkEnabled {
                    drawText(info, font: UIFont.systemFont(ofSize: bottom * 0.22, weight: .regular), color: softInk, tracking: 0.5,
                             rect: CGRect(x: side, y: top + H + bottom * 0.2, width: W, height: bottom * 0.3))
                    drawText(model, font: UIFont.systemFont(ofSize: bottom * 0.24, weight: .semibold), color: ink, tracking: 1.0,
                             rect: CGRect(x: side, y: top + H + bottom * 0.48, width: W, height: bottom * 0.32))
                }
            }

        case .specBar:
            let side = W * 0.022
            let top = H * 0.022 + side * 1.1
            let bottom = H * 0.045 + side
            let canvas = CGSize(width: W + side * 2, height: top + H + bottom)
            let format = UIGraphicsImageRendererFormat.default()
            format.scale = 1.0
            format.opaque = true
            return UIGraphicsImageRenderer(size: canvas, format: format).image { ctx in
                UIColor(red: 0.98, green: 0.975, blue: 0.965, alpha: 1.0).setFill()
                ctx.cgContext.fill(CGRect(origin: .zero, size: canvas))
                photo.draw(in: CGRect(x: side, y: top, width: W, height: H))
                if watermarkEnabled {
                    drawText("\(model)  |  \(info)", font: UIFont.monospacedSystemFont(ofSize: top * 0.42, weight: .medium), color: softInk, tracking: 0.4, alignment: .right,
                             rect: CGRect(x: side, y: top * 0.24, width: W, height: top * 0.62))
                }
            }

        case .photoBackground:
            let side = W * 0.075
            let top = H * 0.105
            let bottom = H * 0.135
            let canvas = CGSize(width: W + side * 2, height: top + H + bottom)
            let format = UIGraphicsImageRendererFormat.default()
            format.scale = 1.0
            format.opaque = true
            // 背景：照片模糊放大
            let bgCI = toCIImage(photo)
            let blurred = apply("CIGaussianBlur", bgCI, [kCIInputRadiusKey: 32.0])
            let bgCrop = CGRect(x: bgCI.extent.midX - canvas.width / 2, y: bgCI.extent.midY - canvas.height / 2, width: canvas.width, height: canvas.height)
            let bgImage = render(blurred.cropped(to: bgCrop)) ?? photo
            return UIGraphicsImageRenderer(size: canvas, format: format).image { ctx in
                bgImage.draw(in: CGRect(origin: .zero, size: canvas))
                UIColor(white: 0.05, alpha: 0.45).setFill()
                ctx.cgContext.fill(CGRect(origin: .zero, size: canvas))
                photo.draw(in: CGRect(x: side, y: top, width: W, height: H))
                if let mark = BrandAssets.wordmarkWhite {
                    // 暗色模糊底 → 保持白色原版字标
                    let mh = top * 0.34
                    let mw = mh * markAspect
                    drawMark(mark, in: CGRect(x: (canvas.width - mw) / 2.0, y: top * 0.5 - mh / 2.0, width: mw, height: mh), alpha: 0.94)
                } else {
                    drawText("H A S S E L B L A D", font: serifBoldItalic(top * 0.36), color: UIColor.white.withAlphaComponent(0.94), tracking: 2.2,
                             rect: CGRect(x: 0, y: top * 0.20, width: canvas.width, height: top * 0.6))
                }
                if watermarkEnabled {
                    drawText(model, font: UIFont.systemFont(ofSize: bottom * 0.24, weight: .semibold), color: UIColor.white.withAlphaComponent(0.95), tracking: 1.0,
                             rect: CGRect(x: 0, y: top + H + bottom * 0.14, width: canvas.width, height: bottom * 0.3))
                    drawText(info, font: UIFont.systemFont(ofSize: bottom * 0.19, weight: .regular), color: UIColor.white.withAlphaComponent(0.75), tracking: 0.5,
                             rect: CGRect(x: 0, y: top + H + bottom * 0.48, width: canvas.width, height: bottom * 0.3))
                }
            }

        case .none:
            return photo
        }
    }
}

// MARK: - 品牌字标（原版素材预着色缓存）

/// 懒加载并缓存各配色的品牌字标：
/// - `wordmarkWhite` / `wordmarkTagWhite`：白字原版位图（1600px 宽 ≥ 成片里的最大绘制尺寸），用于照片、暗底；
/// - `wordmarkInk` / `wordmarkSoftInk`：矢量 PDF `hb_wordmark_vec.pdf` 渲染的黑色 / 灰色反色字标，用于浅色相纸；
/// - `xpanInk`：矢量 PDF `xpan_logo_vec.pdf` 渲染的黑色 XPAN 线稿标；
/// - `luna`：矢量 PDF `luna_wordmark_vec.pdf`（自带深墨 + 红点，透明底），缺失时回退位图 PNG。
enum BrandAssets {
    static let wordmarkWhite: UIImage? = ImagePipeline.tintedMark("hb_wordmark", color: .white)
    static let wordmarkTagWhite: UIImage? = ImagePipeline.tintedMark("hb_wordmark_tag", color: .white)

    // 黑色（反色）字标：全部来自矢量 PDF，按 192px / 384px 高的蒙版光栅化后着色（成片里最大绘制高度约 100px / 202px）
    static let wordmarkInk: UIImage? = ImagePipeline.vectorTintedMark("hb_wordmark_vec.pdf", color: ImagePipeline.inkColor, height: 192)
    static let wordmarkSoftInk: UIImage? = ImagePipeline.vectorTintedMark("hb_wordmark_vec.pdf", color: ImagePipeline.softInkColor, height: 192)
    static let xpanInk: UIImage? = ImagePipeline.vectorTintedMark("xpan_logo_vec.pdf", color: ImagePipeline.inkColor, height: 384)

    static let luna: UIImage? = UIImage(named: "luna_wordmark_vec.pdf") ?? UIImage(named: "luna_wordmark_dark")
}

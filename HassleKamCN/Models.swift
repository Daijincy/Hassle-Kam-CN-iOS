import SwiftUI
import UIKit

// MARK: - 机身皮肤（对应安卓版 XPAN 宽幅界面 / Hasselblad X2D II 机身界面）

enum CameraSkin: String, CaseIterable, Identifiable {
    case xpan
    case x2d

    var id: String { rawValue }

    var title: String {
        switch self {
        case .xpan: return "XPAN 宽幅"
        case .x2d: return "X2D II 中画幅"
        }
    }
}

// MARK: - 拍摄模式（与安卓版 IO1() 列表一一对应）

enum CaptureMode: Int, CaseIterable, Identifiable {
    case normal = 0
    case hq
    case hqRaw
    case up
    case nightArt
    case liveArt
    case doubleExposure
    case fast

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .normal: return "普通"
        case .hq: return "LUNA 高质量"
        case .hqRaw: return "LUNA 高质量 RAW"
        case .up: return "LUNA UP"
        case .nightArt: return "LUNA 夜景 ART"
        case .liveArt: return "LUNA 动态照片"
        case .doubleExposure: return "双重曝光"
        case .fast: return "快速拍摄"
        }
    }

    var shortTitle: String {
        switch self {
        case .normal: return "普通"
        case .hq: return "LUNA 高质量"
        case .hqRaw: return "HQ RAW"
        case .up: return "LUNA UP"
        case .nightArt: return "夜景 ART"
        case .liveArt: return "动态照片"
        case .doubleExposure: return "双重曝光"
        case .fast: return "快速拍摄"
        }
    }

    var subtitle: String {
        switch self {
        case .normal: return "LUNA.4I 标准画质"
        case .hq: return "多帧合成 · 降噪增清"
        case .hqRaw: return "RAW 级数据 · 高动态"
        case .up: return "100MP 插值 · 超高像素"
        case .nightArt: return "多帧夜景 · 艺术调色"
        case .liveArt: return "约 3 秒动态短片"
        case .doubleExposure: return "两次曝光 · 叠影合成"
        case .fast: return "按下即拍 · 极速响应"
        }
    }

    var badge: String {
        switch self {
        case .normal: return "LUNA.4I"
        case .hq: return "HQ"
        case .hqRaw: return "RAW"
        case .up: return "UP"
        case .nightArt: return "ART"
        case .liveArt: return "LIVE"
        case .doubleExposure: return "2×"
        case .fast: return "FAST"
        }
    }

    var symbol: String {
        switch self {
        case .normal: return "camera.fill"
        case .hq: return "square.stack.3d.up.fill"
        case .hqRaw: return "doc.richtext.fill"
        case .up: return "arrow.up.left.and.arrow.down.right"
        case .nightArt: return "moon.stars.fill"
        case .liveArt: return "livephoto"
        case .doubleExposure: return "square.on.square"
        case .fast: return "bolt.fill"
        }
    }

    /// 是否属于多帧 / 长流程模式（拍摄中允许再次点击快门提前结束）
    var isMultiFrame: Bool {
        switch self {
        case .hq, .hqRaw, .up, .nightArt: return true
        default: return false
        }
    }
}

// MARK: - 滤镜配方

struct FilterRecipe {
    var exposure: Double = 0.0          // EV
    var contrast: Double = 1.0
    var saturation: Double = 1.0
    var vibrance: Double = 0.0
    var temperature: Double = 6500.0    // 色温
    var tint: Double = 0.0
    var highlight: Double = 1.0         // CIHighlightShadowAdjust 高光 0...1
    var shadow: Double = 0.0            // 阴影提亮
    var grain: Double = 0.0             // 颗粒 0...1
    var vignette: Double = 0.0          // 暗角强度
    var mono: Bool = false
    var sepia: Double = 0.0
    var fade: Double = 0.0              // 褪色（抬黑）0...1
    var bloom: Double = 0.0             // 高光柔光 0...1
}

// MARK: - 胶片滤镜（名称与安卓版汉化词条一致）

enum FilmFilter: String, CaseIterable, Identifiable {
    case original
    case hassleCinema
    case vibrant
    case realColor
    case leicaM9
    case xpanChrome
    case portrait
    case cinestill800t
    case ektar100
    case mono
    case goldenHour
    case vivoZeiss
    case triX400
    case velvia50
    case landscape
    case natural
    case portra400
    case fujiFilm
    case cinema

    var id: String { rawValue }

    var name: String {
        switch self {
        case .original: return "原图"
        case .hassleCinema: return "哈苏电影"
        case .vibrant: return "鲜艳"
        case .realColor: return "真实色彩"
        case .leicaM9: return "徕卡 M9"
        case .xpanChrome: return "XPAN 正片"
        case .portrait: return "人像"
        case .cinestill800t: return "CineStill 800T"
        case .ektar100: return "Ektar 100"
        case .mono: return "黑白"
        case .goldenHour: return "黄金时刻"
        case .vivoZeiss: return "vivo 蔡司"
        case .triX400: return "Tri-X 400 黑白"
        case .velvia50: return "Velvia 50 正片"
        case .landscape: return "风光"
        case .natural: return "自然"
        case .portra400: return "Portra 400 人像"
        case .fujiFilm: return "富士胶片"
        case .cinema: return "电影胶片"
        }
    }

    var subtitle: String {
        switch self {
        case .original: return "保持原始色彩"
        case .hassleCinema: return "浓郁、深沉，带颗粒的电影质感"
        case .vibrant: return "随环境自动调整，鲜艳又协调"
        case .realColor: return "色彩真实，贴近肉眼所见"
        case .leicaM9: return "经典德系影调，红润浓郁"
        case .xpanChrome: return "宽幅正片质感，微暖通透"
        case .portrait: return "柔和肤色，自然通透"
        case .cinestill800t: return "夜景灯光，红色光晕"
        case .ektar100: return "浓郁，细腻"
        case .mono: return "纯粹黑白影调"
        case .goldenHour: return "暖调金色光线"
        case .vivoZeiss: return "通透清亮，自然色彩"
        case .triX400: return "黑白，颗粒"
        case .velvia50: return "深色正片，浓郁艳丽"
        case .landscape: return "蓝天绿意，层次鲜明"
        case .natural: return "淡雅自然"
        case .portra400: return "蜜桃肤，柔和"
        case .fujiFilm: return "日系胶片，清新青调"
        case .cinema: return "宽银幕影调，高反差"
        }
    }

    /// 前四个为安卓版 “LUNA.4I · AI COLOR” 分组
    var isAI: Bool {
        switch self {
        case .original, .hassleCinema, .vibrant, .realColor: return true
        default: return false
        }
    }

    var recipe: FilterRecipe {
        switch self {
        case .original:
            return FilterRecipe()
        case .hassleCinema:
            return FilterRecipe(contrast: 1.16, saturation: 0.86, vibrance: 0.05, temperature: 5900, highlight: 0.82, shadow: 0.22, grain: 0.28, vignette: 0.35, fade: 0.10)
        case .vibrant:
            return FilterRecipe(contrast: 1.08, saturation: 1.14, vibrance: 0.32, temperature: 6600, highlight: 0.90, shadow: 0.20, vignette: 0.10)
        case .realColor:
            return FilterRecipe(contrast: 1.04, saturation: 1.02, vibrance: 0.10, temperature: 6400, highlight: 0.88, shadow: 0.16)
        case .leicaM9:
            return FilterRecipe(contrast: 1.20, saturation: 1.02, vibrance: 0.18, temperature: 6200, highlight: 0.80, shadow: 0.14, grain: 0.08, vignette: 0.42)
        case .xpanChrome:
            return FilterRecipe(contrast: 1.10, saturation: 1.06, vibrance: 0.12, temperature: 6800, tint: 2, highlight: 0.84, shadow: 0.18, grain: 0.10, vignette: 0.22, fade: 0.05)
        case .portrait:
            return FilterRecipe(contrast: 0.98, saturation: 0.98, vibrance: 0.06, temperature: 6650, highlight: 0.92, shadow: 0.26, bloom: 0.18)
        case .cinestill800t:
            return FilterRecipe(contrast: 1.12, saturation: 1.05, vibrance: 0.15, temperature: 5700, tint: 4, highlight: 0.72, shadow: 0.28, grain: 0.22, vignette: 0.28, fade: 0.08, bloom: 0.35)
        case .ektar100:
            return FilterRecipe(contrast: 1.12, saturation: 1.16, vibrance: 0.20, temperature: 6500, highlight: 0.86, shadow: 0.12, grain: 0.04)
        case .mono:
            return FilterRecipe(contrast: 1.22, saturation: 0, vibrance: 0, highlight: 0.80, shadow: 0.16, grain: 0.08, vignette: 0.30, mono: true)
        case .goldenHour:
            return FilterRecipe(exposure: 0.05, contrast: 1.06, saturation: 1.08, vibrance: 0.22, temperature: 7800, highlight: 0.86, shadow: 0.20, bloom: 0.22)
        case .vivoZeiss:
            return FilterRecipe(contrast: 1.05, saturation: 1.02, vibrance: 0.16, temperature: 6350, highlight: 0.90, shadow: 0.24)
        case .triX400:
            return FilterRecipe(contrast: 1.32, saturation: 0, vibrance: 0, highlight: 0.74, shadow: 0.10, grain: 0.42, vignette: 0.38, mono: true)
        case .velvia50:
            return FilterRecipe(contrast: 1.20, saturation: 1.30, vibrance: 0.28, temperature: 6300, highlight: 0.78, shadow: 0.08, vignette: 0.20)
        case .landscape:
            return FilterRecipe(contrast: 1.10, saturation: 1.16, vibrance: 0.26, temperature: 6250, highlight: 0.84, shadow: 0.16, vignette: 0.12)
        case .natural:
            return FilterRecipe(contrast: 1.02, saturation: 0.98, vibrance: 0.05, temperature: 6450, highlight: 0.90, shadow: 0.14)
        case .portra400:
            return FilterRecipe(contrast: 0.96, saturation: 0.96, vibrance: 0.10, temperature: 6800, tint: 3, highlight: 0.94, shadow: 0.32, grain: 0.12, fade: 0.08)
        case .fujiFilm:
            return FilterRecipe(contrast: 1.06, saturation: 1.02, vibrance: 0.14, temperature: 6100, tint: -3, highlight: 0.88, shadow: 0.28, grain: 0.14, fade: 0.06)
        case .cinema:
            return FilterRecipe(contrast: 1.22, saturation: 0.84, vibrance: 0.04, temperature: 6050, tint: -2, highlight: 0.76, shadow: 0.24, grain: 0.18, vignette: 0.30, fade: 0.10)
        }
    }
}

// MARK: - 相框 / 水印样式（对应安卓版 IlII(int) 列表）

enum FrameStyle: String, CaseIterable, Identifiable {
    case none
    case classic
    case gallery
    case specBar
    case logoModel
    case logoOnly
    case photoBackground
    case lunaClassic
    case lunaSpecBar
    case noel

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: return "无边框"
        case .classic: return "经典"
        case .gallery: return "画廊"
        case .specBar: return "参数栏"
        case .logoModel: return "标志 + 机型名"
        case .logoOnly: return "仅标志"
        case .photoBackground: return "照片底色"
        case .lunaClassic: return "luna · 经典"
        case .lunaSpecBar: return "luna · 参数栏"
        case .noel: return "圣诞飘雪"
        }
    }

    /// 是否需要白色/浅色相纸底
    var hasPaperBorder: Bool {
        switch self {
        case .classic, .gallery, .specBar, .photoBackground, .lunaClassic, .lunaSpecBar, .noel: return true
        default: return false
        }
    }
}

// MARK: - 拍摄参数集合

struct GradeSettings: Equatable {
    var filter: FilmFilter = .original
    var strength: Double = 1.0
    var contrastBias: Double = 0.0   // -1...1
    var saturationBias: Double = 0.0 // -1...1
    var temperatureBias: Double = 0.0 // -1...1
    var grainBias: Double = 0.0      // 0...1
    var ev: Double = 0.0
    var hdr: Bool = true
}

// MARK: - 应用设置（持久化到 UserDefaults）

final class SettingsStore: ObservableObject {
    private let defaults = UserDefaults.standard

    @Published var skin: CameraSkin { didSet { save("skin", skin.rawValue) } }
    @Published var mode: CaptureMode { didSet { save("mode", String(mode.rawValue)) } }
    @Published var filter: FilmFilter { didSet { save("filter", filter.rawValue) } }
    @Published var filterStrength: Double { didSet { defaults.set(filterStrength, forKey: "filterStrength") } }
    @Published var contrastBias: Double { didSet { defaults.set(contrastBias, forKey: "contrastBias") } }
    @Published var saturationBias: Double { didSet { defaults.set(saturationBias, forKey: "saturationBias") } }
    @Published var temperatureBias: Double { didSet { defaults.set(temperatureBias, forKey: "temperatureBias") } }
    @Published var grainBias: Double { didSet { defaults.set(grainBias, forKey: "grainBias") } }
    @Published var frameEnabled: Bool { didSet { defaults.set(frameEnabled, forKey: "frameEnabled") } }
    @Published var frameStyle: FrameStyle { didSet { save("frameStyle", frameStyle.rawValue) } }
    @Published var watermarkEnabled: Bool { didSet { defaults.set(watermarkEnabled, forKey: "watermarkEnabled") } }
    @Published var watermarkName: String { didSet { defaults.set(watermarkName, forKey: "watermarkName") } }
    @Published var saveRaw: Bool { didSet { defaults.set(saveRaw, forKey: "saveRaw") } }
    @Published var shutterSound: Bool { didSet { defaults.set(shutterSound, forKey: "shutterSound") } }
    @Published var classicShutter: Bool { didSet { defaults.set(classicShutter, forKey: "classicShutter") } }
    @Published var gridEnabled: Bool { didSet { defaults.set(gridEnabled, forKey: "gridEnabled") } }
    @Published var timerSeconds: Int { didSet { defaults.set(timerSeconds, forKey: "timerSeconds") } }
    @Published var bodyGreen: Bool { didSet { defaults.set(bodyGreen, forKey: "bodyGreen") } }
    @Published var aspect169: Bool { didSet { defaults.set(aspect169, forKey: "aspect169") } }
    @Published var levelEnabled: Bool { didSet { defaults.set(levelEnabled, forKey: "levelEnabled") } }
    @Published var flashOn: Bool { didSet { defaults.set(flashOn, forKey: "flashOn") } }
    @Published var hdrEnabled: Bool { didSet { defaults.set(hdrEnabled, forKey: "hdrEnabled") } }
    @Published var welcomeSeen: Bool { didSet { defaults.set(welcomeSeen, forKey: "welcomeSeen") } }

    init() {
        let d = UserDefaults.standard
        skin = CameraSkin(rawValue: d.string(forKey: "skin") ?? "") ?? .xpan
        mode = CaptureMode(rawValue: d.integer(forKey: "mode")) ?? .normal
        filter = FilmFilter(rawValue: d.string(forKey: "filter") ?? "") ?? .original
        filterStrength = d.object(forKey: "filterStrength") == nil ? 1.0 : d.double(forKey: "filterStrength")
        contrastBias = d.double(forKey: "contrastBias")
        saturationBias = d.double(forKey: "saturationBias")
        temperatureBias = d.double(forKey: "temperatureBias")
        grainBias = d.double(forKey: "grainBias")
        frameEnabled = d.object(forKey: "frameEnabled") == nil ? true : d.bool(forKey: "frameEnabled")
        frameStyle = FrameStyle(rawValue: d.string(forKey: "frameStyle") ?? "") ?? .classic
        watermarkEnabled = d.object(forKey: "watermarkEnabled") == nil ? true : d.bool(forKey: "watermarkEnabled")
        watermarkName = d.string(forKey: "watermarkName") ?? "Hassle Kam CN"
        saveRaw = d.bool(forKey: "saveRaw")
        shutterSound = d.object(forKey: "shutterSound") == nil ? true : d.bool(forKey: "shutterSound")
        classicShutter = d.object(forKey: "classicShutter") == nil ? true : d.bool(forKey: "classicShutter")
        gridEnabled = d.bool(forKey: "gridEnabled")
        timerSeconds = d.integer(forKey: "timerSeconds")
        bodyGreen = d.bool(forKey: "bodyGreen")
        aspect169 = d.bool(forKey: "aspect169")
        levelEnabled = d.object(forKey: "levelEnabled") == nil ? true : d.bool(forKey: "levelEnabled")
        flashOn = d.bool(forKey: "flashOn")
        hdrEnabled = d.object(forKey: "hdrEnabled") == nil ? true : d.bool(forKey: "hdrEnabled")
        welcomeSeen = d.bool(forKey: "welcomeSeen")
    }

    private func save(_ key: String, _ value: String) {
        defaults.set(value, forKey: key)
    }

    func reset() {
        if let domain = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: domain)
        }
        skin = .xpan
        mode = .normal
        filter = .original
        filterStrength = 1.0
        contrastBias = 0
        saturationBias = 0
        temperatureBias = 0
        grainBias = 0
        frameEnabled = true
        frameStyle = .classic
        watermarkEnabled = true
        watermarkName = "Hassle Kam CN"
        saveRaw = false
        shutterSound = true
        classicShutter = true
        gridEnabled = false
        timerSeconds = 0
        bodyGreen = false
        aspect169 = false
        levelEnabled = true
        flashOn = false
        hdrEnabled = true
        welcomeSeen = true
    }

    var grade: GradeSettings {
        GradeSettings(filter: filter, strength: filterStrength, contrastBias: contrastBias, saturationBias: saturationBias, temperatureBias: temperatureBias, grainBias: grainBias, ev: 0, hdr: hdrEnabled)
    }
}
import SwiftUI
import UIKit

// MARK: - 右侧滑出面板容器

struct PanelOverlay: View {
    @EnvironmentObject var app: AppState
    let size: CGSize

    private var panelWidth: CGFloat {
        if app.panel == .palette {
            // 安卓 IIOI1 滤镜抽屉：窄幅右侧抽屉（约 144dp）
            return min(270, max(196, size.width * 0.24))
        }
        return min(340, max(270, size.width * 0.34))
    }

    var body: some View {
        ZStack(alignment: .trailing) {
            Color.black.opacity(0.42)
                .contentShape(Rectangle())
                .onTapGesture { app.closePanel() }

            content
                .frame(width: panelWidth, height: size.height)
                .background(
                    // 安卓 IOI0 抽屉：竖向深色渐变 + 左上 28dp 圆角 + 左缘高光
                    LinearGradient(colors: [Color(hex: 0x1D1E20), Color(hex: 0x101012)],
                                   startPoint: .top, endPoint: .bottom)
                )
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 22, bottomLeadingRadius: 22,
                                                  bottomTrailingRadius: 0, topTrailingRadius: 0,
                                                  style: .continuous))
                .overlay(
                    UnevenRoundedRectangle(topLeadingRadius: 22, bottomLeadingRadius: 22,
                                           bottomTrailingRadius: 0, topTrailingRadius: 0,
                                           style: .continuous)
                        .stroke(Color.white.opacity(0.10), lineWidth: 1)
                )
                .overlay(
                    LinearGradient(colors: [Color.white.opacity(0.10), Color.clear],
                                   startPoint: .leading, endPoint: .trailing)
                        .frame(width: 18),
                    alignment: .leading
                )
                .shadow(color: .black.opacity(0.45), radius: 16, x: -4)
        }
        .frame(width: size.width, height: size.height)
    }

    @ViewBuilder
    private var content: some View {
        switch app.panel {
        case .some(.mode):
            ModePanel()
        case .some(.palette):
            PalettePanel()
        case .some(.settings):
            SettingsPanel()
        case .some(.gallery):
            GalleryPanel()
        case .some(.guide):
            GuidePanel()
        case .none:
            EmptyView()
        }
    }
}

struct PanelHeader: View {
    @EnvironmentObject var app: AppState
    let title: String
    var subtitle: String? = nil

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(HKColor.textPrimary)
                if let s = subtitle {
                    Text(s)
                        .font(.system(size: 10.5))
                        .foregroundColor(HKColor.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 6)
            Button {
                app.closePanel()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(HKColor.textPrimary)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Color.white.opacity(0.08)))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 10)
    }
}

// MARK: - 模式面板

struct ModePanel: View {
    @EnvironmentObject var app: AppState
    private let columns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    var body: some View {
        VStack(spacing: 0) {
            PanelHeader(title: "拍摄模式", subtitle: "8 种模式 · 与安卓版逐一对应")
            ScrollView(.vertical, showsIndicators: false) {
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(CaptureMode.allCases) { mode in
                        ModeTile(mode: mode, selected: app.settings.mode == mode) {
                            app.selectMode(mode)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 16)
            }
        }
    }
}

struct ModeTile: View {
    let mode: CaptureMode
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                ZStack {
                    Circle()
                        .fill(selected ? HKColor.orange.opacity(0.22) : Color.white.opacity(0.06))
                    Circle()
                        .stroke(selected ? HKColor.orange : Color.white.opacity(0.16), lineWidth: 1)
                    Image(systemName: mode.symbol)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(selected ? HKColor.orange : HKColor.textPrimary)
                }
                .frame(width: 40, height: 40)

                VStack(alignment: .leading, spacing: 2) {
                    Text(mode.shortTitle)
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(HKColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text(mode.subtitle)
                        .font(.system(size: 8.5))
                        .foregroundColor(HKColor.textSecondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(selected ? HKColor.orange.opacity(0.10) : Color.white.opacity(0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(selected ? HKColor.orange.opacity(0.9) : Color.white.opacity(0.07), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 调色面板（LUNA.4I · AI 色彩）

struct TonePad: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        GeometryReader { g in
            let w = max(1, g.size.width)
            let h = max(1, g.size.height)
            let px = min(1, max(0, 0.5 + CGFloat(app.settings.temperatureBias) * 0.45))
            let py = min(1, max(0, 0.5 - CGFloat(app.settings.saturationBias) * 0.45))
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0x5E77A8), Color(hex: 0xA8AFA6), Color(hex: 0xD9A35B), Color(hex: 0xD9764A)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .opacity(0.82)
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        LinearGradient(colors: [Color.white.opacity(0.0), Color.black.opacity(0.35)],
                                       startPoint: .top, endPoint: .bottom)
                    )
                Canvas { context, sz in
                    var p = Path()
                    for i in 1..<4 {
                        let x = sz.width * CGFloat(i) / 4.0
                        p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: sz.height))
                    }
                    for j in 1..<3 {
                        let y = sz.height * CGFloat(j) / 3.0
                        p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: sz.width, y: y))
                    }
                    context.stroke(p, with: .color(.white.opacity(0.18)), lineWidth: 0.7)
                }
                Text("冷")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(.white.opacity(0.75))
                    .position(x: 12, y: h - 10)
                Text("暖")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(.white.opacity(0.85))
                    .position(x: w - 12, y: h - 10)
                Text("浓")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(.white.opacity(0.85))
                    .position(x: 12, y: 10)
                Text("淡")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(.white.opacity(0.75))
                    .position(x: 12, y: h - 24)

                Circle()
                    .fill(Color.white)
                    .frame(width: 16, height: 16)
                    .overlay(Circle().stroke(HKColor.orange, lineWidth: 2.5))
                    .shadow(color: .black.opacity(0.45), radius: 3)
                    .position(x: px * w, y: py * h)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let nx = max(0, min(1, value.location.x / w))
                        let ny = max(0, min(1, value.location.y / h))
                        app.settings.temperatureBias = Double((nx - 0.5) / 0.45)
                        app.settings.saturationBias = Double((0.5 - ny) / 0.45)
                    }
            )
        }
    }
}

struct HKSlider: View {
    let title: String
    let valueText: String
    @Binding var value: Double
    let range: ClosedRange<Double>

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(HKColor.textPrimary)
                Spacer()
                Text(valueText)
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(HKColor.textSecondary)
            }
            Slider(value: $value, in: range)
                .tint(HKColor.orange)
        }
    }
}

struct FilterRow: View {
    @EnvironmentObject var app: AppState
    let filter: FilmFilter

    var body: some View {
        let selected = app.settings.filter == filter
        Button {
            app.selectFilter(filter)
        } label: {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(app.settings.filter == filter ? HKColor.orange : Color.white.opacity(0.10))
                    .frame(width: 16, height: 16)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(selected ? Color.white.opacity(0.35) : Color.white.opacity(0.14), lineWidth: 1)
                    )
                VStack(alignment: .leading, spacing: 1) {
                    Text(filter.name)
                        .font(.system(size: 12.5, weight: selected ? .bold : .medium))
                        .foregroundColor(selected ? HKColor.orange : Color.white.opacity(0.88))
                        .lineLimit(1)
                    if filter.isAI {
                        Text("LUNA.4I AI")
                            .font(.system(size: 7.5, weight: .bold))
                            .foregroundColor(HKColor.orange.opacity(0.8))
                    }
                }
                Spacer(minLength: 0)
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundColor(HKColor.orange)
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 34)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(selected ? Color(hex: 0x2A2C30) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 调色 / 滤镜抽屉（安卓 IIOI1：唯一右侧抽屉，窄幅列表 + 色板 + 强度滑块）

struct PalettePanel: View {
    @EnvironmentObject var app: AppState

    private func bind<T>(_ keyPath: ReferenceWritableKeyPath<SettingsStore, T>) -> Binding<T> {
        Binding(
            get: { app.settings[keyPath: keyPath] },
            set: { app.settings[keyPath: keyPath] = $0 }
        )
    }

    private var aiFilters: [FilmFilter] { FilmFilter.allCases.filter { $0.isAI } }
    private var normalFilters: [FilmFilter] { FilmFilter.allCases.filter { !$0.isAI } }

    var body: some View {
        VStack(spacing: 0) {
            // 顶部 Palettes 标题行
            HStack(spacing: 6) {
                Text("Palette")
                    .font(.system(size: 13, weight: .bold))
                    .italic()
                    .foregroundColor(Color.white.opacity(0.88))
                Spacer()
                Text(app.settings.filter.name)
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(HKColor.orange)
                    .lineLimit(1)
                Button { app.closePanel() } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundColor(.white.opacity(0.75))
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(Color.white.opacity(0.08)))
                }
                .buttonStyle(.plain)
            }
            .padding(.leading, 12)
            .padding(.trailing, 10)
            .frame(height: 34)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    sectionTitle("默认")
                    FilterRow(filter: .original)
                    sectionTitle("LUNA.4I · AI 色彩")
                    ForEach(aiFilters) { f in FilterRow(filter: f) }
                    sectionTitle("内置胶片")
                    ForEach(normalFilters) { f in FilterRow(filter: f) }
                    sectionTitle("我的")
                    Text("导入 .cube 3D LUT 后显示在这里")
                        .font(.system(size: 9.5))
                        .foregroundColor(.white.opacity(0.35))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                }
                .padding(.horizontal, 6)
                .padding(.bottom, 4)
            }

            // 底部：色调板（安卓 IIOII 112dp 区域）+ 强度滑块（IlIIl）
            VStack(spacing: 4) {
                TonePad()
                    .frame(height: 54)
                HStack(spacing: 6) {
                    Text("强度")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(.white.opacity(0.65))
                    Slider(value: bind(\.filterStrength), in: 0...1)
                        .tint(HKColor.orange)
                        .scaleEffect(0.82)
                    Text("\(Int((app.settings.filterStrength * 100).rounded()))")
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.75))
                        .frame(width: 24, alignment: .trailing)
                }
                .padding(.horizontal, 10)
                .frame(height: 24)
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 8)
            .background(Color.black.opacity(0.25))
        }
    }

    private func sectionTitle(_ t: String) -> some View {
        Text(t)
            .font(.system(size: 8.5, weight: .bold))
            .kerning(1.2)
            .foregroundColor(HKColor.orange.opacity(0.85))
            .padding(.leading, 8)
            .frame(height: 22, alignment: .leading)
    }
}

// MARK: - 设置面板

struct SettingsPanel: View {
    @EnvironmentObject var app: AppState

    /// 从 Bundle 读取版本号（Info.plist 的 CFBundleShortVersionString 来自 MARKETING_VERSION）
    private static var versionText: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.3"
    }

    private func bind<T>(_ keyPath: ReferenceWritableKeyPath<SettingsStore, T>) -> Binding<T> {
        Binding(
            get: { app.settings[keyPath: keyPath] },
            set: { app.settings[keyPath: keyPath] = $0 }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            PanelHeader(title: "设置", subtitle: "Hassle Kam CN · iOS 版 v\(Self.versionText)")
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {

                    section("拍摄与保存") {
                        Toggle(isOn: bind(\.frameEnabled)) {
                            settingLabel("相框 / 水印", detail: "成片自动套用所选相框样式")
                        }
                        .toggleStyle(SwitchToggleStyle(tint: HKColor.orange))

                        VStack(alignment: .leading, spacing: 6) {
                            Text("相框样式")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(HKColor.textPrimary)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    ForEach(FrameStyle.allCases) { style in
                                        Button {
                                            app.settings.frameStyle = style
                                        } label: {
                                            Text(style.title)
                                                .font(.system(size: 10.5, weight: .semibold))
                                                .foregroundColor(app.settings.frameStyle == style ? .black : HKColor.textPrimary)
                                                .padding(.horizontal, 10)
                                                .frame(height: 26)
                                                .background(Capsule().fill(app.settings.frameStyle == style ? HKColor.orange : Color.white.opacity(0.08)))
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.vertical, 1)
                            }
                        }

                        Toggle(isOn: bind(\.watermarkEnabled)) {
                            settingLabel("水印文字", detail: "在相框底部显示机型名与拍摄参数")
                        }
                        .toggleStyle(SwitchToggleStyle(tint: HKColor.orange))

                        HStack {
                            Text("机型名称")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(HKColor.textPrimary)
                            Spacer()
                            TextField("Hassle Kam CN", text: bind(\.watermarkName))
                                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                                .foregroundColor(HKColor.orange)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 140)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled(true)
                        }

                        Toggle(isOn: bind(\.saveRaw)) {
                            settingLabel("同时保存 RAW", detail: "设备支持 Apple ProRAW 时额外写入 .dng")
                        }
                        .toggleStyle(SwitchToggleStyle(tint: HKColor.orange))
                    }

                    section("操控与音效") {
                        Toggle(isOn: bind(\.shutterSound)) {
                            settingLabel("快门音效", detail: "拍摄时播放机械快门声")
                        }
                        .toggleStyle(SwitchToggleStyle(tint: HKColor.orange))

                        Toggle(isOn: bind(\.classicShutter)) {
                            settingLabel("经典机械快门音", detail: "开启为经典机械快门声，关闭为轻柔快门声")
                        }
                        .toggleStyle(SwitchToggleStyle(tint: HKColor.orange))
                        .opacity(app.settings.shutterSound ? 1.0 : 0.45)
                        .disabled(!app.settings.shutterSound)

                        Toggle(isOn: bind(\.flashOn)) {
                            settingLabel("闪光灯", detail: "拍照时开启 LED 闪光（需设备支持）")
                        }
                        .toggleStyle(SwitchToggleStyle(tint: HKColor.orange))

                        Toggle(isOn: bind(\.hdrEnabled)) {
                            settingLabel("LUNA.HDR", detail: "压制高光、提亮阴影，保留更多动态范围")
                        }
                        .toggleStyle(SwitchToggleStyle(tint: HKColor.orange))

                        Toggle(isOn: bind(\.gridEnabled)) {
                            settingLabel("构图网格", detail: "在取景器叠加九宫格参考线")
                        }
                        .toggleStyle(SwitchToggleStyle(tint: HKColor.orange))

                        Toggle(isOn: bind(\.levelEnabled)) {
                            settingLabel("水平仪", detail: "取景器底部显示机身水平状态")
                        }
                        .toggleStyle(SwitchToggleStyle(tint: HKColor.orange))

                        VStack(alignment: .leading, spacing: 6) {
                            Text("自拍定时")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(HKColor.textPrimary)
                            HStack(spacing: 6) {
                                ForEach([0, 3, 10], id: \.self) { sec in
                                    Button {
                                        app.settings.timerSeconds = sec
                                    } label: {
                                        Text(sec == 0 ? "关闭" : "\(sec) 秒")
                                            .font(.system(size: 10.5, weight: .semibold))
                                            .foregroundColor(app.settings.timerSeconds == sec ? .black : HKColor.textPrimary)
                                            .padding(.horizontal, 12)
                                            .frame(height: 26)
                                            .background(Capsule().fill(app.settings.timerSeconds == sec ? HKColor.orange : Color.white.opacity(0.08)))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    section("界面与机身") {
                        Toggle(isOn: bind(\.bodyGreen)) {
                            settingLabel("X2D 苔绿机身", detail: "X2D 界面下的握柄与机身配色")
                        }
                        .toggleStyle(SwitchToggleStyle(tint: HKColor.orange))

                        Toggle(isOn: bind(\.aspect169)) {
                            settingLabel("X2D 使用 16:9 画幅", detail: "关闭时为哈苏经典 4:3")
                        }
                        .toggleStyle(SwitchToggleStyle(tint: HKColor.orange))
                    }

                    section("关于") {
                        HStack(spacing: 10) {
                            if let icon = UIImage(named: "AppIconPreview") ?? UIImage(named: "ic_fg") {
                                Image(uiImage: icon)
                                    .resizable()
                                    .frame(width: 40, height: 40)
                                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                            } else {
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(Color.white.opacity(0.1))
                                    .frame(width: 40, height: 40)
                                    .overlay(Image(systemName: "camera.fill").foregroundColor(.white))
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Hassle Kam CN")
                                    .font(.system(size: 12.5, weight: .bold))
                                    .foregroundColor(HKColor.textPrimary)
                                Text("v\(Self.versionText) · 基于安卓汉化版 v8.0 Noel 重构的 iOS 版本")
                                    .font(.system(size: 9.5))
                                    .foregroundColor(HKColor.textSecondary)
                                    .lineLimit(2)
                            }
                        }

                        HStack(spacing: 8) {
                            Button {
                                app.panel = .guide
                            } label: {
                                Text("使用指南")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(.black)
                                    .padding(.horizontal, 14)
                                    .frame(height: 28)
                                    .background(Capsule().fill(HKColor.orange))
                            }
                            .buttonStyle(.plain)

                            Button {
                                app.resetAllSettings()
                            } label: {
                                Text("重置所有设置")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(HKColor.textPrimary)
                                    .padding(.horizontal, 14)
                                    .frame(height: 28)
                                    .background(Capsule().fill(Color.white.opacity(0.1)))
                            }
                            .buttonStyle(.plain)
                        }

                        Text("本项目为个人学习交流用途的非官方 iOS 重构版本，与 Hasselblad / 哈苏无关，请勿用于商业用途。相机、滤镜与成像全部在本机离线完成，不上传任何照片。")
                            .font(.system(size: 9.5))
                            .foregroundColor(HKColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 22)
            }
        }
    }

    private func settingLabel(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(HKColor.textPrimary)
            Text(detail)
                .font(.system(size: 9.5))
                .foregroundColor(HKColor.textSecondary)
        }
    }

    @ViewBuilder
    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.system(size: 10.5, weight: .bold))
                .kerning(1.2)
                .foregroundColor(HKColor.orange)
            VStack(alignment: .leading, spacing: 9) {
                content()
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white.opacity(0.045))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.white.opacity(0.07), lineWidth: 0.8)
            )
        }
    }
}

// MARK: - 相册面板

struct GalleryPanel: View {
    @EnvironmentObject var app: AppState
    private let columns = [
        GridItem(.flexible(), spacing: 6),
        GridItem(.flexible(), spacing: 6),
        GridItem(.flexible(), spacing: 6)
    ]

    var body: some View {
        VStack(spacing: 0) {
            PanelHeader(title: "相册", subtitle: "成片已自动存入系统相册「Hassle Kam CN」")
            if app.recentPhotos.isEmpty {
                Spacer()
                VStack(spacing: 8) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 30, weight: .light))
                        .foregroundColor(HKColor.textTertiary)
                    Text("还没有照片\n按下快门开始拍摄吧")
                        .font(.system(size: 12))
                        .multilineTextAlignment(.center)
                        .foregroundColor(HKColor.textSecondary)
                }
                Spacer()
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVGrid(columns: columns, spacing: 6) {
                        ForEach(Array(app.recentPhotos.enumerated()), id: \.offset) { idx, img in
                            Button {
                                app.openViewer(at: idx)
                            } label: {
                                Color.clear
                                    .aspectRatio(1, contentMode: .fit)
                                    .overlay(
                                        Image(uiImage: img)
                                            .resizable()
                                            .aspectRatio(contentMode: .fill)
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .stroke(Color.white.opacity(0.1), lineWidth: 0.7)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(14)
                }
            }
        }
    }
}

struct PhotoViewer: View {
    @EnvironmentObject var app: AppState
    let image: UIImage

    var body: some View {
        ZStack {
            Color.black.opacity(0.95)
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .padding(22)
            VStack {
                HStack {
                    Spacer()
                    Button {
                        app.viewerImage = nil
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(Color.white.opacity(0.14)))
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 20)
                    .padding(.top, 12)
                }
                Spacer()
            }
        }
    }
}

// MARK: - 使用指南

struct GuidePanel: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        VStack(spacing: 0) {
            PanelHeader(title: "使用指南", subtitle: "操作方式与安卓版保持一致")
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    Text("拍摄模式")
                        .font(.system(size: 10.5, weight: .bold))
                        .kerning(1.2)
                        .foregroundColor(HKColor.orange)
                    VStack(spacing: 8) {
                        ForEach(CaptureMode.allCases) { mode in
                            HStack(alignment: .top, spacing: 10) {
                                ZStack {
                                    Circle().fill(Color.white.opacity(0.06))
                                    Image(systemName: mode.symbol)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(HKColor.orange)
                                }
                                .frame(width: 30, height: 30)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(mode.title)
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(HKColor.textPrimary)
                                    Text(mode.subtitle)
                                        .font(.system(size: 10))
                                        .foregroundColor(HKColor.textSecondary)
                                }
                                Spacer(minLength: 0)
                            }
                        }
                    }

                    Text("操作技巧")
                        .font(.system(size: 10.5, weight: .bold))
                        .kerning(1.2)
                        .foregroundColor(HKColor.orange)
                    VStack(alignment: .leading, spacing: 6) {
                        guideLine("点按取景画面：对焦并自动曝光")
                        guideLine("双指捏合：1×–8× 变焦；点按取景器底部倍率可快速切 1× / 2×")
                        guideLine("在取景器左侧刻度上下拖动：调整曝光补偿 EV（-2.0 ~ +2.0）")
                        guideLine("左侧 ⚡ 闪光灯与 HDR 胶囊可开关；右侧滑块或光圈花钮打开设置")
                        guideLine("X2D II 机身左上方光圈钮打开设置，可切换 4:3 / 16:9 画幅")
                        guideLine("右上角滤镜胶囊或 LUT 打开调色面板；「LUT」支持 19 款滤镜与强度调节")
                        guideLine("双重曝光：拍第一张后画面半透明叠加，再拍第二张自动“滤色”合成")
                        guideLine("LUNA 动态照片：录制约 3 秒短片并保存到相册")
                        guideLine("多帧模式拍摄中再次点击快门可提前结束并合成已有帧")
                    }

                    Text("X2D II 开机动画（安卓原版 IlOO0 逐帧复刻 · 5.6 秒）")
                        .font(.system(size: 10.5, weight: .bold))
                        .kerning(1.2)
                        .foregroundColor(HKColor.orange)
                    Button {
                        app.replayX2DBoot()
                    } label: {
                        HStack(spacing: 10) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(Color.white.opacity(0.06))
                                Image(systemName: "power")
                                    .font(.system(size: 20))
                                    .foregroundColor(HKColor.orange)
                            }
                            .frame(width: 48, height: 34)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("重播 X2D II 开机动画")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(HKColor.textPrimary)
                                Text("快门叶片发光 + HASSELBLAD 字标展开 + 黑幕淡出")
                                    .font(.system(size: 9.5))
                                    .foregroundColor(HKColor.textSecondary)
                                    .lineLimit(2)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "play.fill")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(HKColor.orange)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.045)))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(HKColor.orange.opacity(0.35), lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)

                    Text("原版演示动画（APK 原样搬运 · 非开机动画）")
                        .font(.system(size: 10.5, weight: .bold))
                        .kerning(1.2)
                        .foregroundColor(HKColor.orange)
                    VStack(spacing: 8) {
                        ForEach([IntroClip.lunaFR, IntroClip.starburst]) { clip in
                            Button {
                                app.closePanel()
                                app.introVideo = clip
                            } label: {
                                HStack(spacing: 10) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(Color.white.opacity(0.06))
                                        Image(systemName: "play.circle.fill")
                                            .font(.system(size: 22))
                                            .foregroundColor(HKColor.orange)
                                    }
                                    .frame(width: 48, height: 34)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(clip.title)
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundColor(HKColor.textPrimary)
                                        Text(clip.subtitle)
                                            .font(.system(size: 9.5))
                                            .foregroundColor(HKColor.textSecondary)
                                            .lineLimit(2)
                                    }
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundColor(HKColor.textTertiary)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.045)))
                                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Color.white.opacity(0.12), lineWidth: 0.8))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Text("关于本应用")
                        .font(.system(size: 10.5, weight: .bold))
                        .kerning(1.2)
                        .foregroundColor(HKColor.orange)
                    Text("Hassle Kam CN（iOS）是对 Bai-2008/Hassle-Kam-CN 安卓汉化版的非官方 iOS 重构：采用 X2D II 机身操作界面、8 种拍摄模式与 19 款滤镜；所有取景、滤镜、多帧合成与相框水印均在本机离线完成。仅供学习交流，与 Hasselblad 哈苏官方无关。")
                        .font(.system(size: 10.5))
                        .foregroundColor(HKColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 22)
            }
        }
    }

    private func guideLine(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Circle().fill(HKColor.orange).frame(width: 4, height: 4).padding(.top, 5)
            Text(text)
                .font(.system(size: 10.5))
                .foregroundColor(HKColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - 首次启动欢迎页

struct FeatureLine: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(HKColor.orange)
                .frame(width: 18)
            Text(text)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(HKColor.textPrimary.opacity(0.9))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }
}

struct WelcomeOverlay: View {
    @EnvironmentObject var app: AppState
    let size: CGSize

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x0E0F11), Color(hex: 0x1A1C20)], startPoint: .top, endPoint: .bottom)
            HStack(alignment: .center, spacing: 26) {
                if let cam = UIImage(named: "cam_x2d") {
                    Image(uiImage: cam)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: min(size.width * 0.27, 250))
                        .shadow(color: .black.opacity(0.6), radius: 18, x: 0, y: 12)
                }
                VStack(alignment: .leading, spacing: 9) {
                    Text("Hassle Kam CN")
                        .font(.system(size: 30, weight: .heavy, design: .serif))
                        .foregroundColor(.white)
                    Text("掌上哈苏 · X2D II 中画幅操作界面")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(HKColor.orange)
                    FeatureLine(icon: "camera.viewfinder", text: "4:3 / 16:9 中画幅横屏取景，金色 H 机械快门一键成片")
                    FeatureLine(icon: "square.stack.3d.up.fill", text: "普通 / LUNA 高质量 / HQ RAW / LUNA UP")
                    FeatureLine(icon: "moon.stars.fill", text: "夜景 ART、双重曝光与约 3 秒动态照片")
                    FeatureLine(icon: "camera.filters", text: "19 款胶片滤镜 + 哈苏风格相框与参数水印")
                    Button {
                        app.dismissWelcome()
                    } label: {
                        HStack(spacing: 6) {
                            Text("开始拍摄")
                                .font(.system(size: 14, weight: .bold))
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .heavy))
                        }
                        .foregroundColor(.black)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(HKColor.orange))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 30)
        }
        .frame(width: size.width, height: size.height)
    }
}
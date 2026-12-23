import SwiftUI
import UIKit
import Combine
import AVFoundation
import AudioToolbox

enum ActivePanel: String, Identifiable {
    case mode
    case palette
    case settings
    case gallery
    case guide

    var id: String { rawValue }
}

// MARK: - 全局状态：设置 + 相机 + 拍摄流程编排

final class AppState: ObservableObject {

    let settings = SettingsStore()
    let engine = CameraEngine()
    private var cancellables = Set<AnyCancellable>()

    @Published var panel: ActivePanel?
    @Published var toast: String?
    @Published var isBusy = false
    @Published var busyText = "正在处理"
    @Published var busyProgress: Double?
    @Published var countdown: Int?
    @Published var lastPhoto: UIImage?      // 最近一张成片的缩略图
    @Published var recentPhotos: [UIImage] = []   // 相册网格缩略图（已降采样，避免整张 12MP 原图驻留内存）
    @Published var pendingFirstExposure: UIImage?
    @Published var ev: Double = 0.0
    @Published var zoomFactor: Double = 1.0
    @Published var sideNewBadgeVisible = true
    @Published var introVideo: IntroClip?
    @Published var showWelcome = false
    @Published var showX2DBoot = false
    @Published var viewerImage: UIImage?
    @Published var shutterFlash = false
    @Published var focusPoint: CGPoint?
    @Published var focusTick = 0

    private var toastWork: DispatchWorkItem?
    private var captureCancelled = false
    private var collectedRaw: Data?
    private var collectedExif: ExifSnapshot?
    private var recentURLs: [URL] = []
    private var countdownToken = 0
    private var viewerLoading = false
    private var x2dBootStarted = false
    private static let x2dBootSeenKey = "x2dBootSeenVersion"
    private static let x2dBootSeenValue = "8.0 Noel"

    init() {
        showWelcome = !settings.welcomeSeen
        UIDevice.current.isBatteryMonitoringEnabled = true
        refreshGallery()
        //安卓原版开机动画：纯界面自绘 5.6 秒（o/IlOO0），不是 APK 里的演示 mp4。
        // 首次安装先看欢迎页，点“开始拍摄”后再播；之后每次冷启动播放一次，版本号变化时重播。
        // 模拟器跳过，避免影响自动截图。
        #if !targetEnvironment(simulator)
        if !showWelcome {
            startX2DBootIfNeeded()
        }
        #endif
        engine.grade = settings.grade

        #if targetEnvironment(simulator)
        // 仅 iOS 模拟器（GitHub Actions 截图预览用）：通过环境变量强制打开某个面板 / 滤镜，
        // 方便自动截取各界面；真机 Release 构建中此段不参与编译，不影响功能。
        let previewEnv = ProcessInfo.processInfo.environment
        // 预览截图默认 77mm（3×）选中态，与安卓实拍一致；可用环境变量覆盖
        zoomFactor = 3.0
        if let raw = previewEnv["HK_PREVIEW_PANEL"], let p = ActivePanel(rawValue: raw) {
            panel = p
        }
        if let raw = previewEnv["HK_PREVIEW_FILTER"], let f = FilmFilter(rawValue: raw) {
            settings.filter = f
        }
        if let raw = previewEnv["HK_PREVIEW_MODE"], let m = Int(raw), let cm = CaptureMode(rawValue: m) {
            settings.mode = cm
        }
        if let raw = previewEnv["HK_PREVIEW_ZOOM"], let z = Double(raw) {
            zoomFactor = max(1.0, min(3.0, z))
        }
        #endif

        settings.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self = self else { return }
                self.objectWillChange.send()
                self.engine.grade = self.settings.grade
            }
            .store(in: &cancellables)

        engine.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)

        engine.start()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            self?.refreshOrientation()
        }
    }

    /// 读取当前横屏方向并同步给相机
    func refreshOrientation() {
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        switch scene.interfaceOrientation {
        case .landscapeLeft:
            engine.setVideoOrientation(.landscapeLeft)
        case .landscapeRight:
            engine.setVideoOrientation(.landscapeRight)
        default:
            break
        }
    }

    // MARK: 派生参数

    var currentGrade: GradeSettings {
        var g = settings.grade
        g.ev = ev
        return g
    }

    var currentAspect: CGFloat {
        settings.aspect169 ? 16.0 / 9.0 : 4.0 / 3.0
    }

    var aspectLabel: String {
        settings.aspect169 ? "X2D II · 16:9" : "X2D II · 4:3"
    }

    /// 重新加载应用内相册缩略图（后台降采样，主线程只更新结果）
    func refreshGallery() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            LocalGallery.prune()
            let urls = LocalGallery.recentURLs(limit: 24)
            let thumbs = urls.compactMap { LocalGallery.downsample(url: $0, maxPixel: 480) }
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.recentURLs = urls
                self.recentPhotos = thumbs
                self.lastPhoto = thumbs.first
            }
        }
    }

    /// 点开相册网格中的第 index 张：后台读取原尺寸成片再全屏显示
    func openViewer(at index: Int) {
        guard index >= 0, index < recentURLs.count, !viewerLoading else { return }
        let url = recentURLs[index]
        let fallback = index < recentPhotos.count ? recentPhotos[index] : nil
        viewerLoading = true
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let full = LocalGallery.loadFull(url: url) ?? fallback
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.viewerLoading = false
                if let full = full {
                    self.viewerImage = full
                } else {
                    self.showToast("无法打开这张照片")
                }
            }
        }
    }

    /// 恢复默认设置（同时清理双重曝光未完成的第一张、EV、变焦）
    func resetAllSettings() {
        pendingFirstExposure = nil
        settings.reset()
        setEV(0)
        zoomFactor = 1.0
        engine.resetZoom()
        showToast("已恢复默认设置")
    }

    // MARK: 轻提示

    func showToast(_ text: String) {
        toastWork?.cancel()
        withAnimation(.easeOut(duration: 0.18)) {
            toast = text
        }
        let work = DispatchWorkItem { [weak self] in
            withAnimation(.easeIn(duration: 0.2)) {
                self?.toast = nil
            }
        }
        toastWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2, execute: work)
    }

    // MARK: 面板与切换

    func openPanel(_ p: ActivePanel) {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            panel = p
        }
    }

    func closePanel() {
        withAnimation(.easeInOut(duration: 0.2)) {
            panel = nil
        }
    }

    func togglePanel(_ p: ActivePanel) {
        if panel == p {
            closePanel()
        } else {
            openPanel(p)
        }
    }

    func selectSkin(_ skin: CameraSkin) {
        settings.skin = .x2d
    }

    func selectMode(_ mode: CaptureMode) {
        if settings.mode == .doubleExposure && mode != .doubleExposure {
            pendingFirstExposure = nil
        }
        settings.mode = mode
        closePanel()
        if mode == .doubleExposure {
            pendingFirstExposure = nil
            showToast("双重曝光：先拍第一张，再拍第二张自动合成")
        } else {
            showToast(mode.title + " · " + mode.subtitle)
        }
    }

    func selectFilter(_ filter: FilmFilter) {
        settings.filter = filter
    }

    func dismissWelcome() {
        settings.welcomeSeen = true
        withAnimation(.easeOut(duration: 0.25)) {
            showWelcome = false
        }
        // 欢迎页淡出后再播开机动画，避免前半秒被欢迎页盖住
        #if !targetEnvironment(simulator)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            self?.startX2DBootIfNeeded()
        }
        #endif
    }

    // MARK: X2D II 原版开机动画

    /// 首次（或安卓开机已看版本号变化）时播放一次；与安卓 SharedPreferences "x2d_boot_seen" == "8.0 Noel" 对齐
    private func startX2DBootIfNeeded() {
        guard !x2dBootStarted else { return }
        let seen = UserDefaults.standard.string(forKey: Self.x2dBootSeenKey)
        guard seen != Self.x2dBootSeenValue else { return }
        x2dBootStarted = true
        UserDefaults.standard.set(Self.x2dBootSeenValue, forKey: Self.x2dBootSeenKey)
        showX2DBoot = true
    }

    /// 使用指南里的“重播 X2D 开机动画”
    func replayX2DBoot() {
        closePanel()
        showX2DBoot = false
        // 先让 SwiftUI 卸载旧的绘制视图，再重新挂载，确保 CADisplayLink 从头计时
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            self?.showX2DBoot = true
        }
    }

    func finishX2DBoot() {
        if showX2DBoot { showX2DBoot = false }
    }

    func toggleFlash() {
        settings.flashOn.toggle()
        showToast(settings.flashOn ? "闪光灯：开启（拍摄时闪光）" : "闪光灯：关闭")
    }

    func toggleHDR() {
        settings.hdrEnabled.toggle()
        showToast(settings.hdrEnabled ? "LUNA.HDR：开启 · 多帧高光恢复" : "LUNA.HDR：关闭")
    }

    func toggleZoom() {
        let next: Double = zoomFactor > 1.4 ? 1.0 : 2.0
        zoomFactor = next
        engine.setZoom(CGFloat(next))
    }

    /// X2D 机身焦段圆钮：26mm→1×、52mm→2×、77mm→3×
    func setZoomPreset(_ factor: Double) {
        let next = max(1.0, min(3.0, factor))
        zoomFactor = next
        engine.setZoom(CGFloat(next))
    }

    func dismissIntroVideo(_ clip: IntroClip) {
        if clip == .starburst {
            UserDefaults.standard.set(true, forKey: "bootIntroShown")
        }
        withAnimation(.easeOut(duration: 0.2)) {
            introVideo = nil
        }
    }

    func setEV(_ value: Double) {
        let clamped = max(-2.0, min(2.0, (value * 10.0).rounded() / 10.0))
        ev = clamped
        engine.setExposureBias(clamped)
    }

    func adjustZoom(by delta: Double) {
        let next = max(1.0, min(Double(engine.maxZoomFactor), zoomFactor + delta))
        zoomFactor = next
        engine.setZoom(CGFloat(next))
    }

    /// - Parameters:
    ///   - viewPoint: 取景框内的归一化坐标（0...1），仅用于显示对焦框
    ///   - devicePoint: 按 aspect-fill 裁切换算后的画面归一化坐标（0...1），传给相机对焦/测光
    func handleTapFocus(at viewPoint: CGPoint, devicePoint: CGPoint? = nil) {
        engine.focus(at: devicePoint ?? viewPoint)
        focusPoint = viewPoint
        focusTick += 1
    }

    func cancelDoubleExposure() {
        pendingFirstExposure = nil
        showToast("已取消双重曝光")
    }

    // MARK: 快门入口

    func shutterPressed() {
        if isBusy {
            if settings.mode == .nightArt || settings.mode == .hq || settings.mode == .hqRaw || settings.mode == .up {
                captureCancelled = true
                showToast("正在停止…")
            } else {
                showToast("正在拍摄，请稍后再试")
            }
            return
        }
        if panel != nil {
            closePanel()
            return
        }
        if countdown != nil {
            // 倒计时期间再按一次快门 = 取消倒计时
            countdownToken += 1
            countdown = nil
            showToast("已取消倒计时")
            return
        }
        let delay = settings.timerSeconds
        if delay > 0 {
            runCountdown(from: delay) { [weak self] in
                self?.performCapture()
            }
        } else {
            performCapture()
        }
    }

    private func runCountdown(from seconds: Int, completion: @escaping () -> Void) {
        countdownToken += 1
        tickCountdown(remaining: seconds, token: countdownToken, completion: completion)
    }

    private func tickCountdown(remaining: Int, token: Int, completion: @escaping () -> Void) {
        guard token == countdownToken else { return }
        if remaining <= 0 {
            countdown = nil
            completion()
            return
        }
        countdown = remaining
        AudioServicesPlaySystemSound(1057)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            self?.tickCountdown(remaining: remaining - 1, token: token, completion: completion)
        }
    }

    private func performCapture() {
        switch settings.mode {
        case .normal, .fast:
            captureSingle(mode: settings.mode)
        case .hq, .hqRaw, .up:
            captureHighQuality(mode: settings.mode)
        case .nightArt:
            captureNightArt()
        case .liveArt:
            captureLiveArt()
        case .doubleExposure:
            captureDoubleExposureStep()
        }
    }

    // MARK: 快门音效与反馈

    private func playShutter() {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
        if settings.shutterSound {
            // 优先播放安卓原版 WAV（raw/shutter_classic.wav、shutter_mech_hq.wav）；缺失时退回系统快门音
            let wav = settings.classicShutter ? "shutter_classic" : "shutter_mech_hq"
            if !AudioFX.play(wav) {
                AudioServicesPlaySystemSound(settings.classicShutter ? 1108 : 1104)
            }
        }
        withAnimation(.easeOut(duration: 0.06)) {
            shutterFlash = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            withAnimation(.easeIn(duration: 0.14)) {
                self?.shutterFlash = false
            }
        }
    }

    // MARK: 普通 / 快速拍摄

    private func captureSingle(mode: CaptureMode) {
        isBusy = true
        busyText = "正在处理图像"
        busyProgress = nil
        playShutter()
        let wantRaw = settings.saveRaw
        engine.capturePhoto(flashOn: settings.flashOn, raw: wantRaw) { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .success(let photo):
                let graded = ImagePipeline.processPhoto(photo.image, grade: self.currentGrade)
                self.finishPhoto(graded, raw: photo.rawData, mode: mode, exif: photo.exif)
            case .failure(let error):
                self.isBusy = false
                self.busyProgress = nil
                self.showToast(error.localizedDescription)
            }
        }
    }

    // MARK: LUNA 高质量 / HQ RAW / LUNA UP

    private func captureHighQuality(mode: CaptureMode) {
        isBusy = true
        captureCancelled = false
        collectedRaw = nil
        collectedExif = nil
        busyText = "拍摄中 1/3"
        busyProgress = 0.05
        playShutter()
        let offsets: [Double] = [-0.8, 0.0, 0.8]
        let flash = settings.flashOn
        // HQ RAW 模式本身就必须返回 RAW 数据（不再依赖设置里的“同时保存 RAW”开关）；
        // 其他模式（HQ / UP）在开关打开时顺带保存中间帧的 RAW。
        let wantRaw = (mode == .hqRaw) || settings.saveRaw

        func step(_ index: Int) {
            if captureCancelled || index >= offsets.count {
                engine.setExposureBias(ev)
                finishMultiFrame(mode: mode)
                return
            }
            busyText = mode == .up ? "LUNA UP 拍摄中 \(index + 1)/\(offsets.count)" : "拍摄中 \(index + 1)/\(offsets.count)"
            busyProgress = 0.08 + 0.55 * Double(index) / Double(offsets.count)
            engine.setExposureBias(ev + offsets[index])
            let wait: Double = index == 0 ? 0.65 : 0.5
            DispatchQueue.main.asyncAfter(deadline: .now() + wait) { [weak self] in
                guard let self = self else { return }
                let askRaw = wantRaw && index == 1
                self.engine.capturePhoto(flashOn: flash, raw: askRaw) { result in
                    switch result {
                    case .success(let photo):
                        let graded = ImagePipeline.processPhoto(photo.image, grade: self.currentGrade)
                        self.bracketFrames.append(graded)
                        if askRaw, let raw = photo.rawData { self.collectedRaw = raw }
                        // 以中间帧（第 2 帧）的实测曝光参数作为水印信息
                        if index == 1 { self.collectedExif = photo.exif }
                    case .failure(let error):
                        if self.bracketFrames.isEmpty {
                            self.isBusy = false
                            self.busyProgress = nil
                            self.engine.setExposureBias(self.ev)
                            self.showToast(error.localizedDescription)
                            return
                        }
                    }
                    step(index + 1)
                }
            }
        }
        bracketFrames = []
        step(0)
    }

    private var bracketFrames: [UIImage] = []

    private func finishMultiFrame(mode: CaptureMode) {
        let frames = bracketFrames
        bracketFrames = []
        guard !frames.isEmpty else {
            isBusy = false
            busyProgress = nil
            showToast("拍摄失败")
            return
        }
        busyText = "正在合成帧"
        busyProgress = 0.7
        let grade = currentGrade
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            let merged = ImagePipeline.mergeHDR(frames: frames) ?? frames[0]
            var result = merged
            var upToast: String?
            if mode == .up {
                DispatchQueue.main.async {
                    self.busyText = "超分辨率处理"
                    self.busyProgress = 0.82
                }
                let up = ImagePipeline.upsampleLunaUp(merged)
                result = up.image
                if up.factor > 1.001 {
                    let mp = Double(up.targetPixels) / 1_000_000.0
                    upToast = String(format: "LUNA UP · 插值放大 ×%.2f → 约 %.1f MP", up.factor, mp)
                } else {
                    upToast = "LUNA UP · 原图已达目标像素，未再放大"
                }
            } else if mode == .hqRaw && self.collectedRaw == nil {
                DispatchQueue.main.async {
                    self.showToast("HQ RAW 不可用（设备未提供 RAW 数据）— 已用多帧 JPEG 合成")
                }
            }
            _ = grade
            DispatchQueue.main.async {
                self.busyText = "正在保存"
                self.busyProgress = 0.9
                self.finishPhoto(result, raw: self.collectedRaw, mode: mode, exif: self.collectedExif)
                if let t = upToast { self.showToast(t) }
            }
        }
    }

    // MARK: LUNA 夜景 ART

    private func captureNightArt() {
        isBusy = true
        captureCancelled = false
        collectedExif = nil
        busyText = "LUNA Night · 拍摄 1/5"
        busyProgress = 0.05
        playShutter()
        let offsets: [Double] = [0.0, 0.2, -0.3, 0.1, -0.1]
        let flash = settings.flashOn

        func step(_ index: Int) {
            if captureCancelled || index >= offsets.count {
                engine.setExposureBias(ev)
                finishNightArt()
                return
            }
            busyText = "LUNA Night · 拍摄 \(index + 1)/\(offsets.count)"
            busyProgress = 0.06 + 0.6 * Double(index) / Double(offsets.count)
            engine.setExposureBias(ev + offsets[index])
            DispatchQueue.main.asyncAfter(deadline: .now() + (index == 0 ? 0.7 : 0.48)) { [weak self] in
                guard let self = self else { return }
                self.engine.capturePhoto(flashOn: flash, raw: false) { result in
                    switch result {
                    case .success(let photo):
                        // 注意：这里先不入滤镜。夜景会在 finishNightArt 里由 nightEnhance 统一套一次配方；
                        // 若这里再调 processPhoto，会造成滤镜被叠加两次（对比/饱和/色温全部翻倍）。
                        self.bracketFrames.append(photo.image)
                        // 以正中间曝光帧的实测参数作为水印信息
                        if index == offsets.count / 2 { self.collectedExif = photo.exif }
                    case .failure(let error):
                        if self.bracketFrames.isEmpty {
                            self.isBusy = false
                            self.busyProgress = nil
                            self.engine.setExposureBias(self.ev)
                            self.showToast(error.localizedDescription)
                            return
                        }
                    }
                    step(index + 1)
                }
            }
        }
        bracketFrames = []
        step(0)
    }

    private func finishNightArt() {
        let frames = bracketFrames
        bracketFrames = []
        guard !frames.isEmpty else {
            isBusy = false
            busyProgress = nil
            showToast("弱光拍摄时没有收到任何帧")
            return
        }
        busyText = "降噪，保留细节"
        busyProgress = 0.72
        let grade = currentGrade
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let merged = ImagePipeline.mergeHDR(frames: frames) ?? frames[0]
            let enhanced = ImagePipeline.nightEnhance(merged, grade: grade)
            DispatchQueue.main.async {
                self?.busyText = "正在保存"
                self?.busyProgress = 0.92
                self?.finishPhoto(enhanced, raw: nil, mode: .nightArt, exif: self?.collectedExif)
            }
        }
    }

    // MARK: LUNA 动态照片（约 3 秒短片）

    private func captureLiveArt() {
        isBusy = true
        busyText = "动态照片 · 录制中 3 秒"
        busyProgress = nil
        playShutter()
        engine.startMovieRecording(seconds: 3.0) { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .success(let url):
                self.busyText = "正在保存动态照片"
                PhotoSaver.saveMovie(url: url) { saveResult in
                    DispatchQueue.main.async {
                        self.isBusy = false
                        self.busyProgress = nil
                        switch saveResult {
                        case .success:
                            self.showToast("动态照片 · 约 3 秒已保存到相册")
                        case .failure(let error):
                            self.showToast(error.localizedDescription)
                        }
                    }
                }
            case .failure(let error):
                self.isBusy = false
                self.showToast(error.localizedDescription)
            }
        }
    }

    // MARK: 双重曝光

    private func captureDoubleExposureStep() {
        if let first = pendingFirstExposure {
            isBusy = true
            busyText = "正在合成双重曝光"
            busyProgress = nil
            playShutter()
            engine.capturePhoto(flashOn: settings.flashOn, raw: false) { [weak self] result in
                guard let self = self else { return }
                switch result {
                case .success(let photo):
                    let second = ImagePipeline.processPhoto(photo.image, grade: self.currentGrade)
                    DispatchQueue.global(qos: .userInitiated).async {
                        let merged = ImagePipeline.blendDoubleExposure(first: first, second: second)
                        DispatchQueue.main.async {
                            self.pendingFirstExposure = nil
                            self.finishPhoto(merged, raw: nil, mode: .doubleExposure, toastText: "已混合两次曝光", exif: photo.exif)
                        }
                    }
                case .failure(let error):
                    self.isBusy = false
                    self.showToast(error.localizedDescription)
                }
            }
        } else {
            isBusy = true
            busyText = "双重曝光：拍摄第一张"
            busyProgress = nil
            playShutter()
            engine.capturePhoto(flashOn: settings.flashOn, raw: false) { [weak self] result in
                guard let self = self else { return }
                switch result {
                case .success(let photo):
                    let first = ImagePipeline.processPhoto(photo.image, grade: self.currentGrade)
                    self.pendingFirstExposure = first
                    self.isBusy = false
                    self.showToast("照片 1/2 · 现在拍第二张")
                case .failure(let error):
                    self.isBusy = false
                    self.showToast(error.localizedDescription)
                }
            }
        }
    }

    // MARK: 统一成片与保存

    private func finishPhoto(_ image: UIImage, raw: Data?, mode: CaptureMode, toastText: String? = nil, exif: ExifSnapshot? = nil) {
        busyText = "正在保存"
        // 在主线程快照所有需要的参数，随后把裁切 / 相框 / 写盘等重活放到后台队列，
        // 避免 1200 万像素的 CoreImage + UIGraphicsImageRenderer 阻塞 UI。
        let aspect = currentAspect
        let frameOn = settings.frameEnabled
        let style = settings.frameStyle
        let snapGrade = settings.grade
        let skin = settings.skin
        let wide169 = settings.aspect169
        let wmOn = settings.watermarkEnabled
        let modelName = settings.watermarkName
        let evNow = ev
        let exifSnap = exif ?? collectedExif

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            var output = ImagePipeline.crop(image, toAspect: aspect)
            if frameOn {
                output = ImagePipeline.composeFrame(image: output, style: style, mode: mode, aspect: aspect, ev: evNow,
                                                    grade: snapGrade, skin: skin, wide169: wide169,
                                                    watermarkEnabled: wmOn, model: modelName, exif: exifSnap)
            }
            LocalGallery.save(image: output)
            DispatchQueue.main.async {
                self.refreshGallery()
                PhotoSaver.save(image: output, rawData: raw) { [weak self] result in
                    DispatchQueue.main.async {
                        guard let self = self else { return }
                        self.isBusy = false
                        self.busyProgress = nil
                        switch result {
                        case .success:
                            if let t = toastText {
                                self.showToast(t + " · 已保存到相册")
                            } else {
                                self.showToast("已保存到相册 · " + mode.title)
                            }
                        case .failure(let error):
                            self.showToast(error.localizedDescription + "（已存入应用内相册）")
                        }
                    }
                }
            }
        }
    }
}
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
    @Published var lastPhoto: UIImage?
    @Published var recentPhotos: [UIImage] = []
    @Published var pendingFirstExposure: UIImage?
    @Published var ev: Double = 0.0
    @Published var zoomFactor: Double = 1.0
    @Published var showWelcome = false
    @Published var viewerImage: UIImage?
    @Published var shutterFlash = false
    @Published var focusPoint: CGPoint?
    @Published var focusTick = 0

    private var toastWork: DispatchWorkItem?
    private var captureCancelled = false
    private var collectedRaw: Data?

    init() {
        showWelcome = !settings.welcomeSeen
        recentPhotos = LocalGallery.loadRecent()
        lastPhoto = recentPhotos.first
        engine.grade = settings.grade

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
        if settings.skin == .xpan { return 65.0 / 24.0 }
        return settings.aspect169 ? 16.0 / 9.0 : 4.0 / 3.0
    }

    var aspectLabel: String {
        if settings.skin == .xpan { return "XPAN · 65:24" }
        return settings.aspect169 ? "X2D II · 16:9" : "X2D II · 4:3"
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
        settings.skin = skin
        showToast(skin == .xpan ? "XPAN 界面 · 65:24" : "Hassleblad X2D II 界面")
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

    func handleTapFocus(at point: CGPoint) {
        engine.focus(at: point)
        focusPoint = point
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
        if countdown != nil { return }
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
        countdown = seconds
        if seconds <= 0 {
            countdown = nil
            completion()
            return
        }
        AudioServicesPlaySystemSound(1057)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            guard let self = self else { return }
            self.runCountdown(from: seconds - 1, completion: completion)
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
            AudioServicesPlaySystemSound(1108)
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
                self.finishPhoto(graded, raw: photo.rawData, mode: mode)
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
        busyText = "拍摄中 1/3"
        busyProgress = 0.05
        playShutter()
        let offsets: [Double] = [-0.8, 0.0, 0.8]
        let flash = settings.flashOn
        let wantRaw = settings.saveRaw && mode == .hqRaw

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
            if mode == .up {
                DispatchQueue.main.async {
                    self.busyText = "超分辨率处理"
                    self.busyProgress = 0.82
                }
                result = ImagePipeline.upscale(merged, factor: 1.6)
            } else if mode == .hqRaw && self.collectedRaw == nil {
                DispatchQueue.main.async {
                    self.showToast("HQ RAW 不可用（设备未提供 RAW 数据）— 已用多帧 JPEG 合成")
                }
            }
            _ = grade
            DispatchQueue.main.async {
                self.busyText = "正在保存"
                self.busyProgress = 0.9
                self.finishPhoto(result, raw: self.collectedRaw, mode: mode)
            }
        }
    }

    // MARK: LUNA 夜景 ART

    private func captureNightArt() {
        isBusy = true
        captureCancelled = false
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
                        let graded = ImagePipeline.processPhoto(photo.image, grade: self.currentGrade)
                        self.bracketFrames.append(graded)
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
                self?.finishPhoto(enhanced, raw: nil, mode: .nightArt)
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
                            self.finishPhoto(merged, raw: nil, mode: .doubleExposure, toastText: "已混合两次曝光")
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

    private func finishPhoto(_ image: UIImage, raw: Data?, mode: CaptureMode, toastText: String? = nil, alreadyGraded: Bool = true) {
        busyText = "正在保存"
        var output = image
        let aspect = currentAspect
        output = ImagePipeline.crop(output, toAspect: aspect)
        if settings.frameEnabled {
            output = ImagePipeline.composeFrame(image: output, style: settings.frameStyle, settings: settings, mode: mode, aspect: aspect, ev: ev)
        }
        LocalGallery.save(image: output)
        let saved = output
        DispatchQueue.main.async {
            self.lastPhoto = saved
            self.recentPhotos = LocalGallery.loadRecent()
        }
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
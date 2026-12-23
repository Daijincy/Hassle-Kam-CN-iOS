import UIKit
import Photos
import AVFoundation
import CoreImage

/// 一次拍摄时的真实曝光参数（用于相框水印信息行）
struct ExifSnapshot {
    var exposureTime: Double? = nil   // 快门时间（秒）
    var fNumber: Double? = nil        // 光圈值
    var iso: Double? = nil            // 感光度
}

struct CapturedPhoto {
    let image: UIImage
    let rawData: Data?
    let exif: ExifSnapshot?
}

/// 取景预览帧的独立发布通道：30fps 的帧更新只驱动取景画面本身刷新，
/// 不再经过 AppState.objectWillChange，避免整棵 HUD 每帧重算。
final class PreviewFeed: ObservableObject {
    @Published var image: UIImage?
}

/// 屏内曝光读数独立发布通道（约 2.5Hz），只驱动 ISO / 快门两处文字刷新，
/// 既保持安卓 vf 的实时读数，也不会让整棵 HUD 每帧重算。
final class ExposureFeed: ObservableObject {
    @Published var iso: Float = 100
    @Published var aperture: Float = 1.8
    @Published var shutterText: String = "1/125"
}

enum CameraError: LocalizedError {
    case noCamera
    case captureFailed
    case busy
    case recordingFailed

    var errorDescription: String? {
        switch self {
        case .noCamera: return "设备上未找到后置摄像头"
        case .captureFailed: return "拍摄失败"
        case .busy: return "正在拍摄，请稍后再试"
        case .recordingFailed: return "动态照片录制失败"
        }
    }
}

// MARK: - 相机引擎（AVFoundation：视频帧实时取景 + 拍照 + ProRAW + 动态短片）

final class CameraEngine: NSObject, ObservableObject {

    let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "com.daijincy.hasslekamcn.session")
    private let videoQueue = DispatchQueue(label: "com.daijincy.hasslekamcn.video")
    private let photoOutput = AVCapturePhotoOutput()
    private let movieOutput = AVCaptureMovieFileOutput()
    private let videoOutput = AVCaptureVideoDataOutput()
    private var device: AVCaptureDevice?
    private let ciContext = CIContext(options: nil)
    private var configured = false

    /// 取景预览帧（独立 ObjectWillChange 通道，不随 CameraEngine 的属性发布）
    let preview = PreviewFeed()
    /// 屏内 ISO / 光圈 / 快门实时读数
    let exposure = ExposureFeed()
    @Published var authorized = false
    @Published var usingSample = true
    @Published var isRecordingMovie = false
    @Published var cameraReady = false

    private let gradeLock = NSLock()
    private var _grade = GradeSettings()

    /// 当前预览调色参数（主线程写入，视频队列读取）
    var grade: GradeSettings {
        get {
            gradeLock.lock()
            defer { gradeLock.unlock() }
            return _grade
        }
        set {
            gradeLock.lock()
            _grade = newValue
            gradeLock.unlock()
        }
    }

    private var lastFrameTime: CFTimeInterval = 0
    private var lastExposureUpdate: CFTimeInterval = 0
    private var photoCompletion: ((Result<CapturedPhoto, Error>) -> Void)?
    private var processingImage: UIImage?
    private var processingRaw: Data?
    private var processingError: Error?
    private var pendingExif: ExifSnapshot?
    private var movieCompletion: ((Result<URL, Error>) -> Void)?
    private var currentAVOrientation: AVCaptureVideoOrientation = .landscapeRight

    var hasFlash: Bool { device?.hasFlash ?? false }
    var maxZoomFactor: CGFloat { min(8.0, device?.maxAvailableVideoZoomFactor ?? 2.0) }

    // HUD 用的当前曝光参数（真机读 AVCaptureDevice，模拟器/示例画面给固定示例值）
    var currentISO: Float { device?.iso ?? 100 }
    var currentAperture: Float { device?.lensAperture ?? 1.8 }
    var currentShutterText: String {
        guard let d = device else { return "1/125" }
        let sec = CMTimeGetSeconds(d.exposureDuration)
        guard sec > 0, sec.isFinite else { return "1/125" }
        if sec < 0.5 { return "1/\(Int((1.0 / sec).rounded()))" }
        return String(format: "%.1fs", sec)
    }

    override init() {
        super.init()
        // X2D 界面示例画面：不再使用已移除的 XPAN 素材
        preview.image = UIImage(named: "sample_x2d.jpg") ?? UIImage(named: "sample_xpan.jpg")
    }

    private func refreshExposureFeed() {
        let iso = device?.iso ?? 100
        let ap = device?.lensAperture ?? 1.8
        let shutter = currentShutterText
        if abs(exposure.iso - iso) > 0.5 { exposure.iso = iso }
        if abs(exposure.aperture - ap) > 0.01 { exposure.aperture = ap }
        if exposure.shutterText != shutter { exposure.shutterText = shutter }
    }

    // MARK: 生命周期

    func start() {
        #if targetEnvironment(simulator)
        DispatchQueue.main.async {
            self.usingSample = true
            self.cameraReady = false
        }
        return
        #else
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            DispatchQueue.main.async { self.authorized = true }
            configureAndRun()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    self.authorized = granted
                    if granted {
                        self.configureAndRun()
                    } else {
                        self.usingSample = true
                    }
                }
            }
        default:
            DispatchQueue.main.async {
                self.authorized = false
                self.usingSample = true
            }
        }
        #endif
    }

    private func configureAndRun() {
        sessionQueue.async {
            if self.configured {
                if !self.session.isRunning { self.session.startRunning() }
                return
            }
            self.session.beginConfiguration()
            self.session.sessionPreset = .hd1920x1080

            let discovery = AVCaptureDevice.DiscoverySession(
                deviceTypes: [.builtInWideAngleCamera, .builtInDualCamera, .builtInTripleCamera],
                mediaType: .video,
                position: .back
            )
            let dev = discovery.devices.first ?? AVCaptureDevice.default(for: .video)
            guard let camera = dev, let input = try? AVCaptureDeviceInput(device: camera), self.session.canAddInput(input) else {
                self.session.commitConfiguration()
                DispatchQueue.main.async {
                    self.usingSample = true
                    self.cameraReady = false
                }
                return
            }
            self.session.addInput(input)
            self.device = camera

            if self.session.canAddOutput(self.photoOutput) {
                self.session.addOutput(self.photoOutput)
                self.photoOutput.isHighResolutionCaptureEnabled = true
                // 设置允许的最高画质优先级，后面 capturePhoto 里把单次请求设为 .quality 才不会抛异常
                self.photoOutput.maxPhotoQualityPrioritization = .quality
                // 必须显式开启 ProRAW，否则 availableRawPhotoPixelFormatTypes 为空，HQ RAW 永远拿不到 DNG
                if self.photoOutput.isAppleProRAWSupported {
                    self.photoOutput.isAppleProRAWEnabled = true
                }
            }

            self.videoOutput.videoSettings = [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
            ]
            self.videoOutput.alwaysDiscardsLateVideoFrames = true
            self.videoOutput.setSampleBufferDelegate(self, queue: self.videoQueue)
            if self.session.canAddOutput(self.videoOutput) {
                self.session.addOutput(self.videoOutput)
            }

            self.session.commitConfiguration()
            self.applyOrientationToConnections()
            self.configured = true
            self.session.startRunning()
            DispatchQueue.main.async {
                self.cameraReady = true
                self.usingSample = false
                self.refreshExposureFeed()
            }
        }
    }

    func stop() {
        sessionQueue.async {
            if self.movieOutput.isRecording { self.movieOutput.stopRecording() }
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    /// 从后台回到前台时恢复会话（配置已完成才恢复，首次授权流程由 start() 负责）
    func resume() {
        sessionQueue.async {
            guard self.configured, self.device != nil, !self.session.isRunning else { return }
            self.session.startRunning()
        }
    }

    /// 根据界面方向切换取景/照片方向（支持左右两种横屏）
    func setVideoOrientation(_ orientation: AVCaptureVideoOrientation) {
        sessionQueue.async {
            self.currentAVOrientation = orientation
            self.applyOrientationToConnections()
        }
    }

    private func applyOrientationToConnections() {
        let connections: [AVCaptureConnection?] = [
            self.photoOutput.connection(with: .video),
            self.videoOutput.connection(with: .video),
            self.movieOutput.connection(with: .video)
        ]
        for case let conn? in connections {
            if conn.isVideoOrientationSupported {
                conn.videoOrientation = self.currentAVOrientation
            }
        }
    }

    // MARK: 对焦 / 曝光 / 变焦

    func focus(at point: CGPoint) {
        sessionQueue.async {
            guard let device = self.device else { return }
            let p = CGPoint(x: max(0.02, min(0.98, point.x)), y: max(0.02, min(0.98, point.y)))
            do {
                try device.lockForConfiguration()
                if device.isFocusPointOfInterestSupported {
                    device.focusPointOfInterest = p
                    device.focusMode = device.isFocusModeSupported(.autoFocus) ? .autoFocus : .continuousAutoFocus
                }
                if device.isExposurePointOfInterestSupported {
                    device.exposurePointOfInterest = p
                    device.exposureMode = device.isExposureModeSupported(.autoExpose) ? .autoExpose : .continuousAutoExposure
                }
                device.unlockForConfiguration()
            } catch {
                // 忽略锁定失败
            }
        }
    }

    func setExposureBias(_ ev: Double) {
        sessionQueue.async {
            guard let device = self.device else { return }
            let clamped = max(Double(device.minExposureTargetBias), min(Double(device.maxExposureTargetBias), ev))
            do {
                try device.lockForConfiguration()
                device.setExposureTargetBias(Float(clamped), completionHandler: nil)
                device.unlockForConfiguration()
            } catch {
                // 忽略
            }
        }
    }

    func setZoom(_ factor: CGFloat) {
        sessionQueue.async {
            guard let device = self.device else { return }
            let clamped = max(1.0, min(device.maxAvailableVideoZoomFactor, factor))
            do {
                try device.lockForConfiguration()
                device.videoZoomFactor = clamped
                device.unlockForConfiguration()
            } catch {
                // 忽略
            }
        }
    }

    func resetZoom() {
        setZoom(1.0)
    }

    // MARK: 拍照

    func capturePhoto(flashOn: Bool, raw: Bool, completion: @escaping (Result<CapturedPhoto, Error>) -> Void) {
        sessionQueue.async {
            guard let device = self.device else {
                DispatchQueue.main.async { completion(.failure(CameraError.noCamera)) }
                return
            }
            guard self.session.outputs.contains(self.photoOutput) else {
                DispatchQueue.main.async { completion(.failure(CameraError.noCamera)) }
                return
            }
            if self.photoCompletion != nil {
                DispatchQueue.main.async { completion(.failure(CameraError.busy)) }
                return
            }
            self.processingImage = nil
            self.processingRaw = nil
            self.processingError = nil

            // 记录当前真实的曝光参数（快门时间 / 光圈 / ISO），写入相框水印
            var exif = ExifSnapshot()
            let duration = CMTimeGetSeconds(device.exposureDuration)
            if duration.isFinite && duration > 0 { exif.exposureTime = duration }
            let aperture = Double(device.lensAperture)
            if aperture > 0 { exif.fNumber = aperture }
            let iso = Double(device.iso)
            if iso > 0 { exif.iso = iso }
            self.pendingExif = exif

            var settings: AVCapturePhotoSettings
            if raw, self.photoOutput.isAppleProRAWSupported, self.photoOutput.isAppleProRAWEnabled, let rawType = self.photoOutput.availableRawPhotoPixelFormatTypes.first {
                settings = AVCapturePhotoSettings(rawPixelFormatType: rawType, processedFormat: [AVVideoCodecKey: AVVideoCodecType.jpeg])
            } else {
                settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg])
            }
            if device.hasFlash {
                settings.flashMode = flashOn ? .on : .off
            }
            settings.photoQualityPrioritization = .quality
            // 高分辨率拍照与画质优先同时开启时，系统要求关闭“快速拍摄优先”
            if let conn = self.photoOutput.connection(with: .video), conn.isVideoOrientationSupported {
                conn.videoOrientation = self.currentAVOrientation
            }
            self.photoCompletion = completion
            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }
}

// MARK: - 视频帧回调（实时预览）

extension CameraEngine: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let now = CACurrentMediaTime()
        if now - lastFrameTime < 1.0 / 30.0 { return }
        lastFrameTime = now
        if now - lastExposureUpdate >= 0.4 {
            lastExposureUpdate = now
            DispatchQueue.main.async { [weak self] in self?.refreshExposureFeed() }
        }
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let current = self.grade
        guard let img = ImagePipeline.previewFrame(from: buffer, grade: current, maxWidth: 1100) else { return }
        DispatchQueue.main.async {
            self.preview.image = img
            if self.usingSample { self.usingSample = false }
        }
    }
}

// MARK: - 拍照回调

extension CameraEngine: AVCapturePhotoCaptureDelegate {
    // AVFoundation 在内部串行队列回调 delegate；统一转到 sessionQueue 串行处理，
    // 保证与 capturePhoto 里对 photoCompletion / processingImage 的读写不发生竞争，
    // 同时保持 didFinishProcessingPhoto → didFinishCaptureFor 的先后顺序。
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        sessionQueue.async {
            if let error = error {
                self.processingError = error
                return
            }
            if let data = photo.fileDataRepresentation(), let img = UIImage(data: data) {
                self.processingImage = img
            }
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingRawPhoto rawPhoto: AVCapturePhoto, error: Error?) {
        sessionQueue.async {
            if let data = rawPhoto.fileDataRepresentation() {
                self.processingRaw = data
            }
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings, error: Error?) {
        sessionQueue.async {
            let completion = self.photoCompletion
            self.photoCompletion = nil
            let img = self.processingImage
            let raw = self.processingRaw
            let exif = self.pendingExif
            self.pendingExif = nil
            let err = error ?? self.processingError
            DispatchQueue.main.async {
                if let img = img {
                    completion?(.success(CapturedPhoto(image: img, rawData: raw, exif: exif)))
                } else {
                    completion?(.failure(err ?? CameraError.captureFailed))
                }
            }
        }
    }
}

// MARK: - 动态照片（3 秒短片）

extension CameraEngine: AVCaptureFileOutputRecordingDelegate {
    func startMovieRecording(seconds: Double, completion: @escaping (Result<URL, Error>) -> Void) {
        sessionQueue.async {
            guard self.device != nil else {
                DispatchQueue.main.async { completion(.failure(CameraError.noCamera)) }
                return
            }
            if self.movieCompletion != nil {
                DispatchQueue.main.async { completion(.failure(CameraError.busy)) }
                return
            }
            if !self.session.outputs.contains(self.movieOutput) {
                self.session.beginConfiguration()
                if self.session.canAddOutput(self.movieOutput) {
                    self.session.addOutput(self.movieOutput)
                    if let conn = self.movieOutput.connection(with: .video) {
                        if conn.isVideoOrientationSupported { conn.videoOrientation = self.currentAVOrientation }
                        if conn.isVideoMirroringSupported { conn.isVideoMirrored = false }
                    }
                }
                self.session.commitConfiguration()
            }
            // 未成功挂上 movieOutput 时直接报错，避免 startRecording 抛异常
            guard self.session.outputs.contains(self.movieOutput) else {
                DispatchQueue.main.async { completion(.failure(CameraError.recordingFailed)) }
                return
            }
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("liveart_\(UUID().uuidString).mov")
            self.movieCompletion = completion
            self.movieOutput.startRecording(to: url, recordingDelegate: self)
            self.sessionQueue.asyncAfter(deadline: .now() + max(1.0, seconds)) {
                if self.movieOutput.isRecording {
                    self.movieOutput.stopRecording()
                }
            }
        }
    }

    func fileOutput(_ output: AVCaptureFileOutput, didStartRecordingTo fileURL: URL, from connections: [AVCaptureConnection]) {
        DispatchQueue.main.async { self.isRecordingMovie = true }
    }

    func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL, from connections: [AVCaptureConnection], error: Error?) {
        let completion = movieCompletion
        movieCompletion = nil
        DispatchQueue.main.async {
            self.isRecordingMovie = false
            if let error = error {
                completion?(.failure(error))
            } else {
                completion?(.success(outputFileURL))
            }
        }
        sessionQueue.async {
            if self.session.outputs.contains(self.movieOutput) {
                self.session.beginConfiguration()
                self.session.removeOutput(self.movieOutput)
                self.session.commitConfiguration()
            }
        }
    }
}
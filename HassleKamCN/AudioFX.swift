import SwiftUI
import UIKit
import AVFoundation

// MARK: - 原版 WAV 音效播放（安卓 APK res/raw 原样搬运）

enum AudioFX {
    private static var player: AVAudioPlayer?

    @discardableResult
    static func play(_ name: String, ext: String = "wav", volume: Float = 1.0) -> Bool {
        guard let url = Bundle.main.url(forResource: name, withExtension: ext) else { return false }
        do {
            let p = try AVAudioPlayer(contentsOf: url)
            p.volume = volume
            p.prepareToPlay()
            p.play()
            player = p
            return true
        } catch {
            return false
        }
    }
}

// MARK: - 原版介绍 / 开机动画（安卓 APK raw 内 mp4 原样搬运）

enum IntroClip: String, Identifiable, Equatable {
    case lunaFR = "intro_luna_fr"      // LUNA.FR 演示（9.5s · 1280×576）
    case starburst = "intro_starburst" // 60 FPS 星芒演示（9.6s · 1280×576）

    var id: String { rawValue }

    var title: String {
        switch self {
        case .lunaFR: return "LUNA.FR"
        case .starburst: return "60 FPS 光学星芒"
        }
    }

    var subtitle: String {
        switch self {
        case .lunaFR: return "LUNA AI · 实时构图与曝光演示（安卓原版动画）"
        case .starburst: return "6–12 翅星芒 · f/1.8–f/4 光圈联动（安卓原版动画）"
        }
    }
}

struct IntroVideoOverlay: View {
    @EnvironmentObject var app: AppState
    let clip: IntroClip
    @State private var player = AVPlayer()
    @State private var started = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            PlayerLayerView(player: player)
                .ignoresSafeArea()

            VStack {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(clip.title)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                        Text(clip.subtitle)
                            .font(.system(size: 10))
                            .foregroundColor(.white.opacity(0.65))
                    }
                    Spacer(minLength: 0)
                    Button {
                        player.pause()
                        app.dismissIntroVideo(clip)
                    } label: {
                        Text("跳过")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .frame(height: 28)
                            .background(Capsule().fill(Color.black.opacity(0.55)))
                            .overlay(Capsule().stroke(Color.white.opacity(0.3), lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                Spacer()
            }
        }
        .onAppear {
            guard !started else { return }
            started = true
            if let url = Bundle.main.url(forResource: clip.rawValue, withExtension: "mp4") {
                let item = AVPlayerItem(url: url)
                player.replaceCurrentItem(with: item)
                player.isMuted = false
                player.play()
            } else {
                // 素材缺失时直接关闭，不阻塞界面
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    app.dismissIntroVideo(clip)
                }
            }
        }
        .onDisappear {
            player.pause()
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemDidPlayToEndTime)) { note in
            if let item = note.object as? AVPlayerItem, item == player.currentItem {
                app.dismissIntroVideo(clip)
            }
        }
    }
}

/// 用 AVPlayerLayer 原生播放（无系统控制条，行为与安卓 VideoView 一致）
final class PlayerContainerView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
}

struct PlayerLayerView: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> PlayerContainerView {
        let v = PlayerContainerView()
        v.backgroundColor = .black
        v.playerLayer.player = player
        v.playerLayer.videoGravity = .resizeAspect
        return v
    }

    func updateUIView(_ uiView: PlayerContainerView, context: Context) {
        if uiView.playerLayer.player !== player {
            uiView.playerLayer.player = player
        }
    }
}
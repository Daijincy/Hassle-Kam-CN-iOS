import SwiftUI
import UIKit

@main
struct HassleKamCNApp: App {
    @StateObject private var app = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(app)
                .preferredColorScheme(.dark)
                .statusBarHidden(true)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // 纯色底铺满整屏（包括刘海 / 灵动岛所在区域），HUD 主体则限制在安全区内排版
                HKColor.background.ignoresSafeArea()

                // XPAN 界面已从 iOS 版移除，仅保留 X2D 操作界面
                X2DHUD(size: geo.size)

                if app.settings.mode == .liveArt && app.engine.isRecordingMovie {
                    RecordingBadge()
                        .position(x: geo.size.width / 2, y: geo.size.height / 2 - 44)
                }

                if app.isBusy {
                    BusyOverlay(size: geo.size)
                }

                if let cd = app.countdown {
                    CountdownOverlay(value: cd)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .id(cd)
                }

                if let toast = app.toast {
                    ToastView(text: toast)
                        .position(x: geo.size.width / 2, y: geo.size.height - 52)
                        .transition(.opacity)
                }

                if app.panel != nil {
                    PanelOverlay(size: geo.size)
                        .transition(.opacity)
                }

                if app.showWelcome {
                    WelcomeOverlay(size: geo.size)
                        .transition(.opacity)
                }

                if let img = app.viewerImage {
                    PhotoViewer(image: img)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .transition(.opacity)
                }

                if let clip = app.introVideo {
                    IntroVideoOverlay(clip: clip)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .transition(.opacity)
                        .zIndex(60)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        // 按安卓原版 1:1 铺满整屏：忽略安全区，避免横屏左右黑边导致整机 HUD 缩小。
        .ignoresSafeArea()
        .persistentSystemOverlays(.hidden)
        .onAppear {
            UIDevice.current.beginGeneratingDeviceOrientationNotifications()
            app.refreshOrientation()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)) { _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                app.refreshOrientation()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            app.refreshOrientation()
        }
        .onChange(of: scenePhase) { phase in
            switch phase {
            case .background:
                app.engine.stop()
            case .active:
                app.engine.resume()
                app.refreshOrientation()
            default:
                break
            }
        }
    }
}
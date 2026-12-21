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

    var body: some View {
        GeometryReader { geo in
            ZStack {
                HKColor.background

                if app.settings.skin == .xpan {
                    XPanHUD(size: geo.size)
                } else {
                    X2DHUD(size: geo.size)
                }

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
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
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
    }
}
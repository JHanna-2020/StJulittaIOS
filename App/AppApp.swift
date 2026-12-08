import SwiftUI
import FirebaseCore

@main
struct AppApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate



    @AppStorage("appearanceMode") var appearanceMode = 0
    @Environment(\.scenePhase) private var scenePhase

    var selectedColorScheme: ColorScheme? {
        switch appearanceMode {
        case 1:
            return .light
        case 2:
            return .dark
        default:
            return nil
        }
    }

    var body: some Scene {
        WindowGroup {
            AppViewController()
                .preferredColorScheme(selectedColorScheme)
                // Cover the UI in the app switcher so notes and forms don't show up in the snapshot.
                .overlay {
                    if scenePhase != .active {
                        Color(.systemBackground).ignoresSafeArea()
                    }
                }
        }
    }
}

import SwiftUI
import FirebaseCore
import FirebaseMessaging
#if canImport(FirebaseAppCheck)
import FirebaseAppCheck
#endif
import UserNotifications

// MARK: - App Delegate (Push Notifications Setup)

class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate, MessagingDelegate {

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // App Check must be configured before FirebaseApp.configure().
        #if canImport(FirebaseAppCheck)
        AppCheck.setAppCheckProviderFactory(StJulittaAppCheckFactory())
        #endif
        FirebaseApp.configure()

        // Give this device an anonymous identity up front so confession bookings can be tied to it.
        Task { _ = try? await AuthSession.currentUser() }

        UNUserNotificationCenter.current().delegate = self
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }

        application.registerForRemoteNotifications()
        Messaging.messaging().delegate = self

        return true
    }

    func application(_ application: UIApplication,
                     didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        #if DEBUG
        Messaging.messaging().setAPNSToken(deviceToken, type: .sandbox)
        #else
        Messaging.messaging().setAPNSToken(deviceToken, type: .prod)
        #endif
    }

    func application(_ application: UIApplication,
                     didFailToRegisterForRemoteNotificationsWithError error: Error) {
        #if DEBUG
        print("❌ APNs registration failed: \(error)")
        #endif
    }

    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        let enabled = UserDefaults.standard.object(forKey: "announcementNotificationsEnabled") as? Bool ?? true
        if enabled {
            Messaging.messaging().subscribe(toTopic: "allUsers") { error in
                #if DEBUG
                if let error {
                    print("❌ Topic subscription failed: \(error)")
                } else {
                    print("✅ Subscribed to allUsers topic")
                }
                #endif
            }
        }
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}

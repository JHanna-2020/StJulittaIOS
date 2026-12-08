//
//  AppSettings.swift
//  App
//
//  Created by John Hanna on 3/10/26.
//

import SwiftUI
import FirebaseMessaging
import UserNotifications

struct AppSettingsView: View {

    @AppStorage("appearanceMode") var appearanceMode = 0
    @AppStorage("appFontSize") var appFontSize: Double = 16
    @AppStorage("announcementNotificationsEnabled") var announcementNotificationsEnabled = true
    @AppStorage("reminderNotificationsEnabled") var reminderNotificationsEnabled = true
    @State private var showOnboarding = false

    var body: some View {

        Form {

            Section(header:
                Text("Notifications")
                    .font(.system(size: appFontSize, weight: .semibold))
            ) {
                Toggle(isOn: $announcementNotificationsEnabled) {
                    Label("Announcements", systemImage: "bell.badge")
                        .font(.system(size: appFontSize))
                }
                .onChange(of: announcementNotificationsEnabled) { _, enabled in
                    if enabled {
                        Messaging.messaging().subscribe(toTopic: "allUsers") { _ in }
                    } else {
                        Messaging.messaging().unsubscribe(fromTopic: "allUsers") { _ in }
                    }
                }

                Toggle(isOn: $reminderNotificationsEnabled) {
                    Label("Prayer & Bible Reminders", systemImage: "alarm")
                        .font(.system(size: appFontSize))
                }
                .onChange(of: reminderNotificationsEnabled) { _, enabled in
                    if enabled {
                        ReminderScheduler.rescheduleAll()
                    } else {
                        ReminderScheduler.cancelAll()
                    }
                }
            }

            Section(header:
                Text("Appearance")
                    .font(.system(size: appFontSize, weight: .semibold))
            ) {

                Picker("Theme", selection: $appearanceMode) {

                    Text("System")
                        .font(.system(size: appFontSize))
                        .tag(0)
                    Text("Light")
                        .font(.system(size: appFontSize))
                        .tag(1)
                    Text("Dark")
                        .font(.system(size: appFontSize))
                        .tag(2)

                }
                .pickerStyle(.segmented)

            }

            Section(header:
                Text("Text Size")
                    .font(.system(size: appFontSize, weight: .semibold))
            ) {

                HStack {
                    Text("A")
                        .font(.system(size: 12))

                    Slider(value: $appFontSize, in: 12...30)

                    Text("A")
                        .font(.system(size: 24))
                }

                Button("Reset Font Size") {
                    appFontSize = 16
                }
                .font(.system(size: appFontSize))

            }

            Section {
                Button {
                    UserDefaults.standard.removeObject(forKey: "lastOnboardedVersion")
                    showOnboarding = true
                } label: {
                    Label("App Tour", systemImage: "hand.wave")
                        .font(.system(size: appFontSize))
                }
            }

            Section {
                NavigationLink(destination: AdminLoginView()) {
                    Label("Priest / Admin Access", systemImage: "lock.shield")
                        .font(.system(size: appFontSize))
                }
            }

        }
        .navigationTitle("Settings")
        .fullScreenCover(isPresented: $showOnboarding) {
            OnboardingView(isPresented: $showOnboarding)
        }
    }
}

//
//  Reminders.swift
//  App
//
//  Created by John Hanna on 4/20/26.
//

import SwiftUI
import UserNotifications

// MARK: - Scheduler (shared with AppSettings)

enum ReminderScheduler {
    struct Config {
        let id: String
        let label: String
        let icon: String
        let iconColor: Color
        let title: String
        let body: String
        let enabledKey: String
        let timeKey: String
        let daysKey: String
        /// Must match the @AppStorage default in RemindersView: defaults aren't written to
        /// UserDefaults until the user changes them.
        let defaultTime: Double
    }

    static let configs: [Config] = [
        Config(id: "morningPrayer",  label: "Morning Prayer", icon: "sunrise.fill",  iconColor: .yellow,
               title: "Time to Pray",      body: "Start your day with morning prayer.",
               enabledKey: "reminderMorningPrayerEnabled",  timeKey: "reminderMorningPrayerTime",  daysKey: "reminderMorningPrayerDays", defaultTime: 7 * 3600),
        Config(id: "noonPrayer",     label: "Noon Prayer",    icon: "sun.max.fill",  iconColor: .yellow,
               title: "Noon Prayer",       body: "Pause and pray at midday.",
               enabledKey: "reminderNoonPrayerEnabled",     timeKey: "reminderNoonPrayerTime",     daysKey: "reminderNoonPrayerDays", defaultTime: 12 * 3600),
        Config(id: "eveningPrayer",  label: "Evening Prayer", icon: "sunset.fill",   iconColor: .yellow,
               title: "Evening Prayer",    body: "End your day in prayer.",
               enabledKey: "reminderEveningPrayerEnabled",  timeKey: "reminderEveningPrayerTime",  daysKey: "reminderEveningPrayerDays", defaultTime: 18 * 3600),
        Config(id: "bibleReading",   label: "Bible Reading",  icon: "book.fill",     iconColor: .primary,
               title: "Bible Reading",     body: "Your daily Bible reading awaits.",
               enabledKey: "reminderBibleReadingEnabled",   timeKey: "reminderBibleReadingTime",   daysKey: "reminderBibleReadingDays", defaultTime: 20 * 3600),
    ]

    static func cancelAll() {
        let ids = configs.flatMap { cfg in (1...7).map { "\(cfg.id)_\($0)" } }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }

    static func rescheduleAll() {
        let ud = UserDefaults.standard
        for cfg in configs {
            let enabled = ud.object(forKey: cfg.enabledKey) as? Bool ?? false
            let time    = ud.object(forKey: cfg.timeKey)    as? Double ?? cfg.defaultTime
            let days    = ud.object(forKey: cfg.daysKey)    as? Int ?? 127
            schedule(cfg: cfg, enabled: enabled, time: time, days: days)
        }
    }

    /// iOS keeps repeating reminders across app updates, so ones left by older versions (some at
    /// midnight) fire until removed. Run at launch: clears them and rebuilds from the saved settings.
    static func repair() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: idsToClear(pending))
        rescheduleAll()
    }

    /// Everything except confession appointments, which are scheduled only once, at booking.
    static func idsToClear(_ pending: [String]) -> [String] {
        pending.filter { !$0.hasPrefix("confessionReminder") }
    }

    static func schedule(cfg: Config, enabled: Bool, time: Double, days: Int) {
        let center = UNUserNotificationCenter.current()
        let allIDs = (1...7).map { "\(cfg.id)_\($0)" }
        center.removePendingNotificationRequests(withIdentifiers: allIDs)

        let masterEnabled = UserDefaults.standard.object(forKey: "reminderNotificationsEnabled") as? Bool ?? true
        guard enabled && masterEnabled else { return }

        for bitIndex in 0..<7 {
            guard (days >> bitIndex) & 1 == 1 else { continue }
            let content = UNMutableNotificationContent()
            content.title = cfg.title
            content.body  = cfg.body
            content.sound = UNNotificationSound(named: UNNotificationSoundName(rawValue: "churchbells.mp3"))

            var comps = DateComponents()
            comps.weekday = bitIndex + 1
            comps.hour    = Int(time) / 3600
            comps.minute  = (Int(time) % 3600) / 60

            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
            let request = UNNotificationRequest(identifier: "\(cfg.id)_\(bitIndex + 1)", content: content, trigger: trigger)
            center.add(request)
        }
    }
}

// MARK: - Main View

struct RemindersView: View {
    @AppStorage("appFontSize") private var appFontSize: Double = 16

    @AppStorage("reminderMorningPrayerEnabled") private var morningEnabled = false
    @AppStorage("reminderMorningPrayerTime")    private var morningTime: Double = 7 * 3600
    @AppStorage("reminderMorningPrayerDays")    private var morningDays: Int = 127

    @AppStorage("reminderNoonPrayerEnabled")    private var noonEnabled = false
    @AppStorage("reminderNoonPrayerTime")       private var noonTime: Double = 12 * 3600
    @AppStorage("reminderNoonPrayerDays")       private var noonDays: Int = 127

    @AppStorage("reminderEveningPrayerEnabled") private var eveningEnabled = false
    @AppStorage("reminderEveningPrayerTime")    private var eveningTime: Double = 18 * 3600
    @AppStorage("reminderEveningPrayerDays")    private var eveningDays: Int = 127

    @AppStorage("reminderBibleReadingEnabled")  private var bibleEnabled = false
    @AppStorage("reminderBibleReadingTime")     private var bibleTime: Double = 20 * 3600
    @AppStorage("reminderBibleReadingDays")     private var bibleDays: Int = 127

    var body: some View {
        Form {
            Section(
                header: Text("Prayer")
                    .font(.system(size: appFontSize, weight: .semibold))
            ) {
                ReminderRow(cfg: ReminderScheduler.configs[0], isEnabled: $morningEnabled,
                            storedSeconds: $morningTime, daysMask: $morningDays, fontSize: appFontSize)
                ReminderRow(cfg: ReminderScheduler.configs[1], isEnabled: $noonEnabled,
                            storedSeconds: $noonTime,    daysMask: $noonDays,    fontSize: appFontSize)
                ReminderRow(cfg: ReminderScheduler.configs[2], isEnabled: $eveningEnabled,
                            storedSeconds: $eveningTime, daysMask: $eveningDays, fontSize: appFontSize)
            }

            Section(
                header: Text("Bible Reading")
                    .font(.system(size: appFontSize, weight: .semibold))
            ) {
                ReminderRow(cfg: ReminderScheduler.configs[3], isEnabled: $bibleEnabled,
                            storedSeconds: $bibleTime, daysMask: $bibleDays, fontSize: appFontSize)
            }
        }
        .navigationTitle("Reminders")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        }
    }
}

// MARK: - Reminder Row

private struct ReminderRow: View {
    let cfg: ReminderScheduler.Config
    @Binding var isEnabled: Bool
    @Binding var storedSeconds: Double
    @Binding var daysMask: Int
    let fontSize: Double

    private let dayLabels = ["S", "M", "T", "W", "T", "F", "S"]

    var body: some View {
        VStack(spacing: 0) {
            Toggle(isOn: $isEnabled) {
                HStack(spacing: 8) {
                    Image(systemName: cfg.icon)
                        .foregroundColor(cfg.iconColor)
                        .frame(width: 22)
                    Text(cfg.label)
                }
                .font(.system(size: fontSize))
            }
            .onChange(of: isEnabled) { _, enabled in
                ReminderScheduler.schedule(cfg: cfg, enabled: enabled, time: storedSeconds, days: daysMask)
            }

            if isEnabled {
                
                DatePicker(
                    "",
                    
                    selection: Binding(
                        get: { secondsToDate(storedSeconds) },
                        set: { storedSeconds = dateToSeconds($0) }
                    ),
                    displayedComponents: .hourAndMinute
                )
                .padding(.top, 12)
                .labelsHidden()
                .frame(maxWidth: .infinity, alignment: .trailing)
                .onChange(of: storedSeconds) { _, newVal in
                    ReminderScheduler.schedule(cfg: cfg, enabled: isEnabled, time: newVal, days: daysMask)
                }

                Divider().padding(.leading, 36)

                HStack(spacing: 0) {
                    ForEach(Array(0..<7), id: \.self) { index in
                        let selected = (daysMask >> index) & 1 == 1
                        Button {
                            let newMask = daysMask ^ (1 << index)
                            guard newMask != 0 else { return }
                            daysMask = newMask
                            ReminderScheduler.schedule(cfg: cfg, enabled: isEnabled, time: storedSeconds, days: newMask)
                        } label: {
                            Text(dayLabels[index])
                                .font(.system(size: fontSize - 3, weight: .semibold))
                                .frame(maxWidth: .infinity)
                                .frame(height: 32)
                                .background(selected ? Color.accentColor : Color(.systemGray5))
                                .foregroundColor(selected ? .white : .secondary)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 10)
            }
        }
    }

    private func secondsToDate(_ seconds: Double) -> Date {
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        comps.hour = Int(seconds) / 3600
        comps.minute = (Int(seconds) % 3600) / 60
        comps.second = 0
        return Calendar.current.date(from: comps) ?? Date()
    }

    private func dateToSeconds(_ date: Date) -> Double {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
        return Double((comps.hour ?? 0) * 3600 + (comps.minute ?? 0) * 60)
    }
}

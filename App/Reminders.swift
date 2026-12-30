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

    /// Everything except confession and event reminders, which are scheduled only once.
    static func idsToClear(_ pending: [String]) -> [String] {
        pending.filter { !$0.hasPrefix("confessionReminder") && !$0.hasPrefix(EventReminder.prefix) }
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

// MARK: - Church Event Reminders

/// One-time reminders for church calendar events. The chosen time and the event's start are kept
/// in the notification itself, so there is nothing else to store or keep in sync.
enum EventReminder {
    static let prefix = "eventReminder_"
    static let choices: [(minutes: Int, label: String)] = [
        (30, "30 minutes before"), (60, "1 hour before"), (120, "2 hours before"), (1440, "1 day before")
    ]

    struct Saved: Equatable {
        let id: String
        let title: String
        let start: Date
        let minutes: Int
    }

    enum Change: Equatable {
        case move(from: String, to: String, minutes: Int)
        case remove(eventID: String)
    }

    static func label(for minutes: Int) -> String {
        choices.first { $0.minutes == minutes }?.label ?? "\(minutes) minutes before"
    }

    /// The choices whose reminder time hasn't passed yet.
    static func available(for start: Date, now: Date = Date()) -> [Int] {
        choices.map(\.minutes).filter { start.addingTimeInterval(-Double($0) * 60) > now }
    }

    /// Returns false when notifications are turned off for the app.
    static func schedule(_ event: CalendarEvent, minutes: Int) async -> Bool {
        guard let start = event.start.parsedDateTime else { return false }
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) == true else { return false }

        let content = UNMutableNotificationContent()
        content.title = event.summary ?? "Church Event"
        content.body = "Starts \(start.formatted(.dateTime.weekday(.wide).month().day().hour().minute()))."
        content.sound = .default
        content.userInfo = ["start": start.timeIntervalSince1970, "minutes": minutes]

        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute],
                                                    from: start.addingTimeInterval(-Double(minutes) * 60))
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        // Adding a request with the same identifier replaces the old one.
        do {
            try await center.add(UNNotificationRequest(identifier: prefix + event.id, content: content, trigger: trigger))
            return true
        } catch {
            return false
        }
    }

    static func cancel(eventID: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [prefix + eventID])
    }

    static func saved() async -> [Saved] {
        await UNUserNotificationCenter.current().pendingNotificationRequests().compactMap { request in
            guard request.identifier.hasPrefix(prefix),
                  let start = request.content.userInfo["start"] as? Double,
                  let minutes = request.content.userInfo["minutes"] as? Int else { return nil }
            return Saved(id: String(request.identifier.dropFirst(prefix.count)), title: request.content.title,
                         start: Date(timeIntervalSince1970: start), minutes: minutes)
        }
    }

    /// Moves reminders for rescheduled events and removes those whose event is gone.
    /// Only call this with the complete calendar: a missing event counts as cancelled.
    static func reconcile(with events: [CalendarEvent]) async {
        for change in changes(saved: await saved(), events: events) {
            switch change {
            case let .move(oldID, newID, minutes):
                // The old reminder goes only once the new one is in place.
                if let event = events.first(where: { $0.id == newID }),
                   await schedule(event, minutes: minutes), newID != oldID { cancel(eventID: oldID) }
            case let .remove(id):
                cancel(eventID: id)
            }
        }
    }

    static func changes(saved: [Saved], events: [CalendarEvent], now: Date = Date()) -> [Change] {
        saved.compactMap { reminder in
            guard let event = events.first(where: { $0.id == reminder.id })
                    ?? replacement(for: reminder, in: events, taken: Set(saved.map(\.id)), now: now),
                  let start = event.start.parsedDateTime else {
                return .remove(eventID: reminder.id)
            }
            if event.id == reminder.id && start == reminder.start { return nil }
            // If the chosen time has already passed for the new start, use the next closest one that hasn't.
            guard let minutes = available(for: start, now: now).last(where: { $0 <= reminder.minutes }) else {
                return .remove(eventID: reminder.id)
            }
            return .move(from: reminder.id, to: event.id, minutes: minutes)
        }
    }

    /// Google gives every event of a weekly series a new ID when the whole series changes time, day or is
    /// replaced, so a missing ID isn't always a cancelled event. Finds the event that took its place, if any.
    private static func replacement(for reminder: Saved, in events: [CalendarEvent],
                                    taken: Set<String>, now: Date) -> CalendarEvent? {
        let cal = Calendar.current
        func weeklySlot(_ date: Date) -> DateComponents { cal.dateComponents([.weekday, .hour, .minute], from: date) }
        let upcoming = events.compactMap { event in
            event.start.parsedDateTime.flatMap { $0 > now && !taken.contains(event.id) ? (event: event, start: $0) : nil }
        }
        // Google's IDs are "<series>_<original date and time>". A replaced series only keeps its title.
        let sameSeries = upcoming.filter { $0.event.id.contains("_") && series($0.event.id) == series(reminder.id) }
        let sameTitle = upcoming.filter { $0.event.summary == reminder.title }

        for group in [sameSeries, sameTitle] {
            guard let nearest = group.min(by: {
                abs($0.start.timeIntervalSince(reminder.start)) < abs($1.start.timeIntervalSince(reminder.start))
            }) else { continue }
            if cal.isDate(nearest.start, inSameDayAs: reminder.start) { return nearest.event }
            // Another day of the same week counts only if the old weekly time is gone;
            // if it is still on in other weeks, just this one date was cancelled.
            if abs(nearest.start.timeIntervalSince(reminder.start)) < 3.5 * 86400,
               !group.contains(where: { weeklySlot($0.start) == weeklySlot(reminder.start) }) { return nearest.event }
        }
        return nil
    }

    private static func series(_ id: String) -> Substring { id.prefix { $0 != "_" } }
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

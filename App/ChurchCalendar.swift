import SwiftUI
import Combine
import WidgetKit

// Creating an ISO8601DateFormatter is expensive, and the calendar parses hundreds of dates per
// render, so the formatters are created once and reused.
private let fractionalISOFormatter: ISO8601DateFormatter = {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return f
}()
private let plainISOFormatter = ISO8601DateFormatter()

private func parseEventDateTime(_ dateTime: String) -> Date? {
    fractionalISOFormatter.date(from: dateTime) ?? plainISOFormatter.date(from: dateTime)
}

// Mirrors WidgetEvent in the widget extension — must stay in sync
private struct WidgetEvent: Codable {
    let summary: String
    let dateString: String
    let location: String?
    let start: Date?
}

// MARK: - Main View

struct ChurchCalendar: View {
    @State private var selectedTab = 0
    @StateObject private var service = CalendarService()
    @State private var selectedEvent: CalendarEvent?
    @State private var currentMonth = Date()
    @AppStorage("appFontSize") var appFontSize: Double = 16
    @Environment(\.scenePhase) private var scenePhase

    init(initialEvent: CalendarEvent? = nil) {
        _selectedEvent = State(initialValue: initialEvent)
    }

    var body: some View {
        ScrollView {
            VStack {
                AddCalendarButton(appFontSize: appFontSize)

                if service.isOffline && !service.events.isEmpty {
                    SavedInformationLine(fontSize: appFontSize)
                }

                Picker("", selection: $selectedTab) {
                    Text("Calendar").tag(0)
                    Text("List").tag(1)
                }
                .pickerStyle(.segmented)

                if service.isOffline && service.events.isEmpty {
                    LoadFailedView(message: "The calendar couldn't be loaded.", fontSize: appFontSize) {
                        Task { await service.refresh() }
                    }
                    .padding(.top, 60)
                } else if selectedTab == 0 {
                    CalendarGridView(events: service.events)
                } else {
                    ListViewSection(
                        currentMonth: $currentMonth,
                        events: currentMonthEvents,
                        selectedEvent: $selectedEvent,
                        appFontSize: appFontSize
                    )
                }
            }
        }
        .padding(.horizontal)
        // Show cached events immediately, then keep re-checking Google Calendar while the screen is
        // open so new or edited events appear without an app update. The task is cancelled
        // automatically when the screen closes.
        .task {
            service.loadCache()
            while !Task.isCancelled {
                await service.refresh()
                try? await Task.sleep(for: .seconds(300))
            }
        }
        // Coming back from the background (or the lock screen) refreshes right away.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await service.refresh() } }
        }
        // Pull down to refresh by hand.
        .refreshable { await service.refresh() }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Church Calendar")
                    .font(.system(size: appFontSize, weight: .semibold))
            }
        }
        .sheet(item: $selectedEvent) { EventDetailView(event: $0) }
    }

    var currentMonthEvents: [CalendarEvent] {
        let calendar = Calendar.current

        return service.events.compactMap { event -> (CalendarEvent, Date)? in
            guard let dateTime = event.start.dateTime,
                  let date = parseEventDateTime(dateTime) else { return nil }
            return (event, date)
        }
        .filter { _, date in
            calendar.isDate(date, equalTo: currentMonth, toGranularity: .month) &&
            calendar.isDate(date, equalTo: currentMonth, toGranularity: .year)
        }
        .sorted { $0.1 < $1.1 }
        .map { $0.0 }
    }
}

// MARK: - Reusable Components

struct AddCalendarButton: View {
    let appFontSize: Double

    var body: some View {
        Button(action: addToGoogleCalendar) {
            HStack(spacing: 8) {
                Image(systemName: "calendar.badge.plus")
                    .font(.system(size: appFontSize, weight: .semibold))

                Text("Add Church Calendar to My Google Calendar")
                    .font(.system(size: appFontSize, weight: .semibold))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
            .foregroundColor(.white)
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color.blue))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.1), lineWidth: 1))
            .shadow(color: Color.black.opacity(0.2), radius: 6, x: 0, y: 3)
        }
        .padding(.horizontal)
    }
}

struct MonthHeaderView: View {
    let title: String
    let onPrev: () -> Void
    let onNext: () -> Void
    let fontSize: Double

    var body: some View {
        HStack {
            Button(action: onPrev) {
                Image(systemName: "chevron.left")
            }
            Spacer()
            Text(title)
                .font(.system(size: fontSize, weight: .semibold))
            Spacer()
            Button(action: onNext) {
                Image(systemName: "chevron.right")
            }
        }
        .padding(.horizontal)
    }
}

struct EventRowView: View {
    let event: CalendarEvent
    let appFontSize: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 6 * (appFontSize / 16)) {
            Text(event.summary ?? "No Title")
                .font(.system(size: 14 * (appFontSize / 16), weight: .semibold))
                .foregroundColor(.blue)

            Text(formatDate(event.start))
                .font(.system(size: 12 * (appFontSize / 16)))
                .foregroundColor(.gray)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10 * (appFontSize / 16))
        .background(Color(.systemGray6))
        .cornerRadius(10)
    }

    private func formatDate(_ eventDate: CalendarEvent.EventDate) -> String {
        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        isoFormatter.timeZone = TimeZone(secondsFromGMT: 0)

        if let dateTime = eventDate.dateTime,
           let date = isoFormatter.date(from: dateTime) ?? ISO8601DateFormatter().date(from: dateTime) {
            let display = DateFormatter()
            display.dateStyle = .medium
            display.timeStyle = .short
            display.timeZone = .current
            return display.string(from: date)
        }

        return eventDate.date ?? ""
    }
}

// MARK: - List Section

struct ListViewSection: View {
    @Binding var currentMonth: Date
    let events: [CalendarEvent]
    @Binding var selectedEvent: CalendarEvent?
    let appFontSize: Double

    var body: some View {
        VStack {
            MonthHeaderView(
                title: monthTitle(),
                onPrev: { changeMonth(by: -1) },
                onNext: { changeMonth(by: 1) },
                fontSize: appFontSize + 2
            )

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 10 * (appFontSize / 16)) {
                        ForEach(events) { event in
                            EventRowView(event: event, appFontSize: appFontSize)
                                .id(event.id)
                                .onTapGesture { selectedEvent = event }
                        }
                    }
                    .padding(.horizontal)
                }
                .onAppear { scrollToToday(proxy: proxy) }
                .onChange(of: currentMonth) { scrollToToday(proxy: proxy) }
            }
        }
    }

    private func changeMonth(by value: Int) {
        if let newDate = Calendar.current.date(byAdding: .month, value: value, to: currentMonth) {
            currentMonth = newDate
        }
    }

    private func monthTitle() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "LLLL yyyy"
        return formatter.string(from: currentMonth)
    }

    private func scrollToToday(proxy: ScrollViewProxy) {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let calendar = Calendar.current
        let today = Date()

        if let todayEvent = events.first(where: {
            guard let dateTime = $0.start.dateTime,
                  let date = formatter.date(from: dateTime) ?? ISO8601DateFormatter().date(from: dateTime) else { return false }
            return calendar.isDate(date, inSameDayAs: today)
        }) {
            DispatchQueue.main.async { proxy.scrollTo(todayEvent.id, anchor: .top) }
            return
        }

        if let upcoming = events.first(where: {
            guard let dateTime = $0.start.dateTime,
                  let date = formatter.date(from: dateTime) ?? ISO8601DateFormatter().date(from: dateTime) else { return false }
            return date > today
        }) {
            DispatchQueue.main.async { proxy.scrollTo(upcoming.id, anchor: .top) }
        }
    }
}

struct CalendarGridView: View {
    let events: [CalendarEvent]
    @State private var selectedEvent: CalendarEvent?
    @State private var currentMonth = Date()
    @AppStorage("appFontSize") private var appFontSize: Double = 16
    let columns = Array(repeating: GridItem(.flexible()), count: 7)

    private var fontScale: Double { appFontSize / 16 }

    var body: some View {
        let days = generateDaysInMonth()
        let leadingOffset = firstWeekdayOfMonth()
        let eventsByDay = groupedEvents()

        VStack {
            MonthHeaderView(
                title: monthTitle(),
                onPrev: { changeMonth(by: -1) },
                onNext: { changeMonth(by: 1) },
                fontSize: appFontSize
            )

            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(0..<7, id: \.self) { i in
                    Text(["S", "M", "T", "W", "T", "F", "S"][i])
                        .font(.system(size: 12 * (appFontSize / 16), weight: .semibold))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: columns, spacing: 10 * fontScale) {
                ForEach(0..<leadingOffset, id: \.self) { _ in
                    Color.clear.frame(minHeight: 60 * fontScale)
                }
                ForEach(days, id: \.self) { date in
                    CalendarDayCell(
                        date: date,
                        events: eventsByDay[Calendar.current.startOfDay(for: date)] ?? [],
                        fontSize: fontScale,
                        appFontSize: appFontSize,
                        onTap: { selectedEvent = $0 }
                    )
                }
            }
        }
        .sheet(item: $selectedEvent) { EventDetailView(event: $0) }
    }

    func firstWeekdayOfMonth() -> Int {
        let calendar = Calendar.current
        guard let firstOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: currentMonth)) else { return 0 }
        return calendar.component(.weekday, from: firstOfMonth) - 1
    }

    func generateDaysInMonth() -> [Date] {
        let calendar = Calendar.current
        guard let range = calendar.range(of: .day, in: .month, for: currentMonth),
              let firstOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: currentMonth)) else {
            return []
        }
        return range.compactMap { day in
            calendar.date(byAdding: .day, value: day - 1, to: firstOfMonth)
        }
    }

    /// Events for the displayed month only, keyed by day, so each render parses a month's worth
    /// of dates once instead of re-scanning every event for every day cell.
    func groupedEvents() -> [Date: [CalendarEvent]] {
        let calendar = Calendar.current
        var result: [Date: [CalendarEvent]] = [:]
        for event in events {
            guard let dateTime = event.start.dateTime,
                  let date = parseEventDateTime(dateTime),
                  calendar.isDate(date, equalTo: currentMonth, toGranularity: .month),
                  calendar.isDate(date, equalTo: currentMonth, toGranularity: .year) else { continue }
            result[calendar.startOfDay(for: date), default: []].append(event)
        }
        return result
    }

    func changeMonth(by value: Int) {
        if let newDate = Calendar.current.date(byAdding: .month, value: value, to: currentMonth) {
            currentMonth = newDate
        }
    }

    func monthTitle() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "LLLL yyyy"
        return formatter.string(from: currentMonth)
    }
}

struct CalendarDayCell: View {
    let date: Date
    let events: [CalendarEvent]
    let fontSize: Double
    let appFontSize: Double
    let onTap: (CalendarEvent) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 2 * fontSize) {
            ZStack {
                if Calendar.current.isDateInToday(date) {
                    Circle()
                        .fill(Color.blue)
                        .frame(width: 28 * fontSize, height: 28 * fontSize)
                }
                Text("\(Calendar.current.component(.day, from: date))")
                    .font(.system(size: 14 * fontSize, weight: .semibold))
                    .foregroundColor(Calendar.current.isDateInToday(date) ? .white : .primary)
            }

            ForEach(events, id: \.id) { event in
                Text(event.summary ?? "")
                    .font(.system(size: 10 * (appFontSize / 16)))
                    .lineLimit(1)
                    .foregroundColor(.blue)
                    .onTapGesture { onTap(event) }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 60 * fontSize, alignment: .topLeading)
        .background(Color(.systemGray6))
        .cornerRadius(8)
    }
}

func addToGoogleCalendar() {
    if let url = URL(string: "https://calendar.google.com/calendar/u/0/r?cid=admin@stjulittapearland.org") {
        UIApplication.shared.open(url)
    }
}

struct CalendarEvent: Identifiable, Codable {
    let rawID: String?
    // Stable fallback so a missing Google ID doesn't change on every access.
    var id: String { rawID ?? "\(start.dateTime ?? start.date ?? "")|\(summary ?? "")" }
    let summary: String?
    let description: String?
    let location: String?
    let start: EventDate
    let end: EventDate?

    enum CodingKeys: String, CodingKey {
        case rawID = "id"
        case summary, description, location, start, end
    }

    struct EventDate: Codable {
        let dateTime: String?
        let date: String?

        var parsedDateTime: Date? {
            guard let dateTime else { return nil }
            return parseEventDateTime(dateTime)
        }
    }
}

struct GoogleResponse: Decodable {
    let items: [CalendarEvent]
    let nextPageToken: String?
}

class CalendarService: ObservableObject {
    @Published var events: [CalendarEvent] = []
    @Published var isOffline = false

    private let calendarID = "admin@stjulittapearland.org"
    private let cacheKey = "cached_calendar_events"

    private var isLoading = false

    /// Loads the last saved events so the screen isn't empty while the network request runs.
    func loadCache() {
        guard events.isEmpty,
              let data = UserDefaults.standard.data(forKey: cacheKey),
              let cached = try? JSONDecoder().decode([CalendarEvent].self, from: data) else { return }
        events = cached
    }

    /// Kept for other screens (e.g. the home tile) that start a refresh without awaiting it.
    func fetchEvents() {
        loadCache()
        Task { await refresh() }
    }

    /// Fetches the latest events. Ignored if a fetch is already running.
    @MainActor
    func refresh() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        await loadAllEvents()
    }

    /// Google returns at most 250 events per page, ordered by start time from the oldest event.
    /// Without paging, a calendar with years of (recurring) history fills the first page with past
    /// events and nothing after it ever reaches the app. So we follow `nextPageToken` until done.
    private func loadAllEvents() async {
        let encodedCalendarID = calendarID.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? calendarID
        // Recurring events with no end date expand out to 2054 (thousands of rows), so cap how far ahead we look.
        let horizon = Calendar.current.date(byAdding: .year, value: 2, to: Date()) ?? Date()
        let timeMax = ISO8601DateFormatter().string(from: horizon)
        let baseEndpoint = "https://www.googleapis.com/calendar/v3/calendars/\(encodedCalendarID)/events?singleEvents=true&orderBy=startTime&maxResults=2500&fields=nextPageToken,items(id,summary,description,location,start,end)&timeMax=\(timeMax)"

        var all: [CalendarEvent] = []
        var pageToken: String?
        var isComplete = false
        let maxPages = 20 // safety cap against runaway pagination

        do {
            for _ in 0..<maxPages {
                var endpoint = baseEndpoint
                if let token = pageToken,
                   let encoded = token.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
                    endpoint += "&pageToken=\(encoded)"
                }
                let (data, response) = try await WorkerClient.post(["service": "calendar", "endpoint": endpoint])
                guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
                let page = try JSONDecoder().decode(GoogleResponse.self, from: data)
                all.append(contentsOf: page.items)
                // Show events as soon as the first page arrives instead of waiting for every page.
                let soFar = all
                await MainActor.run { self.events = soFar; self.isOffline = false }
                guard let next = page.nextPageToken, !next.isEmpty else {
                    isComplete = true
                    break
                }
                pageToken = next
            }
        } catch {
            // Closing the screen cancels the request; that isn't a failure to report.
            if Task.isCancelled { return }
            #if DEBUG
            print("Calendar fetch error:", error)
            #endif
            await MainActor.run { self.isOffline = true }
            return
        }

        await MainActor.run {
            self.events = all
            self.isOffline = false
            if let encoded = try? JSONEncoder().encode(all) {
                UserDefaults.standard.set(encoded, forKey: self.cacheKey)
            }
            self.saveNextEventToWidget(from: all)
        }
        if isComplete && !all.isEmpty { await EventReminder.reconcile(with: all) }
    }

    private func saveNextEventToWidget(from events: [CalendarEvent]) {
        let now = Date()
        let next = events
            .compactMap { event -> (CalendarEvent, Date)? in
                guard let dateTime = event.start.dateTime,
                      let date = parseEventDateTime(dateTime) else { return nil }
                return (event, date)
            }
            .filter { $0.1 > now }
            .min(by: { $0.1 < $1.1 })
            .map { $0.0 }

        guard let event = next else { return }

        let display = DateFormatter()
        display.dateStyle = .medium
        display.timeStyle = .short
        let start = event.start.parsedDateTime
        let dateString = start.map(display.string(from:)) ?? ""

        let widgetEvent = WidgetEvent(
            summary: event.summary ?? "Church Event",
            dateString: dateString,
            location: event.location,
            start: start
        )
        if let encoded = try? JSONEncoder().encode(widgetEvent) {
            UserDefaults(suiteName: "group.com.StJulittaPearland.app")?.set(encoded, forKey: "widget_next_event")
        }
        WidgetCenter.shared.reloadAllTimelines()
    }
}

struct EventDetailView: View {
    let event: CalendarEvent
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @AppStorage("appFontSize") var appFontSize: Double = 16
    @State private var reminderMinutes: Int?
    @State private var showReminderFailed = false

    var body: some View {
        VStack {
            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .font(.system(size: appFontSize, weight: .semibold))
            }
            .padding()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(event.summary ?? "No Title")
                        .font(.system(size: appFontSize, weight: .bold))

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Start: \(formatDate(event.start))")
                        if let end = event.end {
                            Text("End: \(formatDate(end))")
                        }
                    }
                    .font(.system(size: appFontSize, weight: .semibold))
                    .foregroundColor(.gray)

                    reminderMenu

                    if let location = event.location {
                        SectionBlock(title: "Location", text: location, size: appFontSize)
                    }

                    if let description = event.description {
                        SectionBlock(title: "Details", text: description, size: appFontSize)
                    }

                    Spacer()
                }
                .padding()
            }
        }
        .task {
            reminderMinutes = await EventReminder.saved().first { $0.id == event.id }?.minutes
        }
        .alert("Reminder Not Set", isPresented: $showReminderFailed) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Allow notifications for this app in Settings, then try again.")
        }
    }

    /// Hidden for all-day events and once it's too late for any reminder.
    @ViewBuilder
    private var reminderMenu: some View {
        let available = event.start.parsedDateTime.map { EventReminder.available(for: $0) } ?? []
        if !available.isEmpty || reminderMinutes != nil {
            Menu {
                ForEach(available, id: \.self) { minutes in
                    Button(EventReminder.label(for: minutes)) { setReminder(minutes) }
                }
                if reminderMinutes != nil {
                    Button("Remove Reminder", role: .destructive) {
                        EventReminder.cancel(eventID: event.id)
                        reminderMinutes = nil
                    }
                }
            } label: {
                Label(reminderMinutes.map { "Reminder: \(EventReminder.label(for: $0))" } ?? "Remind Me",
                      systemImage: reminderMinutes == nil ? "bell" : "bell.fill")
                    .font(.system(size: appFontSize, weight: .semibold))
            }
        }
    }

    private func setReminder(_ minutes: Int) {
        Task {
            if await EventReminder.schedule(event, minutes: minutes) {
                reminderMinutes = minutes
            } else {
                showReminderFailed = true
            }
        }
    }

    private func formatDate(_ eventDate: CalendarEvent.EventDate) -> String {
        if let dateTime = eventDate.dateTime, let date = parseEventDateTime(dateTime) {
            let display = DateFormatter()
            display.dateStyle = .full
            display.timeStyle = .short
            return display.string(from: date)
        }
        return eventDate.date ?? ""
    }
}

struct SectionBlock: View {
    let title: String
    let text: String
    let size: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: size, weight: .semibold))
            Text(text)
                .font(.system(size: size))
        }
    }
}

#Preview {
    ContentView()
}

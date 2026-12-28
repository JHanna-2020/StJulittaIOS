import WidgetKit
import SwiftUI

// Simple model shared via App Group UserDefaults — mirrors CalendarEvent fields needed for display
struct WidgetEvent: Codable {
    let summary: String
    let dateString: String
    let location: String?
    var start: Date? = nil  // missing in data cached by older versions
}

private let appGroupSuite = "group.com.StJulittaPearland.app"
private let widgetEventKey  = "widget_next_event"

// MARK: - Timeline

struct UpcomingEventEntry: TimelineEntry {
    let date: Date
    let event: WidgetEvent?
}

struct UpcomingEventProvider: TimelineProvider {
    func placeholder(in context: Context) -> UpcomingEventEntry {
        UpcomingEventEntry(
            date: .now,
            event: WidgetEvent(summary: "Divine Liturgy", dateString: "Sunday 8:00 AM", location: "St. Julitta Church")
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (UpcomingEventEntry) -> Void) {
        completion(loadCachedEntry())
    }

    /// The widget fetches the calendar itself, so it stays current even if the app is never opened.
    /// The timeline has one entry per upcoming event, so the widget moves on to the next event by
    /// itself as each one starts. It also asks iOS to reload in 30 minutes to pick up calendar edits.
    func getTimeline(in context: Context, completion: @escaping (Timeline<UpcomingEventEntry>) -> Void) {
        Task {
            let refresh = Date().addingTimeInterval(30 * 60)
            guard let upcoming = await fetchUpcoming() else {
                completion(Timeline(entries: [loadCachedEntry()], policy: .after(refresh)))
                return
            }
            guard !upcoming.isEmpty else {
                completion(Timeline(entries: [UpcomingEventEntry(date: .now, event: nil)], policy: .after(refresh)))
                return
            }

            // Cache the next event for snapshots / offline use.
            if let first = upcoming.first, let data = try? JSONEncoder().encode(widgetEvent(from: first)) {
                UserDefaults(suiteName: appGroupSuite)?.set(data, forKey: widgetEventKey)
            }

            // Entry i is shown from the moment event i-1 begins until event i begins.
            var entries = [UpcomingEventEntry(date: .now, event: widgetEvent(from: upcoming[0]))]
            for index in 1..<max(upcoming.count, 1) {
                entries.append(UpcomingEventEntry(date: upcoming[index - 1].start, event: widgetEvent(from: upcoming[index])))
            }
            // After the last fetched event starts, show the empty state until the next reload.
            if let last = upcoming.last {
                entries.append(UpcomingEventEntry(date: last.start, event: nil))
            }
            completion(Timeline(entries: entries, policy: .after(refresh)))
        }
    }

    private struct RemoteEvent {
        let summary: String
        let location: String?
        let start: Date
    }

    private struct WorkerResponse: Decodable {
        struct Item: Decodable { let summary: String; let location: String?; let start: String }
        let events: [Item]
    }

    private func fetchUpcoming() async -> [RemoteEvent]? {
        guard let url = URL(string: "https://api.media-d35.workers.dev/") else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: ["service": "widgetEvents"])

        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let decoded = try? JSONDecoder().decode(WorkerResponse.self, from: data) else { return nil }

        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let plain = ISO8601DateFormatter()
        let now = Date()
        return decoded.events.compactMap { item in
            guard let date = fractional.date(from: item.start) ?? plain.date(from: item.start),
                  date > now else { return nil }
            return RemoteEvent(summary: item.summary, location: item.location, start: date)
        }
        .sorted { $0.start < $1.start }
    }

    private func widgetEvent(from event: RemoteEvent) -> WidgetEvent {
        let display = DateFormatter()
        display.dateStyle = .medium
        display.timeStyle = .short
        return WidgetEvent(summary: event.summary, dateString: display.string(from: event.start), location: event.location, start: event.start)
    }

    private func loadCachedEntry() -> UpcomingEventEntry {
        var event: WidgetEvent?
        if let data = UserDefaults(suiteName: appGroupSuite)?.data(forKey: widgetEventKey),
           let decoded = try? JSONDecoder().decode(WidgetEvent.self, from: data),
           decoded.start.map({ $0 > .now }) ?? true { // don't show an event that has already started as upcoming
            event = decoded
        }
        return UpcomingEventEntry(date: .now, event: event)
    }
}

// MARK: - Views

struct UpcomingEventWidgetView: View {
    let entry: UpcomingEventEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let event = entry.event {
            VStack(alignment: .leading, spacing: 5) {
                Label("UPCOMING", systemImage: "calendar")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(.accentColor)

                Text(event.summary)
                    .font(.system(size: family == .systemSmall ? 13 : 15, weight: .bold))
                    .lineLimit(family == .systemSmall ? 3 : 2)
                    .fixedSize(horizontal: false, vertical: true)

                Text(event.dateString)
                    .font(.caption)
                    .foregroundColor(.secondary)

                if family != .systemSmall, let location = event.location, !location.isEmpty {
                    Label(location, systemImage: "mappin.circle.fill")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            VStack(spacing: 8) {
                Image(systemName: "calendar.badge.clock")
                    .font(.title2)
                    .foregroundColor(.secondary)
                Text("No upcoming events")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

// MARK: - Widget

struct StJulittaWidget: Widget {
    let kind = "StJulittaUpcomingEvent"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: UpcomingEventProvider()) { entry in
            UpcomingEventWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Upcoming Event")
        .description("Shows the next upcoming event at St. Julitta Church.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

#Preview(as: .systemSmall) {
    StJulittaWidget()
} timeline: {
    UpcomingEventEntry(date: .now, event: WidgetEvent(summary: "Divine Liturgy", dateString: "Sunday, May 18 · 8:00 AM", location: "St. Julitta Church"))
    UpcomingEventEntry(date: .now, event: nil)
}

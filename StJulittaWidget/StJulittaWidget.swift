import WidgetKit
import SwiftUI

// Simple model shared via App Group UserDefaults — mirrors CalendarEvent fields needed for display
struct WidgetEvent: Codable {
    let summary: String
    let dateString: String
    let location: String?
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
        completion(loadEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<UpcomingEventEntry>) -> Void) {
        let entry = loadEntry()
        let refresh = Calendar.current.date(byAdding: .hour, value: 1, to: .now) ?? .now
        completion(Timeline(entries: [entry], policy: .after(refresh)))
    }

    private func loadEntry() -> UpcomingEventEntry {
        var event: WidgetEvent?
        if let data = UserDefaults(suiteName: appGroupSuite)?.data(forKey: widgetEventKey),
           let decoded = try? JSONDecoder().decode(WidgetEvent.self, from: data) {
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

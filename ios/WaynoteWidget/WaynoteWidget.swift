import SwiftUI
import WidgetKit

struct WaynoteWidgetEntry: TimelineEntry {
    let date: Date
    let areaName: String
    let subtitle: String
    let offline: Bool
}

struct WaynoteWidgetProvider: TimelineProvider {
    private let groupID = "group.com.waynote.app"
    private let key = "waynote_widget_snapshot"

    func placeholder(in context: Context) -> WaynoteWidgetEntry {
        WaynoteWidgetEntry(date: .now, areaName: "Saadiyat Island", subtitle: "Louvre Abu Dhabi dome", offline: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (WaynoteWidgetEntry) -> Void) {
        completion(loadEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WaynoteWidgetEntry>) -> Void) {
        let entry = loadEntry()
        completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(3600))))
    }

    private func loadEntry() -> WaynoteWidgetEntry {
        guard let defaults = UserDefaults(suiteName: groupID),
              let data = defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode(WaynoteWidgetSnapshot.self, from: data) else {
            return WaynoteWidgetEntry(date: .now, areaName: "Waynote", subtitle: "Quiet local guide", offline: false)
        }
        return WaynoteWidgetEntry(date: .now, areaName: decoded.areaName, subtitle: decoded.subtitle, offline: decoded.offline)
    }
}

struct WaynoteWidgetView: View {
    var entry: WaynoteWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(entry.offline ? "Waynote · Offline" : "Waynote")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Spacer()
            Text(entry.areaName)
                .font(.headline.weight(.bold))
                .lineLimit(1)
            Text(entry.subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(14)
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

@main
struct WaynoteWidget: Widget {
    let kind: String = "WaynoteWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: WaynoteWidgetProvider()) { entry in
            WaynoteWidgetView(entry: entry)
        }
        .configurationDisplayName("Waynote Current Area")
        .description("Quick access to where you are right now.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

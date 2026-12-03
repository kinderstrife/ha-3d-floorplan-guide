import SwiftUI
import WidgetKit

struct Entry: TimelineEntry { var date: Date; var snap: Snapshot }
struct Provider: TimelineProvider {
    func placeholder(in c: Context) -> Entry { Entry(date: .now, snap: .sample) }
    func getSnapshot(in c: Context, completion: @escaping (Entry) -> Void) {
        if c.isPreview { return completion(Entry(date: .now, snap: .sample)) }
        Task { completion(Entry(date: .now, snap: await HA.load())) }
    }
    func getTimeline(in c: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        Task { completion(Timeline(entries: [Entry(date: .now, snap: await HA.load())], policy: .after(.now + 15 * 60))) }
    }
}
struct EntryView: View {
    @Environment(\.widgetFamily) var family
    @Environment(\.widgetRenderingMode) var mode
    var e: Entry
    var body: some View {
        #if os(iOS)
        let wall = family == .systemMedium ? picture("wall_medium") : nil
        #else
        let wall: Image? = nil
        #endif
        HomeWidgetView(s: e.snap, size: family == .systemSmall ? .small : family == .systemMedium ? .medium : .large, clear: wall != nil && mode == .fullColor)
            .containerBackground(for: .widget) { if wall != nil { FakeGlass(wall: wall) } else { Rectangle().fill(backdrop) } }   // in Clear/Tinted the system replaces this with glass
            .widgetURL(URL(string: "hafloorplan://open"))
    }
}
@main struct FloorplanWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Floorplan", provider: Provider()) { EntryView(e: $0) }
            .configurationDisplayName(Config.shared.name).description("The floorplan, bedroom and upcoming events.")
            .containerBackgroundRemovable(true)
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

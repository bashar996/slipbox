import AppIntents
import SwiftUI
import WidgetKit
import SlipboxCore
import SlipboxShared

/// Slipbox's widgets and controls. The capture ones open the app on a quick slip; the inbox one reads
/// the counts the app writes to the App Group. Without the App Group they still open the app, and the
/// inbox widget shows "Inbox" with no count.
@main
struct SlipboxWidgets: WidgetBundle {
    var body: some Widget {
        NewSlipWidget()
        DictateSlipWidget()
        InboxCountWidget()
        RevisitWidget()
        OldestNoteWidget()
        NewSlipControl()
        DictateSlipControl()
    }
}

// MARK: Timeline

struct SnapshotEntry: TimelineEntry {
    let date: Date
    /// Nil when the App Group can't be read.
    let snapshot: WidgetSnapshot?
}

struct SnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry {
        SnapshotEntry(date: .now, snapshot: WidgetSnapshot(inbox: 7, stale: 2, revisit: [], written: 0))
    }
    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : SnapshotEntry(date: .now, snapshot: SharedContainer.readSnapshot()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        // The app asks for a reload whenever the counts change; an hourly refresh catches slips going stale.
        let entry = SnapshotEntry(date: .now, snapshot: SharedContainer.readSnapshot())
        completion(Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(3600))))
    }
}

struct EmptyProvider: TimelineProvider {
    struct Entry: TimelineEntry { let date: Date }
    func placeholder(in context: Context) -> Entry { Entry(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(Entry(date: .now)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        completion(Timeline(entries: [Entry(date: .now)], policy: .never))
    }
}

// MARK: Lock Screen: New slip and Dictate

struct NewSlipWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "app.slipbox.new-slip", provider: EmptyProvider()) { _ in
            CircleGlyph(symbol: "square.and.pencil")
                .widgetURL(AppLink.capture(listen: false, from: .lockScreen))
                .accessibilityLabel(Text("New slip"))
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("New slip")
        .description("Opens Slipbox on a new slip.")
        .supportedFamilies([.accessoryCircular])
    }
}

struct DictateSlipWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "app.slipbox.dictate-slip", provider: EmptyProvider()) { _ in
            CircleGlyph(symbol: "mic")
                .widgetURL(AppLink.capture(listen: true, from: .lockScreen))
                .accessibilityLabel(Text("Dictate a slip"))
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Dictate a slip")
        .description("Opens Slipbox on a new slip that is already listening.")
        .supportedFamilies([.accessoryCircular])
    }
}

private struct CircleGlyph: View {
    let symbol: String
    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            Image(systemName: symbol).font(.system(size: 22, weight: .medium))
        }
    }
}

// MARK: Lock Screen and Home Screen: the inbox

struct InboxCountWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "app.slipbox.inbox", provider: SnapshotProvider()) { entry in
            InboxCountView(snapshot: entry.snapshot)
                .widgetURL(AppLink.inbox)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Inbox")
        .description("How many slips are waiting, and how many are going stale.")
        .supportedFamilies([.accessoryRectangular, .accessoryCircular, .systemSmall])
    }
}

struct InboxCountView: View {
    let snapshot: WidgetSnapshot?
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Text(snapshot.map { "\($0.inbox)" } ?? "–").font(.system(size: 20, weight: .semibold, design: .rounded))
                    Text("slips").font(.system(size: 10, weight: .medium))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
        default:
            VStack(alignment: .leading, spacing: 2) {
                Label("Inbox", systemImage: "tray").font(.headline).widgetAccentable()
                if let s = snapshot {
                    Text("\(s.inbox) slips waiting").font(.body)
                    if s.stale > 0 { Text("\(s.stale) going stale").font(.caption) }
                } else {
                    Text("Open Slipbox to see your inbox").font(.caption)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }

    private var label: Text {
        guard let s = snapshot else { return Text("Inbox") }
        return s.stale > 0 ? Text("Inbox, \(s.inbox) slips waiting, \(s.stale) going stale") : Text("Inbox, \(s.inbox) slips waiting")
    }
}

// MARK: Control Center (and the Action button)

struct NewSlipControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "app.slipbox.control.new-slip") {
            ControlWidgetButton(action: QuickSlipIntent(source: .controlCenter, listen: false)) {
                Label("New slip", systemImage: "square.and.pencil")
            }
        }
        .displayName("New slip")
        .description("Opens Slipbox on a new slip.")
    }
}

struct DictateSlipControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "app.slipbox.control.dictate-slip") {
            ControlWidgetButton(action: QuickSlipIntent(source: .actionButton, listen: true)) {
                Label("Dictate a slip", systemImage: "mic")
            }
        }
        .displayName("Dictate a slip")
        .description("Opens Slipbox on a slip that is already listening. Good on the Action button.")
    }
}

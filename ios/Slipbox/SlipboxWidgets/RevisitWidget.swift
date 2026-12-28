import AppIntents
import SwiftUI
import WidgetKit
import SlipboxCore
import SlipboxShared

// Build list item 9: one forgotten note a day on the Home Screen, and the oldest untouched note on the
// Lock Screen. The notes come from the snapshot the app writes to the App Group (the longest untouched
// notes with something written). Without the App Group (the free account may refuse it) there is no
// snapshot: the widget says "Pick a note to revisit" and opens Review's "Haven't seen these in a while".

// MARK: Timeline

struct RevisitEntry: TimelineEntry {
    let date: Date
    /// Nil when the App Group can't be read or there is nothing to revisit.
    let card: WidgetSnapshot.NoteCard?
    /// The oldest untouched note, for the Lock Screen.
    let oldest: WidgetSnapshot.NoteCard?

    var days: Int? { card.map { $0.daysUntouched(now: date.millis) } }
    var oldestDays: Int? { oldest.map { $0.daysUntouched(now: date.millis) } }
}

struct RevisitProvider: TimelineProvider {
    func placeholder(in context: Context) -> RevisitEntry {
        let card = WidgetSnapshot.NoteCard(id: "3b", title: String(localized: "In open critique, the loudest framing wins"),
                                           body: "", links: 2, touched: Date.now.millis - 41 * 86_400_000)
        return RevisitEntry(date: .now, card: card, oldest: card)
    }

    func getSnapshot(in context: Context, completion: @escaping (RevisitEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : entry(at: .now, snapshot: SharedContainer.readSnapshot()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<RevisitEntry>) -> Void) {
        // Today's note now and tomorrow's at midnight; the app asks for a reload when the box changes.
        let snapshot = SharedContainer.readSnapshot()
        let midnight = Calendar.current.startOfDay(for: .now.addingTimeInterval(86_400))
        completion(Timeline(entries: [entry(at: .now, snapshot: snapshot), entry(at: midnight, snapshot: snapshot)], policy: .atEnd))
    }

    private func entry(at date: Date, snapshot: WidgetSnapshot?) -> RevisitEntry {
        RevisitEntry(date: date,
                     card: snapshot?.revisitCard(day: WidgetSnapshot.day(date), skip: RevisitSkip.count),
                     oldest: snapshot?.revisit.first)
    }
}

/// How many times "Another" was tapped. Kept with the App Group when there is one.
enum RevisitSkip {
    private static let key = "revisit.skip"
    private static var defaults: UserDefaults { UserDefaults(suiteName: SharedContainer.appGroup) ?? .standard }
    static var count: Int { defaults.integer(forKey: key) }
    static func next() { defaults.set(count + 1, forKey: key) }
}

/// "Another": shows the next note in the list. Runs in the widget, without opening the app.
struct AnotherRevisitIntent: AppIntent {
    static let title: LocalizedStringResource = "Another note to revisit"
    static let description = IntentDescription("Shows a different note in the Revisit widget.")
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult {
        RevisitSkip.next()
        return .result()
    }
}

// MARK: Home Screen

struct RevisitWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "app.slipbox.revisit", provider: RevisitProvider()) { entry in
            RevisitView(entry: entry)
        }
        .configurationDisplayName("Revisit")
        .description("One note you haven't touched in a while, a different one each day.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct RevisitView: View {
    let entry: RevisitEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if let card = entry.card {
                if family == .systemMedium { medium(card) } else { small(card) }
            } else {
                fallback
            }
        }
        .containerBackground(for: .widget) { entry.card != nil && family == .systemSmall ? WidgetPaper.gold : WidgetPaper.paper }
    }

    private func medium(_ card: WidgetSnapshot.NoteCard) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Worth another look").kicker()
                Spacer(minLength: 8)
                if let days = entry.days, days > 0 {
                    Text("untouched \(days) days")
                        .font(.caption2.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                IDChip(id: card.id)
                CardTitle(card: card, size: 19, lines: 2)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(cardLabel(card))
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                Link(destination: AppLink.note(card.id, link: true)) {
                    WidgetAction(title: "Link it", symbol: "link")
                }
                .accessibilityLabel(Text("Link \(card.id) to another note"))
                Button(intent: AnotherRevisitIntent()) {
                    WidgetAction(title: "Another", symbol: "arrow.counterclockwise")
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Show another note"))
            }
        }
        .widgetURL(AppLink.note(card.id))
    }

    private func small(_ card: WidgetSnapshot.NoteCard) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Revisit").kicker()
            Text(verbatim: card.id).font(.caption.monospacedDigit().weight(.semibold))
            CardTitle(card: card, size: 17, lines: 4)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(cardLabel(card))
        .widgetURL(AppLink.note(card.id))
    }

    private var fallback: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Revisit").kicker()
            Text("Pick a note to revisit")
                .font(.system(size: family == .systemMedium ? 21 : 18, weight: .medium, design: .serif))
            Spacer(minLength: 0)
            Label("Opens Slipbox", systemImage: "arrow.right")
                .font(.footnote.weight(.semibold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .widgetURL(AppLink.revisit)
    }

    private func cardLabel(_ card: WidgetSnapshot.NoteCard) -> Text {
        let title = card.title.isEmpty ? String(localized: "Untitled") : card.title
        guard let days = entry.days, days > 0 else { return Text("Revisit \(card.id), \(title)") }
        return Text("Revisit \(card.id), \(title)") + Text(verbatim: ", ") + Text("untouched \(days) days")
    }
}

// MARK: Lock Screen

struct OldestNoteWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "app.slipbox.oldest-note", provider: RevisitProvider()) { entry in
            OldestNoteView(entry: entry)
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Oldest untouched note")
        .description("How long your oldest note has gone untouched. Opens it.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular])
    }
}

struct OldestNoteView: View {
    let entry: RevisitEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if family == .accessoryCircular {
                ZStack {
                    AccessoryWidgetBackground()
                    if let days = entry.oldestDays {
                        Text(Self.daysBadge(days))
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.7)
                            .padding(.horizontal, 4)
                    } else {
                        Image(systemName: "arrow.counterclockwise").font(.system(size: 20, weight: .medium))
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 1) {
                    if let card = entry.oldest, let days = entry.oldestDays {
                        Text("Untouched \(days) days").font(.caption.weight(.semibold)).widgetAccentable()
                        Text(verbatim: "\(card.id)  \(card.title)").font(.body).lineLimit(2)
                    } else {
                        Text("Revisit").font(.headline).widgetAccentable()
                        Text("Pick a note to revisit").font(.caption)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .widgetURL(entry.oldest.map { AppLink.note($0.id) } ?? AppLink.revisit)
    }

    /// "41 days" with the number large over a small unit, from one plural string so every language's
    /// grammar holds.
    static func daysBadge(_ days: Int) -> AttributedString {
        var text = AttributedString(localized: "\(days) days")
        text.font = .system(size: 9, weight: .semibold)
        if let range = text.range(of: days.formatted()) {
            text[range].font = .system(size: 20, weight: .medium, design: .serif)
        }
        return text
    }

    private var label: Text {
        guard let card = entry.oldest, let days = entry.oldestDays else { return Text("Pick a note to revisit") }
        let title = card.title.isEmpty ? String(localized: "Untitled") : card.title
        return Text("Oldest untouched note, \(card.id), \(title)") + Text(verbatim: ", ") + Text("untouched \(days) days")
    }
}

// MARK: Pieces

/// The app's paper colours, in light and dark (the widget can't see the app's tokens).
/// Dark follows Lamplight: the panel, the raised card instead of olive, and the one accent.
enum WidgetPaper {
    static let paper = Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(rgb: 0x1C1A17) : UIColor(rgb: 0xF3EFE6) })
    static let gold = Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(rgb: 0x24201C) : UIColor(rgb: 0xF2E3A6) })
    static let accent = Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(rgb: 0xE8795C) : UIColor(rgb: 0x8C2B17) })
}

private extension UIColor {
    convenience init(rgb: Int) {
        self.init(red: CGFloat((rgb >> 16) & 0xFF) / 255, green: CGFloat((rgb >> 8) & 0xFF) / 255,
                  blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
    }
}

@MainActor private extension Text {
    /// The small capitals over a card ("Worth another look", "Revisit").
    func kicker() -> some View {
        self.font(.caption2.weight(.bold)).tracking(0.8).textCase(.uppercase)
            .foregroundStyle(WidgetPaper.accent).widgetAccentable()
    }
}

private struct IDChip: View {
    let id: String
    var body: some View {
        Text(verbatim: id)
            .font(.caption.monospacedDigit().weight(.semibold))
            .padding(.horizontal, 6).padding(.vertical, 2)
            .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(.primary.opacity(0.25)) }
    }
}

private struct CardTitle: View {
    let card: WidgetSnapshot.NoteCard
    let size: CGFloat
    let lines: Int
    var body: some View {
        Group {
            if card.title.isEmpty { Text(verbatim: card.body) } else { Text(verbatim: card.title) }
        }
        .font(.system(size: size, weight: .medium, design: .serif))
        .lineLimit(lines)
        .minimumScaleFactor(0.85)
    }
}

private struct WidgetAction: View {
    let title: LocalizedStringKey
    let symbol: String
    var body: some View {
        Label(title, systemImage: symbol)
            .font(.footnote.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 36)
            .background(.primary.opacity(0.07), in: .rect(cornerRadius: 12))
    }
}

extension Date {
    var millis: Millis { Millis(timeIntervalSince1970 * 1000) }
}

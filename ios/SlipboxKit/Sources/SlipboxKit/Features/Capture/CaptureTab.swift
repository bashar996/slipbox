import SwiftUI
import SlipboxCore

/// The Capture tab (handover sections 6 and 7, Capture): page B is the slip pad with Speak and Save,
/// page A the inbox status, the three most recent slips and "Jump back in".
///
/// Compact width shows B on top and A beneath it on one scrolling page. Regular width uses the two
/// pages; in tabletop page B (the field) stands on the upper half and the buttons move to page A on
/// the lower half, under the thumbs.
struct CaptureTab: View {
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.posture) private var posture
    @Environment(\.scenePhase) private var scenePhase
    @State private var dictation = Dictation()
    @State private var saved = 0
    @FocusState private var fieldFocused: Bool

    var body: some View {
        NavigationStack {
            Group {
                if posture.isRegular {
                    TwoPage {
                        ScrollView { context.padding(.horizontal, 16).padding(.vertical, 18) }
                            .scrollDismissesKeyboard(.interactively)
                    } pageB: {
                        pad.padding(.horizontal, 24).padding(.vertical, 22)
                    }
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 22) {
                            pad
                            context
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 18)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .page(.b)
                }
            }
            .screenBackdrop()
            .toolbar { SearchToolbarItem() }
        }
        .barInk()
        .sensoryFeedback(.impact(weight: .light), trigger: saved)
        .onChange(of: app.tab) { _, tab in
            if tab == .capture {
                // Selecting the tab opens the keyboard; launching the app does not.
                Task {
                    try? await Task.sleep(for: .milliseconds(250))
                    if app.tab == .capture { fieldFocused = true }
                }
            } else {
                dictation.stop()
                fieldFocused = false
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { dictation.stop() }
        }
    }

    // MARK: Page B: the pad

    private var pad: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text(greeting)
                    .typeStyle(.sectionLabel)
                    .foregroundStyle(.token(.muted))
                Spacer(minLength: 12)
                SaveStatus(state: store.saveState)
            }
            ViewTitle("What just occurred to you?")
            CaptureField(text: Bindable(app).captureText, focused: $fieldFocused,
                         style: posture == .tabletop ? .captureFieldTabletop : .captureField,
                         minHeight: posture == .tabletop ? 150 : posture.isRegular ? 220 : 170,
                         fills: posture.isRegular)
            if posture != .tabletop { buttons(height: 52) }
            if let problem = dictation.problem { DictationProblem(problem: problem) }
        }
        .frame(maxHeight: posture.isRegular ? .infinity : nil, alignment: .top)
    }

    private var greeting: LocalizedStringResource {
        let hour = Calendar.current.component(.hour, from: Date(timeIntervalSince1970: Double(store.now) / 1000))
        return hour < 12 ? "Good morning" : hour < 18 ? "Good afternoon" : "Good evening"
    }

    private func buttons(height: CGFloat) -> some View {
        WeightedRow(weights: [1, 1.3], spacing: 10) {
            SpeakButton(listening: dictation.isListening, height: height) {
                let app = app
                dictation.toggle(appendingTo: app.captureText) { app.captureText = $0 }
            }
            Button(action: save) {
                Text("Save to inbox")
                    .frame(maxWidth: .infinity, minHeight: height)
            }
            .buttonStyle(.slipboxPrimary)
            .disabled(app.captureText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .keyboardShortcut(app.tab == .capture ? KeyboardShortcut(.return, modifiers: .command) : nil)
        }
    }

    /// Saves the slip, clears the field and keeps the focus there for the next thought.
    private func save() {
        let dictated = dictation.contributed
        dictation.slipSaved()
        guard store.capture(app.captureText, dictated: dictated) else { return }
        app.captureText = ""
        saved += 1
        fieldFocused = true
    }

    // MARK: Page A: context

    private var context: some View {
        VStack(alignment: .leading, spacing: 12) {
            if posture == .tabletop { buttons(height: 56) }
            InboxStatusRow(count: store.box.fleeting.count) {
                if let first = store.box.fleeting.first { app.process(first.id) } else { app.tab = .inbox }
            }
            RecentSlips(slips: Array(store.box.fleeting.prefix(3)), now: store.now)
            if let last = store.liveNotes.max(by: { $0.visited < $1.visited }) {
                JumpBackIn(note: last) { app.open(last.id, in: store) }
            }
        }
    }
}

// MARK: Pieces

/// Lays its subviews out in one row, sharing the width by weight (Speak 1, Save 1.3, as the prototype).
private struct WeightedRow: Layout {
    let weights: [CGFloat]
    let spacing: CGFloat

    private func widths(_ total: CGFloat, count: Int) -> [CGFloat] {
        let w = (0..<count).map { $0 < weights.count ? weights[$0] : 1 }
        let free = max(0, total - spacing * CGFloat(max(0, count - 1)))
        let sum = w.reduce(0, +)
        return w.map { free * $0 / sum }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let total = proposal.width ?? 320
        let ws = widths(total, count: subviews.count)
        let height = zip(subviews, ws).map { $0.sizeThatFits(ProposedViewSize(width: $1, height: nil)).height }.max() ?? 0
        return CGSize(width: total, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        for (subview, width) in zip(subviews, widths(bounds.width, count: subviews.count)) {
            subview.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: width, height: bounds.height))
            x += width + spacing
        }
    }
}

/// "Saved on this device", or "Saving…" while a write is pending (handover section 10).
private struct SaveStatus: View {
    let state: BoxStore.SaveState

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(.token(state == .saved ? .green : state == .saving ? .faint : .accent))
                .frame(width: 7, height: 7)
                .accessibilityHidden(true)
            Group {
                switch state {
                case .saved: Text("Saved on this device")
                case .saving: Text("Saving…")
                case .failed: Text("Couldn't save")
                }
            }
            .typeStyle(.supporting)
            .foregroundStyle(.token(.ink4))
        }
        .accessibilityElement(children: .combine)
    }
}

/// The large serif field on a yellow slip.
struct CaptureField: View {
    @Binding var text: String
    var focused: FocusState<Bool>.Binding
    let style: TypeStyle
    let minHeight: CGFloat
    let fills: Bool

    var body: some View {
        TextEditor(text: $text)
            .focused(focused)
            .typeStyle(style)
            .foregroundStyle(.token(.ink))
            .scrollContentBackground(.hidden)
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .environment(\.layoutDirection, FieldDirection.of(text))
            .overlay(alignment: .topLeading) {
                if text.isEmpty {
                    Text("Don't polish it. Just catch it.")
                        .typeStyle(style)
                        .foregroundStyle(.token(.muted))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 16)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: minHeight, maxHeight: fills ? .infinity : nil)
            .background(.token(.slip), in: .rect(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(.token(.accent), lineWidth: 2)
                    .opacity(focused.wrappedValue ? 1 : 0)
            }
            .shadow(color: .black.opacity(0.06), radius: 6, y: 3)
            .accessibilityLabel(Text("What just occurred to you?"))
    }
}

/// The direction of a field holding the user's own writing: from its content, and with no letters yet,
/// the interface's.
enum FieldDirection {
    static func of(_ text: String) -> LayoutDirection {
        guard text.contains(where: \.isLetter) else {
            return Locale.current.language.characterDirection == .rightToLeft ? .rightToLeft : .leftToRight
        }
        return text.isRightToLeft ? .rightToLeft : .leftToRight
    }
}

/// "Speak", or "Listening… tap to stop" in accent with a pulsing dot (a steady dot under Reduce Motion).
struct SpeakButton: View {
    let listening: Bool
    let height: CGFloat
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Circle()
                    .frame(width: 9, height: 9)
                    .opacity(listening && pulse && !reduceMotion ? 0.35 : 1)
                    .accessibilityHidden(true)
                if listening { Text("Listening… tap to stop") } else { Text("Speak") }
            }
            .typeStyle(.controlStrong)
            .foregroundStyle(.token(listening ? .surface : .ink))
            .lineLimit(2)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: height)
            .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(listening ? .token(.accent) : .token(.surface).opacity(0.7))
                    .strokeBorder(.token(.ink).opacity(listening ? 0 : 0.14), lineWidth: 1)
            }
            .contentShape(.rect(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(listening ? .isSelected : [])
        .onChange(of: listening, initial: true) { _, on in
            guard on, !reduceMotion else { pulse = false; return }
            withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { pulse = true }
        }
    }
}

/// One line under the field when dictation can't run, with a way to Settings.
struct DictationProblem: View {
    let problem: Dictation.Problem
    @Environment(\.openURL) private var openURL

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Group {
                switch problem {
                case .denied: Text("Dictation needs the microphone and speech recognition. Allow them in Settings, or type instead.")
                case .unavailable: Text("Dictation isn't available for this language on this device. Type it instead.")
                }
            }
            .typeStyle(.supporting)
            .foregroundStyle(.token(.ink4))
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .typeStyle(.controlStrong)
            .foregroundStyle(.token(.accent))
            .frame(minHeight: 44)
        }
    }
}

/// "7 slips waiting" with "Process ›".
private struct InboxStatusRow: View {
    let count: Int
    let process: () -> Void

    var body: some View {
        Button(action: process) {
            HStack(spacing: 12) {
                Group {
                    if count > 0 { Text("\(count) slips waiting") } else { Text("Inbox is clear") }
                }
                .typeStyle(.controlStrong)
                .foregroundStyle(.token(.ink))
                Spacer(minLength: 8)
                Text("Process ›")
                    .typeStyle(.controlStrong)
                    .foregroundStyle(.token(.accent))
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(.token(.surface).opacity(0.6))
                    .strokeBorder(.cardEdge(light: .token(.surface).opacity(0.8)), lineWidth: 1)
            }
            .contentShape(.rect(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }
}

/// The three most recent slips with their age.
private struct RecentSlips: View {
    let slips: [Fleeting]
    let now: Millis

    var body: some View {
        if !slips.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SectionLabel("Recent slips")
                    .padding(.bottom, 4)
                ForEach(slips) { slip in
                    HStack(alignment: .firstTextBaseline, spacing: 14) {
                        Text(verbatim: slip.text)
                            .typeStyle(.recentSlip)
                            .foregroundStyle(.token(.ink))
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(ago(slip.ts, now: now).localized)
                            .typeStyle(.listID)
                            .foregroundStyle(.token(.ink4))
                            .fixedSize()
                    }
                    .padding(.vertical, 9)
                    .overlay(alignment: .bottom) { Rectangle().fill(.token(.ink).opacity(0.07)).frame(height: 1) }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, 4)
            .padding(.top, 4)
        }
    }
}

/// "Jump back in" with the last opened note.
private struct JumpBackIn: View {
    let note: Note
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 4) {
                SectionLabel("Jump back in")
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    IDText(note.id, style: .listID, color: .accent)
                    UserText(text: trunc(note.title, 60), style: .jumpTitle)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(.cardEdge(light: .token(.ink).opacity(0.1)), lineWidth: 1)
            }
            .contentShape(.rect(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

private extension TypeStyle {
    /// A recent slip on the context page: Newsreader 15.
    static let recentSlip = TypeStyle(family: .serif, weight: 400, size: 15, lineHeight: 20, textStyle: .subheadline)
    /// The note title under "Jump back in": Newsreader Medium 16.
    static let jumpTitle = TypeStyle(family: .serif, weight: 500, size: 16, lineHeight: 21, textStyle: .callout)
}

#Preview("Compact") {
    let store = BoxStore()
    store.replace(with: Box.sample(now: store.now))
    return CaptureTab()
        .environment(store)
        .environment(AppState())
}

#Preview("Tabletop") {
    let store = BoxStore()
    store.replace(with: Box.sample(now: store.now))
    return CaptureTab()
        .environment(store)
        .environment(AppState())
        .environment(\.posture, .tabletop)
}

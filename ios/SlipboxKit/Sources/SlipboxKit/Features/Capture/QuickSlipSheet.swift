import SwiftUI
import SlipboxCore
import SlipboxShared

/// The quick slip: a sheet over whatever is open, from the Action button, Control Center, the Lock Screen
/// or Shortcuts. It shows where it was opened from, starts listening at once when asked, and saves to the
/// inbox with that origin. The text is the user's to edit before saving.
struct QuickSlipSheet: View {
    let request: QuickSlipRequest
    @Environment(BoxStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var text = ""
    @State private var dictation = Dictation()
    @State private var saved = 0
    @FocusState private var fieldFocused: Bool

    private var isEmpty: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    Label {
                        Text(LocalizedStringResource(stringLiteral: request.source.origin.label))
                    } icon: {
                        Image(systemName: OriginKind(label: request.source.origin.label).symbol)
                    }
                    .typeStyle(.badge)
                    .foregroundStyle(.token(.accentInk))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(.token(.accent).opacity(0.12), in: .capsule)
                    .accessibilityLabel(Text("Opened from \(LocalizedStringResource(stringLiteral: request.source.origin.label))"))
                    Spacer(minLength: 8)
                    if dictation.isListening {
                        HStack(spacing: 6) {
                            Circle().fill(.token(.accent)).frame(width: 8, height: 8).accessibilityHidden(true)
                            Text("Listening")
                        }
                        .typeStyle(.controlStrong)
                        .foregroundStyle(.token(.accent))
                        .accessibilityElement(children: .combine)
                    }
                }
                CaptureField(text: $text, focused: $fieldFocused, style: .captureField, minHeight: 180, fills: true)
                if let problem = dictation.problem { DictationProblem(problem: problem) }
                HStack(spacing: 10) {
                    Button {
                        dictation.toggle(appendingTo: text) { text = $0 }
                    } label: {
                        Image(systemName: dictation.isListening ? "stop.fill" : "mic")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.token(.accent))
                            .frame(width: 56, height: 56)
                            .background {
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(.token(.surface).opacity(0.7))
                                    .strokeBorder(.token(.ink).opacity(0.14), lineWidth: 1)
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(dictation.isListening ? Text("Stop listening") : Text("Speak"))
                    Button(action: save) {
                        Text("Save to inbox").frame(maxWidth: .infinity, minHeight: 56)
                    }
                    .buttonStyle(.slipboxPrimary)
                    .disabled(isEmpty)
                    .keyboardShortcut(.return, modifiers: .command)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
            // Inside the navigation stack, so the Done bar above the keyboard pushes Save up rather than covering it.
            .keyboardDismissControls()
            .background { Backdrop() }
            .navigationTitle("Quick slip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { close() }
                        .barInk()
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(isEmpty)
                }
            }
        }
        .presentationDetents([.large])
        .sensoryFeedback(.success, trigger: saved)
        .interactiveDismissDisabled(!isEmpty)
        .onAppear {
            if request.listen { dictation.start(appendingTo: text) { text = $0 } } else { fieldFocused = true }
        }
        .onChange(of: scenePhase) { _, phase in if phase != .active { dictation.stop() } }
        .onDisappear { dictation.stop() }
    }

    private func save() {
        dictation.stop()
        guard store.capture(text, origin: request.source.origin) != nil else { return }
        saved += 1
        dismiss()
    }

    private func close() {
        dictation.stop()
        dismiss()
    }
}

#Preview {
    let store = BoxStore()
    return Color.clear.sheet(isPresented: .constant(true)) {
        QuickSlipSheet(request: QuickSlipRequest(source: .actionButton, listen: false))
    }
    .environment(store)
}

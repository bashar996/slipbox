import AVFoundation
import Foundation
import Observation
import Speech

/// Dictation on the capture screen (handover section 10). Listens with the microphone and recognises
/// speech on the device in the app's language, with `SpeechAnalyzer`: `SpeechTranscriber` where the
/// device supports it, otherwise `DictationTranscriber`. Dictated text is appended to what is already in
/// the field and stays editable.
///
/// Permission is asked the first time the button is tapped, never at launch. When it is denied, or
/// recognition is unavailable, `problem` says so and the button stays.
@MainActor
@Observable
final class Dictation {
    enum Problem: Equatable {
        /// Microphone or speech recognition access is off.
        case denied
        /// No on-device recognition for this language on this device, or the microphone is unavailable.
        case unavailable
    }

    private(set) var isListening = false
    private(set) var problem: Problem?
    /// Whether any of the slip in the field came from dictation, for the "Mobile · voice" origin.
    private(set) var contributed = false

    @ObservationIgnored private var task: Task<Void, Never>?
    /// Bumped on every start and stop, so a session that has been stopped can no longer write to the field.
    @ObservationIgnored private var generation = 0

    func toggle(appendingTo text: String, update: @escaping @MainActor (String) -> Void) {
        if isListening { stop() } else { start(appendingTo: text, update: update) }
    }

    /// Starts listening. Each result replaces the dictated part after `text`.
    func start(appendingTo text: String, update: @escaping @MainActor (String) -> Void) {
        stop()
        problem = nil
        isListening = true
        let session = generation
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = trimmed.isEmpty ? "" : trimmed + " "
        task = Task { [weak self] in
            guard await Self.requestPermission() else {
                self?.end(session, problem: .denied)
                return
            }
            do {
                let pieces = try await Self.transcribe(locale: Self.appLocale)
                var finalized = ""
                for try await piece in pieces {
                    guard let self, self.generation == session else { return }
                    if piece.isFinal { finalized += piece.text }
                    let heard = finalized + (piece.isFinal ? "" : piece.text)
                    guard !heard.isEmpty else { continue }
                    update(base + heard.trimmingCharacters(in: .whitespaces))
                    self.contributed = true
                }
                self?.end(session, problem: nil)
            } catch is CancellationError {
                return
            } catch {
                self?.end(session, problem: .unavailable)
            }
        }
    }

    /// Stops listening and keeps what was heard. Nothing more is written to the field after this.
    func stop() {
        generation += 1
        task?.cancel()
        task = nil
        isListening = false
    }

    /// The slip was saved: the next one starts with no dictation in it.
    func slipSaved() {
        stop()
        contributed = false
    }

    private func end(_ session: Int, problem: Problem?) {
        guard session == generation else { return }
        isListening = false
        task = nil
        self.problem = problem
    }

    // MARK: Speech

    /// The app's language, English or Arabic, in the user's region where it matches.
    private static var appLocale: Locale {
        let language = Bundle.main.preferredLocalizations.first ?? "en"
        if Locale.current.language.languageCode?.identifier == language { return .current }
        return Locale(identifier: language)
    }

    /// Asks for microphone and then speech recognition access when not decided yet.
    private nonisolated static func requestPermission() async -> Bool {
        let microphone: Bool
        switch AVAudioApplication.shared.recordPermission {
        case .granted: microphone = true
        case .denied: microphone = false
        default: microphone = await AVAudioApplication.requestRecordPermission()
        }
        guard microphone else { return false }
        switch SFSpeechRecognizer.authorizationStatus() {
        case .authorized: return true
        case .notDetermined:
            let status = await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
            }
            return status == .authorized
        default: return false
        }
    }

    private struct Piece: Sendable {
        var text: String
        var isFinal: Bool
    }

    private struct Unavailable: Error {}

    /// Starts the microphone and the analyzer. The stream ends when the analysis ends, and cancelling
    /// the consumer stops both.
    private nonisolated static func transcribe(locale: Locale) async throws -> AsyncThrowingStream<Piece, Error> {
        let modules: [any SpeechModule]
        let results: AsyncThrowingStream<Piece, Error>
        if SpeechTranscriber.isAvailable, let supported = await SpeechTranscriber.supportedLocale(equivalentTo: locale) {
            let transcriber = SpeechTranscriber(locale: supported, preset: .progressiveTranscription)
            modules = [transcriber]
            results = pieces(transcriber.results) { Piece(text: String($0.text.characters), isFinal: $0.isFinal) }
        } else if let supported = await DictationTranscriber.supportedLocale(equivalentTo: locale) {
            let transcriber = DictationTranscriber(locale: supported, preset: .progressiveLongDictation)
            modules = [transcriber]
            results = pieces(transcriber.results) { Piece(text: String($0.text.characters), isFinal: $0.isFinal) }
        } else {
            throw Unavailable()
        }

        if let request = try await AssetInventory.assetInstallationRequest(supporting: modules) {
            try await request.downloadAndInstall()
        }
        guard let microphone = AVCaptureDevice.default(for: .audio) else { throw Unavailable() }
        let provider = try await CaptureInputSequenceProvider.providerWithSession(from: microphone, compatibleWith: modules)
        // The capture session is only started and stopped, from the analysis task and on termination.
        nonisolated(unsafe) let capture = provider.captureSession
        let inputs = provider.analyzerInputs
        let analyzer = SpeechAnalyzer(modules: modules)

        return AsyncThrowingStream { continuation in
            let analysis = Task {
                capture.startRunning()
                do {
                    if let last = try await analyzer.analyzeSequence(inputs) {
                        try await analyzer.finalizeAndFinish(through: last)
                    } else {
                        await analyzer.cancelAndFinishNow()
                    }
                } catch {
                    await analyzer.cancelAndFinishNow()
                }
                capture.stopRunning()
            }
            let reading = Task {
                do {
                    for try await piece in results { continuation.yield(piece) }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in
                analysis.cancel()
                reading.cancel()
                capture.stopRunning()
            }
        }
    }

    private nonisolated static func pieces<S: AsyncSequence & Sendable>(
        _ results: S, _ transform: @escaping @Sendable (S.Element) -> Piece
    ) -> AsyncThrowingStream<Piece, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    for try await result in results { continuation.yield(transform(result)) }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

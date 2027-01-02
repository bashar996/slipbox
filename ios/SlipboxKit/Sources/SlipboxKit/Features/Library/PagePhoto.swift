import PhotosUI
import SwiftUI
import UIKit
import Vision
import SlipboxCore

// Build list item 10, photo of a page. From Literature notes: take a photo of the page (or choose one),
// the text is read on the device, you drag over the lines you want, and they become a literature note
// in quotation marks with the page number found in the running head or foot. The twin of the drag is
// tapping lines; each line is also a VoiceOver button that toggles it. Not on the Mac.

/// One line of text read from the photo. `box` is in the image's unit square, top-left origin.
struct PageLine: Identifiable, Equatable, Sendable {
    let id: Int
    let text: String
    let box: CGRect
}

enum PageReader {
    /// Reads the photo's lines, top to bottom, on the device.
    static func lines(in image: UIImage) async -> [PageLine] {
        guard let cg = image.cgImage else { return [] }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)
        return await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.automaticallyDetectsLanguage = true
            try? VNImageRequestHandler(cgImage: cg, orientation: orientation).perform([request])
            let found = (request.results ?? []).compactMap { o -> (String, CGRect)? in
                guard let text = o.topCandidates(1).first?.string else { return nil }
                let b = o.boundingBox
                return (text, CGRect(x: b.minX, y: 1 - b.maxY, width: b.width, height: b.height))
            }
            return found
                .sorted { abs($0.1.midY - $1.1.midY) < min($0.1.height, $1.1.height) / 2 ? $0.1.minX < $1.1.minX : $0.1.midY < $1.1.midY }
                .enumerated()
                .map { PageLine(id: $0.offset, text: $0.element.0, box: $0.element.1) }
        }.value
    }
}

private extension CGImagePropertyOrientation {
    init(_ o: UIImage.Orientation) {
        switch o {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}

// MARK: The flow

/// Full screen: get a photo, then pick lines and save.
struct PagePhotoFlow: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.posture) private var posture
    @State private var image: UIImage?
    @State private var lines: [PageLine]?
    @State private var showCamera = false
    @State private var pick: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            Group {
                if let image, let lines {
                    PageLinesView(image: image, lines: lines)
                } else if image != nil {
                    ProgressView("Reading the page…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if posture.isRegular {
                    // Never across the fold: the start on one page, what comes next on the other.
                    TwoPage {
                        start
                    } pageB: {
                        EmptyStateText("The lines you pick become a literature note here, with the page number.")
                            .padding(32)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                } else {
                    start
                }
            }
            .background { Backdrop() }
            .navigationTitle(Text("Photo of a page"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .barInk()
                }
                if image != nil {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Another photo", systemImage: "camera") { image = nil; lines = nil }
                    }
                }
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { taken in use(taken) }
                .ignoresSafeArea()
        }
        .onChange(of: pick) { _, item in
            guard let item else { return }
            pick = nil
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let picked = UIImage(data: data) { use(picked) }
            }
        }
    }

    private var start: some View {
        VStack(spacing: 14) {
            Image(systemName: "doc.text.viewfinder")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(.token(.muted))
                .accessibilityHidden(true)
            SupportingText("Take a photo of the page. The text is read on this iPhone, then you pick the lines to keep.")
                .multilineTextAlignment(.center)
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button { showCamera = true } label: {
                    Label("Take a photo", systemImage: "camera")
                }
                .buttonStyle(.slipboxPrimary)
            }
            PhotosPicker(selection: $pick, matching: .images) {
                Label("Choose a photo", systemImage: "photo")
            }
            .buttonStyle(.slipboxGhost)
        }
        .padding(32)
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func use(_ taken: UIImage?) {
        guard let taken else { return }
        image = taken
        lines = nil
        Task { lines = await PageReader.lines(in: taken) }
    }
}

/// The system camera, for one photo.
private struct CameraPicker: UIViewControllerRepresentable {
    let done: (UIImage?) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            parent.done(info[.originalImage] as? UIImage)
            parent.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}

// MARK: Picking lines

/// The photo with its lines outlined: drag over the lines you want (or tap them), then save the quote.
struct PageLinesView: View {
    let image: UIImage
    let lines: [PageLine]
    @Environment(BoxStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.posture) private var posture
    @State private var picked: Set<Int> = []
    /// The selection before a drag began, and whether the drag adds or removes lines.
    @State private var dragBase: Set<Int>?
    @State private var dragAdds = true
    @State private var page = ""
    @State private var source = ""

    var body: some View {
        let quote = quoteFromRuns(runs)
        Group {
            if posture.isRegular {
                // The page on one side of the fold, the note on the other.
                TwoPage(balanced: true) {
                    photo.clipShape(.rect(cornerRadius: 18))
                } pageB: {
                    ScrollView { card(quote) }
                }
            } else {
                VStack(spacing: 0) { photo; card(quote) }
            }
        }
        .onAppear {
            source = app.litSource.isEmpty ? (store.box.sources.first?.id ?? "") : app.litSource
            page = guessPageNumber(lines: lines.map(\.text)) ?? ""
        }
    }

    /// The picked lines in page order, in runs of neighbouring lines.
    private var runs: [[String]] {
        var out: [[String]] = []
        var last: Int?
        for line in lines where picked.contains(line.id) {
            if let last, line.id == last + 1 { out[out.count - 1].append(line.text) } else { out.append([line.text]) }
            last = line.id
        }
        return out
    }

    // MARK: The photo

    private var photo: some View {
        GeometryReader { proxy in
            let frame = fit(image.size, in: proxy.size)
            ZStack(alignment: .topLeading) {
                Image(uiImage: image)
                    .resizable()
                    .frame(width: frame.width, height: frame.height)
                    .offset(x: frame.minX, y: frame.minY)
                    .accessibilityHidden(true)
                ForEach(lines) { line in
                    lineMark(line, in: frame)
                }
            }
            .contentShape(Rectangle())
            // A tap counts only when the touch didn't become a drag.
            .gesture(drag(in: frame).exclusively(before: SpatialTapGesture().onEnded { tap in
                if let i = line(at: tap.location, in: frame) { toggle(lines[i].id) }
            }))
            .overlay(alignment: .top) {
                Text(lines.isEmpty ? "No text found on this photo." : "Drag over the lines you want")
                    .typeStyle(.control)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(.black.opacity(0.6), in: .capsule)
                    .padding(.top, 10)
                    .accessibilityHidden(lines.isEmpty == false)
                    .allowsHitTesting(false)
            }
        }
        .background(Color.black.opacity(0.85))
        .clipped()
    }

    private func lineMark(_ line: PageLine, in frame: CGRect) -> some View {
        let r = rect(line, in: frame)
        let on = picked.contains(line.id)
        return RoundedRectangle(cornerRadius: 3)
            .fill(on ? Color.token(.gold).opacity(0.45) : Color.clear)
            .strokeBorder(Color.token(.gold).opacity(on ? 1 : 0.55), style: StrokeStyle(lineWidth: on ? 1.5 : 1, dash: on ? [] : [3, 3]))
            .frame(width: r.width, height: r.height)
            .offset(x: r.minX, y: r.minY)
            // Taps and drags are read by the photo as a whole (`line(at:)`); VoiceOver uses each line.
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: line.text))
            .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            .accessibilityHint(on ? Text("Leaves this line out of the quote.") : Text("Adds this line to the quote."))
            .accessibilityAction { toggle(line.id) }
    }

    /// Dragging selects (or, starting on a picked line, unpicks) every line between where it began and
    /// where it is now.
    private func drag(in frame: CGRect) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                guard let a = nearest(value.startLocation, in: frame), let b = nearest(value.location, in: frame) else { return }
                if dragBase == nil {
                    dragBase = picked
                    dragAdds = !picked.contains(a)
                }
                let span = Set(lines[min(a, b)...max(a, b)].map(\.id))
                picked = dragAdds ? dragBase!.union(span) : dragBase!.subtracting(span)
            }
            .onEnded { _ in dragBase = nil }
    }

    private func nearest(_ point: CGPoint, in frame: CGRect) -> Int? {
        lines.indices.min { abs(rect(lines[$0], in: frame).midY - point.y) < abs(rect(lines[$1], in: frame).midY - point.y) }
    }

    /// The line under a tap: the one containing it, else the nearest within half a line.
    private func line(at point: CGPoint, in frame: CGRect) -> Int? {
        if let i = lines.indices.first(where: { rect(lines[$0], in: frame).contains(point) }) { return i }
        guard let i = nearest(point, in: frame) else { return nil }
        let r = rect(lines[i], in: frame)
        return abs(r.midY - point.y) <= r.height && point.x >= r.minX - 20 && point.x <= r.maxX + 20 ? i : nil
    }

    private func toggle(_ id: Int) {
        if picked.contains(id) { picked.remove(id) } else { picked.insert(id) }
    }

    private func rect(_ line: PageLine, in frame: CGRect) -> CGRect {
        CGRect(x: frame.minX + line.box.minX * frame.width - 3, y: frame.minY + line.box.minY * frame.height - 2,
               width: line.box.width * frame.width + 6, height: line.box.height * frame.height + 4)
    }

    private func fit(_ size: CGSize, in box: CGSize) -> CGRect {
        guard size.width > 0, size.height > 0 else { return .zero }
        let scale = min(box.width / size.width, box.height / size.height)
        let w = size.width * scale, h = size.height * scale
        return CGRect(x: (box.width - w) / 2, y: (box.height - h) / 2, width: w, height: h)
    }

    // MARK: The note

    private func card(_ quote: String) -> some View {
        let eval = evaluateLitDraft(source: source, text: quote, page: page)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("Literature")
                    .typeStyle(.sectionLabel)
                    .foregroundStyle(.token(.blue))
                Menu {
                    Picker(selection: $source) {
                        ForEach(store.box.sources) { s in
                            Text(verbatim: "\(s.author) — \(trunc(s.title, 38))").tag(s.id)
                        }
                    } label: {
                        EmptyView()
                    }
                } label: {
                    HStack(spacing: 4) {
                        if let s = store.box.sources.first(where: { $0.id == source }) {
                            Text(verbatim: s.title)
                        } else {
                            Text("Choose a source…")
                        }
                        Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.semibold))
                    }
                    .typeStyle(.controlStrong)
                    .foregroundStyle(.token(.ink))
                    .lineLimit(1)
                    .fixedSize()
                    .frame(minHeight: 44)
                }
                .accessibilityLabel(Text("Source"))
                .accessibilityValue(Text(verbatim: store.box.sources.first { $0.id == source }?.title ?? ""))
                Spacer(minLength: 4)
                Text("p.")
                    .typeStyle(.listID)
                    .foregroundStyle(.token(.muted))
                    .accessibilityHidden(true)
                TextField("Page", text: $page, prompt: Placeholder("Page"))
                    .keyboardType(.numbersAndPunctuation)
                    .frame(width: 64)
                    .slipboxField()
                    .accessibilityLabel(Text("Page number"))
            }
            if quote.isEmpty {
                EmptyStateText(lines.isEmpty ? "Try another photo, flat and in good light." : "Drag over lines on the photo, or tap them, to quote them.")
            } else {
                UserText(text: quote, style: .reason)
                    .lineLimit(6)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                if eval.length > 600 {
                    SupportingText("Too long for one note. Pick fewer lines.")
                }
                Spacer()
                Button("Save quote") { save(quote) }
                    .buttonStyle(.slipboxPrimary)
                    .disabled(!eval.canSave)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.token(.paper))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("New literature note"))
    }

    private func save(_ quote: String) {
        guard store.saveLitNote(source: source, text: quote, page: page) != nil else { return }
        app.litSource = source
        dismiss()
    }
}

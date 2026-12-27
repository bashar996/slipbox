import SwiftUI
import UIKit
import UniformTypeIdentifiers
import SlipboxCore
import SlipboxShared

/// The share extension: "Save to Slipbox". Shows the quote, a card for the page it came from and a field for
/// the user's own thought, and saves one slip to the inbox through the App Group's queue. The app moves it
/// into the inbox when it next becomes active.
final class ShareViewController: UIViewController {
    private let model = ShareModel()

    override func viewDidLoad() {
        super.viewDidLoad()
        model.finish = { [weak self] in self?.extensionContext?.completeRequest(returningItems: nil) }
        model.cancel = { [weak self] in
            self?.extensionContext?.cancelRequest(withError: NSError(domain: "app.slipbox.share", code: NSUserCancelledError))
        }
        let host = UIHostingController(rootView: ShareView(model: model))
        addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        host.view.backgroundColor = .clear
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        host.didMove(toParent: self)
        let items = (extensionContext?.inputItems as? [NSExtensionItem]) ?? []
        Task { await model.load(from: items) }
    }
}

@MainActor
@Observable
final class ShareModel {
    var clip = SharedClip()
    var loading = true
    var failed = false
    @ObservationIgnored var finish: () -> Void = {}
    @ObservationIgnored var cancel: () -> Void = {}

    var canSave: Bool { !clip.slipText.isEmpty && SharedContainer.isAvailable }

    /// Reads Safari's page details (title, address, selection), a shared address, or shared text.
    func load(from items: [NSExtensionItem]) async {
        defer { loading = false }
        var contentText = ""
        for item in items {
            if let text = item.attributedContentText?.string, contentText.isEmpty { contentText = text }
            for provider in item.attachments ?? [] {
                if provider.hasItemConformingToTypeIdentifier(UTType.propertyList.identifier), let page = await provider.pageDetails() {
                    if let t = page["title"], !t.isEmpty { clip.title = t }
                    if let u = page["url"], !u.isEmpty { clip.url = u }
                    if let s = page["selection"], !s.isEmpty { clip.quote = s }
                }
                if clip.url.isEmpty, provider.canLoadObject(ofClass: NSURL.self), let url = await provider.urlString(), !url.hasPrefix("file:") {
                    clip.url = url
                }
                if provider.canLoadObject(ofClass: NSString.self), let text = await provider.text() {
                    // Some apps share an address as plain text.
                    if let u = URL(string: text), u.scheme?.hasPrefix("http") == true { if clip.url.isEmpty { clip.url = text } }
                    else if clip.quote.isEmpty { clip.quote = text }
                }
            }
        }
        // With a page, the item's text is usually its title (Safari) rather than a quote; with no page it is
        // what was shared.
        if !contentText.isEmpty {
            if clip.url.isEmpty { if clip.quote.isEmpty { clip.quote = contentText } }
            else if clip.title.isEmpty, contentText != clip.url { clip.title = contentText }
        }
        if clip.quote == clip.url || clip.quote == clip.title { clip.quote = "" }
    }

    func save() {
        guard let queue = SharedContainer.queue(inApp: false) else { failed = true; return }
        do {
            try queue.add(clip.slipText, origin: clip.origin, now: Int64(Date().timeIntervalSince1970 * 1000))
            finish()
        } catch {
            failed = true
        }
    }
}

struct ShareView: View {
    @Bindable var model: ShareModel
    @FocusState private var thinking: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if !SharedContainer.isAvailable {
                        Text("Slipbox can't save from the share sheet with this setup. Copy the text and paste it into Slipbox's Capture tab.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    if !model.clip.quote.isEmpty {
                        Text(verbatim: "“\(model.clip.quote.trimmingCharacters(in: CharacterSet(charactersIn: "\"“” \n")))”")
                            .font(.system(.title3, design: .serif))
                            .foregroundStyle(Color("ink"))
                            .padding(.horizontal, 18)
                            .padding(.vertical, 16)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color("slip"), in: .rect(cornerRadius: 10, style: .continuous))
                            .shadow(color: .black.opacity(0.06), radius: 6, y: 3)
                            .accessibilityLabel(Text("Quote: \(model.clip.quote)"))
                    }
                    if !model.clip.title.isEmpty || model.clip.host != nil {
                        SourceCard(title: model.clip.title, host: model.clip.host)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Your thought")
                            .font(.caption.weight(.semibold))
                            .textCase(.uppercase)
                            .foregroundStyle(Color("ink-3"))
                        TextField("Why did this catch your eye?", text: $model.clip.thought, axis: .vertical)
                            .font(.system(.body, design: .serif))
                            .lineLimit(2...6)
                            .focused($thinking)
                            .padding(12)
                            .background(Color("surface"), in: .rect(cornerRadius: 10, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(Color("ink-3"), lineWidth: 1)
                            }
                    }
                    if model.failed {
                        Text("Couldn't save. Copy the text and paste it into Slipbox.")
                            .font(.footnote)
                            .foregroundStyle(Color("accent"))
                    }
                }
                .padding(20)
            }
            .background(Color("paper"))
            .navigationTitle("Slipbox")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { model.cancel() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { model.save() }
                        .disabled(!model.canSave)
                        .accessibilityHint(Text("Saves this to the Slipbox inbox"))
                }
            }
            .overlay { if model.loading { ProgressView() } }
        }
        .tint(Color("accent"))
    }
}

/// The page the quote came from: its title and host.
private struct SourceCard: View {
    let title: String
    let host: String?

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "link")
                .font(.system(size: 15, weight: .semibold))
                .frame(width: 36, height: 36)
                .background(Color("blue").opacity(0.15), in: .rect(cornerRadius: 10, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                if !title.isEmpty { Text(verbatim: title).font(.subheadline.weight(.semibold)).lineLimit(1) }
                if let host { Text(verbatim: host).font(.caption).opacity(0.8) }
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color("blue"))
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color("blue-bg"), in: .rect(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Source: \(title), \(host ?? "")"))
    }
}

@MainActor
private extension NSItemProvider {
    /// A shared web address, as text.
    func urlString() async -> String? {
        await withCheckedContinuation { done in
            _ = loadObject(ofClass: NSURL.self) { object, _ in done.resume(returning: (object as? URL)?.absoluteString) }
        }
    }

    func text() async -> String? {
        await withCheckedContinuation { done in
            _ = loadObject(ofClass: NSString.self) { object, _ in done.resume(returning: object as? String) }
        }
    }

    /// Safari's page details from `Preprocess.js`: title, url and selection. Safari hands them over as a
    /// dictionary object, which only `loadItem` reads.
    func pageDetails() async -> [String: String]? {
        await withCheckedContinuation { done in
            loadItem(forTypeIdentifier: UTType.propertyList.identifier) { item, _ in
                let results = (item as? NSDictionary)?[NSExtensionJavaScriptPreprocessingResultsKey] as? NSDictionary
                var out: [String: String] = [:]
                for (k, v) in results ?? [:] { if let k = k as? String, let v = v as? String { out[k] = v } }
                done.resume(returning: results == nil ? nil : out)
            }
        }
    }
}

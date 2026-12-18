import SwiftUI
import UIKit
import SlipboxCore

// Formatting (build list item 6). The note body is plain Markdown; this editor styles it as you type.
// Markers ("**", "_", "[[") show, small and faint, only on the line the caret is on; elsewhere they're
// hidden and only the styling is left. Selecting text adds Bold, Italic, Highlight, Strikethrough and Code
// to the edit menu; ⌘B and ⌘I work from a keyboard; the formatting rail or bar drives the same commands.

/// The bridge between a `MarkdownEditor` and the controls around it: the caret, focus, the styles at the
/// caret (for the rail's on states), and commands.
@MainActor @Observable
final class MarkdownEditorController {
    @ObservationIgnored fileprivate weak var textView: MarkdownTextView?
    /// The selection, in UTF-16 offsets.
    private(set) var selection: Range<Int> = 0..<0
    private(set) var isFocused = false
    /// The inline styles at the caret, and the line's style.
    private(set) var styles: InlineStyle = []
    private(set) var lineStyle: LineStyle = .plain
    /// Keys from a hardware keyboard, and Return from any keyboard, offered first to whoever owns the
    /// editor (the [[ suggestions). Return true to take the key.
    @ObservationIgnored var interceptKey: ((EditorKey) -> Bool)?

    enum EditorKey { case up, down, enter, escape }

    func apply(_ command: FormatCommand) {
        guard let tv = textView else { return }
        let edit = applyFormat(command, to: tv.text, selection: selection)
        tv.replaceAll(with: edit.text, selection: edit.selection)
        if !tv.isFirstResponder { tv.becomeFirstResponder() }
    }

    /// Replaces the whole text and puts the caret at `caret`, as one undoable change.
    func replace(with text: String, caret: Int) {
        textView?.replaceAll(with: text, selection: caret..<caret)
    }

    func focus() { textView?.becomeFirstResponder() }

    fileprivate func update(from tv: MarkdownTextView) {
        let r = tv.selectedRange
        let sel = r.location..<(r.location + r.length)
        if selection != sel { selection = sel }
        if isFocused != tv.isFirstResponder { isFocused = tv.isFirstResponder }
        let s = inlineStyle(at: r.location, in: tv.text)
        if styles != s { styles = s }
        let ns = tv.text as NSString
        let line = ns.substring(with: ns.lineRange(for: NSRange(location: min(r.location, ns.length), length: 0)))
            .trimmingCharacters(in: .newlines)
        let ls = formatLine(line).style
        if lineStyle != ls { lineStyle = ls }
    }
}

extension EnvironmentValues {
    /// The Markdown editor that has the keyboard, for the formatting bar above it.
    @Entry var activeMarkdownEditor: MarkdownEditorController?
}

struct MarkdownEditor: UIViewRepresentable {
    @Binding var text: String
    let style: TypeStyle
    let placeholder: String
    let controller: MarkdownEditorController
    var minHeight: CGFloat = 0

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> MarkdownTextView {
        let tv = MarkdownTextView(frame: .zero, textContainer: nil)
        tv.delegate = context.coordinator
        tv.controller = controller
        tv.isScrollEnabled = false
        // Without scrolling, the text's width becomes the view's natural width; let SwiftUI's width win,
        // or a fold to a narrower page leaves the text running past its box.
        tv.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        tv.setContentHuggingPriority(.defaultLow, for: .horizontal)
        tv.backgroundColor = .clear
        tv.textContainerInset = .zero
        tv.textContainer.lineFragmentPadding = 0
        tv.allowsEditingTextAttributes = false
        // The body is Markdown source: never rewrite what's typed (quotes in `code`, "--" and the like).
        tv.smartQuotesType = .no
        tv.smartDashesType = .no
        tv.smartInsertDeleteType = .no
        tv.textAlignment = .natural
        tv.adjustsFontForContentSizeCategory = false
        tv.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        tv.placeholder.text = placeholder
        controller.textView = tv
        tv.text = text
        context.coordinator.lastSent = text
        tv.styler = MarkdownStyler(style: style, category: UIContentSizeCategory(dynamicTypeSize))
        tv.restyle()
        return tv
    }

    func updateUIView(_ tv: MarkdownTextView, context: Context) {
        context.coordinator.parent = self
        controller.textView = tv
        tv.controller = controller
        tv.placeholder.text = placeholder
        let styler = MarkdownStyler(style: style, category: UIContentSizeCategory(dynamicTypeSize))
        var changed = tv.styler != styler
        tv.styler = styler
        // Only a change made elsewhere (sync, another note, a picked [[link]]) is pushed into the view.
        // Comparing with the view itself would undo a keystroke that's in the view but not yet in the store.
        if text != context.coordinator.lastSent, tv.markedTextRange == nil {
            context.coordinator.lastSent = text
            let sel = tv.selectedRange
            tv.text = text
            let len = (text as NSString).length
            tv.selectedRange = NSRange(location: min(sel.location, len), length: 0)
            changed = true
        }
        if changed { tv.restyle() }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: MarkdownTextView, context: Context) -> CGSize? {
        let width = proposal.width ?? 320
        let fit = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: max(fit.height, minHeight))
    }

    @MainActor
    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: MarkdownEditor
        /// The text last passed between the view and the binding.
        var lastSent = ""
        init(_ parent: MarkdownEditor) { self.parent = parent }

        func textViewDidChange(_ tv: UITextView) {
            guard let tv = tv as? MarkdownTextView else { return }
            lastSent = tv.text
            if parent.text != tv.text { parent.text = tv.text }
            tv.placeholder.isHidden = !tv.text.isEmpty
            parent.controller.update(from: tv)
            tv.invalidateIntrinsicContentSize()
        }

        func textViewDidChangeSelection(_ tv: UITextView) {
            guard let tv = tv as? MarkdownTextView else { return }
            tv.scheduleRestyle()
            parent.controller.update(from: tv)
        }

        func textViewDidBeginEditing(_ tv: UITextView) {
            guard let tv = tv as? MarkdownTextView else { return }
            tv.scheduleRestyle()
            parent.controller.update(from: tv)
        }

        func textViewDidEndEditing(_ tv: UITextView) {
            guard let tv = tv as? MarkdownTextView else { return }
            tv.scheduleRestyle()
            parent.controller.update(from: tv)
        }

        func textView(_ tv: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            if text == "\n", parent.controller.interceptKey?(.enter) == true { return false }
            return true
        }

        func textView(_ tv: UITextView, editMenuForTextIn range: NSRange, suggestedActions: [UIMenuElement]) -> UIMenu? {
            guard range.length > 0 else { return UIMenu(children: suggestedActions) }
            let c = parent.controller
            func item(_ title: String.LocalizationValue, _ symbol: String, _ cmd: FormatCommand) -> UIAction {
                UIAction(title: String(localized: title), image: UIImage(systemName: symbol)) { _ in c.apply(cmd) }
            }
            let format = UIMenu(options: .displayInline, children: [
                item("Bold", "bold", .bold),
                item("Italic", "italic", .italic),
                item("Highlight", "highlighter", .highlight),
                item("Strikethrough", "strikethrough", .strike),
                item("Code", "chevron.left.forwardslash.chevron.right", .code),
            ])
            return UIMenu(children: [format] + suggestedActions)
        }
    }
}

/// The text view: restyles itself, offers keys to its controller, and has a placeholder.
///
/// Styling happens inside the text storage's own edit (as characters change), never as a separate
/// edit while keys are arriving: a separate edit makes the keyboard resync and can drop a keystroke.
/// Moving the caret to another line (which shows or hides markers) restyles on the next turn of the run loop.
final class MarkdownTextView: UITextView, NSTextStorageDelegate {
    weak var controller: MarkdownEditorController?
    var styler: MarkdownStyler?
    let placeholder = UILabel()
    private var styledLine: NSRange?

    override init(frame: CGRect, textContainer: NSTextContainer?) {
        super.init(frame: frame, textContainer: textContainer)
        placeholder.numberOfLines = 0
        placeholder.isAccessibilityElement = false
        addSubview(placeholder)
        textStorage.delegate = self
    }

    nonisolated func textStorage(_ edited: NSTextStorage, didProcessEditing mask: NSTextStorage.EditActions,
                                 range editedRange: NSRange, changeInLength delta: Int) {
        guard mask.contains(.editedCharacters) else { return }
        MainActor.assumeIsolated {
            // `storage` is this view's own text storage.
            let storage = textStorage
            guard let styler else { return }
            // The caret is about to sit at the end of the edit; style that line as the current one.
            let ns = storage.string as NSString
            let at = min(editedRange.location + editedRange.length, ns.length)
            let line = isFirstResponder ? ns.lineRange(for: NSRange(location: at, length: 0)) : nil
            styledLine = line
            styler.style(storage, currentLines: line, inEdit: true)
        }
    }

    private var restylePending = false

    /// Restyles on the next turn of the run loop if the caret moved to another line.
    func scheduleRestyle() {
        guard !restylePending else { return }
        restylePending = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            restylePending = false
            if currentLines != styledLine { restyle() }
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    // A fold rebuilds the pages; a text view taken out of the window must give up the keyboard, or the
    // keyboard bar stays up with nothing to type into.
    override func willMove(toWindow newWindow: UIWindow?) {
        if newWindow == nil, isFirstResponder { resignFirstResponder() }
        super.willMove(toWindow: newWindow)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        placeholder.frame = CGRect(x: 0, y: 0, width: bounds.width, height: placeholder.sizeThatFits(CGSize(width: bounds.width, height: .greatestFiniteMagnitude)).height)
    }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let fit = super.sizeThatFits(size)
        guard text.isEmpty else { return fit }
        let ph = placeholder.sizeThatFits(CGSize(width: size.width, height: .greatestFiniteMagnitude))
        return CGSize(width: fit.width, height: max(fit.height, ph.height))
    }

    /// Replaces everything as one undoable edit, then selects `selection` (UTF-16).
    func replaceAll(with newText: String, selection: Range<Int>) {
        guard newText != text else {
            selectedRange = NSRange(location: selection.lowerBound, length: selection.count)
            return
        }
        if let all = textRange(from: beginningOfDocument, to: endOfDocument) {
            replace(all, withText: newText)
        }
        selectedRange = NSRange(location: selection.lowerBound, length: selection.count)
        delegate?.textViewDidChange?(self)
    }

    /// The lines the selection is on, while editing.
    private var currentLines: NSRange? {
        guard isFirstResponder else { return nil }
        let ns = text as NSString
        let r = selectedRange
        guard r.location <= ns.length else { return nil }
        return ns.lineRange(for: NSRange(location: r.location, length: min(r.length, ns.length - r.location)))
    }

    func restyle() {
        guard let styler, markedTextRange == nil else { return }
        let lines = currentLines
        styledLine = lines
        styler.style(textStorage, currentLines: lines)
        typingAttributes = styler.baseAttributes
        placeholder.font = styler.baseFont
        placeholder.textColor = UIColor(named: ColorToken.ink4.rawValue)
        placeholder.isHidden = !text.isEmpty
    }

    // ⌘B, ⌘I and the system Format menu come here; Markdown is the only styling.
    override func toggleBoldface(_ sender: Any?) { controller?.apply(.bold) }
    override func toggleItalics(_ sender: Any?) { controller?.apply(.italic) }
    override func toggleUnderline(_ sender: Any?) { controller?.apply(.highlight) }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        if let key = presses.first?.key, key.modifierFlags.intersection([.command, .alternate, .control]).isEmpty {
            let mapped: MarkdownEditorController.EditorKey? = switch key.keyCode {
            case .keyboardUpArrow: .up
            case .keyboardDownArrow: .down
            case .keyboardEscape: .escape
            default: nil
            }
            if let mapped, controller?.interceptKey?(mapped) == true { return }
        }
        super.pressesBegan(presses, with: event)
    }
}

/// Turns Markdown into attributes. Equatable so the view restyles only when the type size changes.
struct MarkdownStyler: Equatable {
    let style: TypeStyle.Key
    let category: UIContentSizeCategory
    private let size: CGFloat

    init(style: TypeStyle, category: UIContentSizeCategory) {
        self.style = style.key
        self.category = category
        self.size = style.size
        self.typeStyle = style
    }

    static func == (a: Self, b: Self) -> Bool { a.style == b.style && a.category == b.category }

    private let typeStyle: TypeStyle

    var baseFont: UIFont { font([]) }

    private var paragraph: NSParagraphStyle {
        let p = NSMutableParagraphStyle()
        if let lh = typeStyle.lineHeight {
            let scaled = typeStyle.scaledValue(lh, for: category)
            p.minimumLineHeight = scaled
            p.maximumLineHeight = scaled
        }
        p.baseWritingDirection = .natural
        p.alignment = .natural
        return p
    }

    var baseAttributes: [NSAttributedString.Key: Any] {
        [.font: baseFont, .foregroundColor: color(.ink), .paragraphStyle: paragraph]
    }

    private func color(_ token: ColorToken) -> UIColor { UIColor(named: token.rawValue) ?? .label }

    private func font(_ s: InlineStyle, heading: Int? = nil) -> UIFont {
        if s.contains(.code) || s.contains(.link) {
            return TypeStyle(family: .mono, weight: s.contains(.bold) ? 700 : 500, size: size * 0.82, textStyle: typeStyle.textStyle)
                .uiFont(for: category)
        }
        let grow: CGFloat = switch heading { case 1: 1.3; case 2: 1.18; case 3: 1.08; default: 1 }
        let bold = s.contains(.bold) || heading != nil
        return TypeStyle(family: s.contains(.italic) ? .serifItalic : .serif, weight: bold ? 650 : typeStyle.weight,
                         size: size * grow, textStyle: typeStyle.textStyle).uiFont(for: category)
    }

    /// Styles every line. Markers on `currentLines` show small and faint; elsewhere they're hidden.
    func style(_ storage: NSTextStorage, currentLines: NSRange?, inEdit: Bool = false) {
        let ns = storage.string as NSString
        let full = NSRange(location: 0, length: ns.length)
        if !inEdit { storage.beginEditing() }
        storage.setAttributes(baseAttributes, range: full)
        let markerFont = TypeStyle(family: .mono, weight: 400, size: size * 0.8, textStyle: typeStyle.textStyle).uiFont(for: category)
        let hidden: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 0.01), .foregroundColor: UIColor.clear]
        let shown: [NSAttributedString.Key: Any] = [.font: markerFont, .foregroundColor: color(.faint)]
        ns.enumerateSubstrings(in: full, options: [.byLines, .substringNotRequired]) { _, lineRange, _, _ in
            let line = ns.substring(with: lineRange)
            let f = formatLine(line)
            let current = currentLines.map {
                NSIntersectionRange($0, lineRange).length > 0 || NSLocationInRange(lineRange.location, $0)
                    || ($0.length == 0 && $0.location == lineRange.location)
            } ?? false
            var heading: Int?
            var lineAttrs: [NSAttributedString.Key: Any] = [:]
            switch f.style {
            case .heading(let level): heading = level
            case .quote:
                lineAttrs[.foregroundColor] = color(.ink3)
                let p = (paragraph.mutableCopy() as! NSMutableParagraphStyle)
                p.firstLineHeadIndent = 14; p.headIndent = 14
                lineAttrs[.paragraphStyle] = p
            case .bullet, .task:
                let p = (paragraph.mutableCopy() as! NSMutableParagraphStyle)
                p.headIndent = 22
                lineAttrs[.paragraphStyle] = p
            case .plain: break
            }
            if !lineAttrs.isEmpty { storage.addAttributes(lineAttrs, range: lineRange) }
            if heading != nil { storage.addAttribute(.font, value: font([], heading: heading), range: lineRange) }
            if f.prefix > 0 {
                let r = NSRange(location: lineRange.location, length: f.prefix)
                switch f.style {
                case .bullet, .task: storage.addAttributes([.foregroundColor: color(.ink4)], range: r)
                default: storage.addAttributes(current ? shown : hidden, range: r)
                }
            }
            for run in f.runs {
                let r = NSRange(location: lineRange.location + run.start, length: run.end - run.start)
                if run.isMarker {
                    storage.addAttributes(current ? shown : hidden, range: r)
                    continue
                }
                guard !run.style.isEmpty else { continue }
                var a: [NSAttributedString.Key: Any] = [.font: font(run.style, heading: heading)]
                if run.style.contains(.strike) {
                    a[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
                    a[.foregroundColor] = color(.ink3)
                }
                if run.style.contains(.mark) { a[.backgroundColor] = color(.hl) }
                if run.style.contains(.code) { a[.backgroundColor] = color(.ink).withAlphaComponent(0.07) }
                if run.style.contains(.link) {
                    a[.foregroundColor] = color(.accent)
                    a[.backgroundColor] = color(.accent).withAlphaComponent(0.08)
                }
                storage.addAttributes(a, range: r)
            }
        }
        if !inEdit { storage.endEditing() }
    }
}

extension TypeStyle {
    /// Enough to tell two styles apart.
    struct Key: Equatable { let family: String; let weight: CGFloat; let size: CGFloat }
    var key: Key { Key(family: "\(family)", weight: weight, size: size) }
}

internal import AemiMarkdown
internal import AemiMath
internal import TerminalKitStyle

/// The pieces of one leaf block's inlines, in the styles they nest in: emphasis, code, links and the rest over the block's own style.
struct InlineCollector {
    private var collected: [Piece] = []
    /// The pieces, with the host's paths found in each stretch of prose: the parser splits a text at `_` and `*` runs that are not
    /// emphasis, so one path can arrive as several text nodes.
    var pieces: [Piece] { policy.paths.map { PathPieces.split(collected, finding: $0) } ?? collected }
    private var styles: [Style]
    /// The links open around the current inline: their target, and the first piece of their text.
    private var links: [(target: String, source: Range<Int>?, firstPiece: Int)] = []
    private var codeDepth = 0
    private var mathDepth = 0
    private var mathBuffer = ""
    private var mathStart: Int?
    private var mathEnd: Int?
    /// Drops a soft break or leading horizontal spaces immediately after an HTML `<br>` tag (matching HTML collapsing
    /// so `<br> next` and `<br>\nnext` don't emit a spurious leading space or double line break).
    private var trimAfterBreak = false
    private let themeBox: ThemeBox
    private var theme: MarkdownTheme { _read { yield themeBox.theme } }
    private let policy: MarkdownLinks
    private let softBreaks: SoftBreaks

    init(base: Style, theme: ThemeBox, links: MarkdownLinks, softBreaks: SoftBreaks) {
        styles = [base]
        themeBox = theme
        policy = links
        self.softBreaks = softBreaks
    }

    private var style: Style { styles[styles.count - 1] }

    mutating func enter(_ node: MarkdownNode) {
        switch node.kind {
            case .emphasis: styles.append(style.applying(theme.emphasis))
            case .strong: styles.append(style.applying(theme.strong))
            case .strikethrough: styles.append(style.applying(theme.strikethrough))
            case .codeSpan:
                trimAfterBreak = false
                codeDepth += 1
                styles.append(style.applying(theme.code))
            case .math:
                trimAfterBreak = false
                mathDepth += 1
                if mathDepth == 1 {
                    mathBuffer = ""
                    mathStart = nil
                    mathEnd = nil
                }
                styles.append(style.applying(theme.code))
            case .link, .image:
                links.append((target: "", source: nil, firstPiece: collected.count))
                styles.append(style.applying(theme.link))
                if node.kind == .image { chrome("[", style) }
            case .autolink: styles.append(style.applying(theme.link))
            default: styles.append(style)
        }
    }

    mutating func exit(_ node: MarkdownNode) {
        let activeStyle = style
        styles.removeLast()
        switch node.kind {
            case .codeSpan: codeDepth -= 1
            case .math:
                mathDepth -= 1
                if mathDepth == 0 {
                    let raw = mathBuffer
                    let sourceRange = mathStart.flatMap { s in mathEnd.map { s ..< $0 } }
                    mathBuffer = ""
                    mathStart = nil
                    mathEnd = nil
                    let rendered = MathUnicodeRenderer.renderInline(raw) ?? raw
                    // Rendered math is transformed from TeX into Unicode (not byte-for-byte source), so `source`
                    // stays `nil` when transformed (matching synthetic chrome) and preserves `sourceRange` when unchanged.
                    let runSource = rendered == raw ? sourceRange : nil
                    collected.append(Piece(text: rendered, style: activeStyle, source: runSource, isVerbatim: true))
                }
            case .link, .image:
                let link = links.removeLast()
                if node.kind == .image { chrome("]", styles[styles.count - 1].applying(theme.link)) }
                let text = collected[link.firstPiece...].map(\.text).joined()
                if policy.showsTarget(link.target, text: text) {
                    chrome(" (", theme.linkTarget)
                    collected.append(Piece(text: link.target, style: theme.linkTarget, source: nil, isVerbatim: false))
                    chrome(")", theme.linkTarget)
                }
            default: break
        }
    }

    mutating func leaf(_ node: MarkdownNode, parent: MarkdownNode?, in document: MarkdownDocument) {
        if mathDepth > 0 {
            switch node.kind {
                case .text:
                    if mathStart == nil { mathStart = node.range.lowerBound }
                    mathEnd = node.range.upperBound
                    mathBuffer += Self.string(document.source[node.range])
                case .softBreak:
                    mathBuffer.append(" ")
                default: break
            }
            return
        }
        switch node.kind {
            case .text where parent?.kind == .autolink:
                trimAfterBreak = false
                autolink(node, kind: parent?.payload ?? 0, in: document)
            case .text:
                var range = node.range
                if trimAfterBreak, codeDepth == 0 {
                    while range.lowerBound < range.upperBound {
                        let byte = document.source[range.lowerBound]
                        guard byte == 0x20 || byte == 0x09 else { break }
                        range = (range.lowerBound + 1) ..< range.upperBound
                    }
                    if !range.isEmpty { trimAfterBreak = false }
                } else {
                    trimAfterBreak = false
                }
                if !range.isEmpty { verbatim(range, in: document, style: style) }
            case .htmlInline:
                if codeDepth == 0, Self.isLineBreakTag(document.source[node.range]) {
                    collected.append(.lineBreak())
                    trimAfterBreak = true
                } else {
                    trimAfterBreak = false
                    verbatim(node.range, in: document, style: style.applying(theme.html))
                }
            case .entity:
                trimAfterBreak = false
                collected.append(
                    Piece(
                        text: Self.string(document.decode(node.range)),
                        style: style,
                        source: node.range,
                        isVerbatim: false
                    )
                )
            case .softBreak where trimAfterBreak && codeDepth == 0:
                // `<br>\nnext` already broke the line; do not emit an extra blank line or leading space.
                break
            case .softBreak where softBreaks == .space || codeDepth > 0:
                trimAfterBreak = false
                chrome(" ", style)
            case .softBreak, .hardBreak:
                trimAfterBreak = false
                collected.append(
                    codeDepth > 0 ? Piece(text: " ", style: style, source: nil, isVerbatim: false) : .lineBreak()
                )
            case .taskMarker:
                trimAfterBreak = false
                chrome(node.payload == 1 ? "[x] " : "[ ] ", theme.marker)
            case .footnoteReference:
                trimAfterBreak = false
                chrome("[^", theme.marker)
                verbatim(node.range, in: document, style: theme.marker)
                chrome("]", theme.marker)
            case .linkDestination:
                guard !links.isEmpty else { return }
                let target = Self.string(document.decode(node.range))
                links[links.count - 1].target = target
                links[links.count - 1].source = node.range
                if let uri = policy.uri(for: target) { styles[styles.count - 1].link = uri }
            default: break
        }
    }

    /// True for an inline HTML line-break tag (`<br>`, `<br/>`, `<br />`, any ASCII case, no attributes).
    static func isLineBreakTag(_ bytes: some Collection<UInt8>) -> Bool {
        var i = bytes.startIndex
        let end = bytes.endIndex
        guard bytes.count >= 4, bytes[i] == 0x3C else { return false }
        i = bytes.index(after: i)
        let b = bytes[i] | 0x20
        i = bytes.index(after: i)
        let r = bytes[i] | 0x20
        guard b == 0x62, r == 0x72 else { return false }
        i = bytes.index(after: i)
        while i < end, bytes[i] == 0x20 || bytes[i] == 0x09 { i = bytes.index(after: i) }
        if i < end, bytes[i] == 0x2F { i = bytes.index(after: i) }
        return i < end && bytes[i] == 0x3E && bytes.index(after: i) == end
    }

    /// The text of an autolink, which is its target too, once `mailto:` or `http://` is put before a bare address.
    private mutating func autolink(_ node: MarkdownNode, kind: Int, in document: MarkdownDocument) {
        let text = Self.string(document.source[node.range])
        let target =
            kind == 1 && !text.hasPrefix("mailto:")
            ? "mailto:" + text : kind == 2 && !text.contains(":") ? "http://" + text : text
        var linked = style
        if let uri = policy.uri(for: target) { linked.link = uri }
        verbatim(node.range, in: document, style: linked)
    }

    private mutating func verbatim(_ range: Range<Int>, in document: MarkdownDocument, style: Style) {
        // A tab in prose is drawn as one space: one byte for one, so the piece still shows its source byte for byte.
        let bytes = document.source[range]
        let text = bytes.contains(0x09) ? Self.string(bytes.map { $0 == 0x09 ? 0x20 : $0 }) : Self.string(bytes)
        // Bytes that are not UTF-8 decode to replacement characters of another length, so their offsets no longer match.
        let isVerbatim = text.utf8.count == range.count
        var piece = Piece(text: text, style: style, source: range, isVerbatim: isVerbatim)
        piece.isProse = isVerbatim && codeDepth == 0 && links.isEmpty && style.link == nil
        collected.append(piece)
    }

    private mutating func chrome(_ text: String, _ style: Style) {
        collected.append(Piece(text: text, style: style, source: nil, isVerbatim: false))
    }

    static func string(_ bytes: some Collection<UInt8>) -> String { String(decoding: bytes, as: UTF8.self) }
}

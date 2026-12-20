internal import AemiKernel

/// Wraps text to a display width: at spaces when a line has one, inside a word only when the word alone is too
/// wide. Widths are display columns (`UnicodeWidth`), so wide characters count as two.
///
/// The walk is over UTF-8 bytes: an ASCII byte followed by an ASCII byte (or the end) is a grapheme of its own,
/// one column wide, and needs no grapheme segmentation; anything else is segmented from where it starts. Lines
/// are cut at grapheme boundaries and built once, from byte ranges. For prose that is ASCII but for a few
/// characters, nearly all of it takes the fast path (roadmap 0012).
public enum TextWrap {
    /// One row of wrapped text and where it came from, so a place on the screen can be mapped back to the text (roadmap 0017).
    public struct Row: Sendable, Equatable {
        /// The row's text, exactly what ``lines(_:width:)`` returns for it.
        public var text: String
        /// The hard line it belongs to, counted from zero: a line feed ends one, and a line that wraps is several rows.
        public var line: Int
        /// The grapheme offset, within that hard line, of the row's first grapheme. A space at a break is dropped, so the next row
        /// starts one past it.
        public var offset: Int
    }

    /// The lines of `text` no wider than `width`. Line feeds end lines; tabs become four spaces.
    public static func lines(_ text: String, width: Int) -> [String] {
        var lines: [String] = []
        walk(text, width: width, build: true) { row, _, _, _ in lines.append(row) }
        return lines
    }

    /// How many rows ``lines(_:width:)`` would return and the display width of the widest, without building any of them: the same walk, so they
    /// cannot disagree, and no allocation for the rows (for layout, which only needs the size).
    public static func measure(_ text: String, width: Int) -> (rows: Int, widest: Int) {
        var rows = 0
        var widest = 0
        walk(text, width: width, build: false) { _, rowWidth, _, _ in
            rows &+= 1
            widest = Swift.max(widest, rowWidth)
        }
        return (rows, widest)
    }

    /// The same rows as ``lines(_:width:)``, each with its hard line and grapheme offset.
    ///
    /// Offsets count `Character`s of the text **as wrapped**, after tabs became four spaces, so the content a selection reads must be
    /// that text too. Each row's text is a contiguous run of its hard line's graphemes starting at `offset`.
    public static func rows(_ text: String, width: Int) -> [Row] {
        var rows: [Row] = []
        walk(text, width: width, build: true) { row, _, line, offset in
            rows.append(Row(text: row, line: line, offset: offset))
        }
        return rows
    }

    /// The text of `range` (UTF-8 offsets this walk produced) in `bytes`, built once.
    private static func slice(_ bytes: Span<UInt8>, _ range: Range<Int>) -> String {
        String(unsafeUninitializedCapacity: range.count) { buffer in
            // SAFETY: `range` lies within `bytes` (offsets the walk produced) and `buffer` holds `range.count`.
            bytes.withUnsafeBufferPointer { source in
                // An empty buffer has no base address, and then nothing to copy.
                guard let destination = buffer.baseAddress, let base = source.baseAddress else { return }
                unsafe destination.update(from: base + range.lowerBound, count: range.count)
            }
            return range.count
        }
    }

    /// The one walk the entry points share, so they cannot disagree: calls `emit` with each row, its display width, its hard line, and the
    /// grapheme offset of its first grapheme in that line. With `build` false the row's text is empty (nothing is allocated for it).
    private static func walk(_ text: String, width: Int, build: Bool, emit: (String, Int, Int, Int) -> Void) {
        let width = Swift.max(1, width)
        if text.utf8.contains(0x09) {
            return walk(text.replacing("\t", with: "    "), width: width, build: build, emit: emit)
        }
        #if !_pointerBitWidth(_32)
            if #available(macOS 26.0, iOS 26.0, tvOS 26.0, watchOS 26.0, visionOS 26.0, *) {
                walkNative(text, width: width, build: build, emit: emit)
                return
            }
        #endif
        walkPortable(text, width: width, build: build, emit: emit)
    }

    private struct SpaceMark {
        let index: String.Index
        let after: String.Index
        let width: Int
        let character: Int
    }

    private static func walkPortable(_ text: String, width: Int, build: Bool, emit: (String, Int, Int, Int) -> Void) {
        var lineStart = text.startIndex
        var lineWidth = 0
        var lastSpace: SpaceMark?
        var hardLine = 0
        var character = 0
        var lineStartCharacter = 0
        var index = text.startIndex

        func slice(_ range: Range<String.Index>) -> String { build ? String(text[range]) : "" }

        while index < text.endIndex {
            let next = text.index(after: index)
            let grapheme = text[index]
            if grapheme == "\n" {
                emit(slice(lineStart ..< index), lineWidth, hardLine, lineStartCharacter)
                (lineStart, lineWidth, lastSpace) = (next, 0, nil)
                (hardLine, character, lineStartCharacter) = (hardLine &+ 1, 0, 0)
                index = next
                continue
            }
            let characterWidth = UnicodeWidth.displayWidth(of: grapheme)
            let isSpace = grapheme == " "
            if lineWidth &+ characterWidth > width {
                if isSpace {
                    emit(slice(lineStart ..< index), lineWidth, hardLine, lineStartCharacter)
                    (lineStart, lineWidth, lastSpace) = (next, 0, nil)
                    lineStartCharacter = character &+ 1
                    character &+= 1
                    index = next
                    continue
                }
                if let space = lastSpace, space.index > lineStart {
                    emit(slice(lineStart ..< space.index), space.width, hardLine, lineStartCharacter)
                    lineStart = space.after
                    lineStartCharacter = space.character &+ 1
                    lineWidth = lineWidth &- space.width &- 1
                } else {
                    emit(slice(lineStart ..< index), lineWidth, hardLine, lineStartCharacter)
                    lineStart = index
                    lineStartCharacter = character
                    lineWidth = 0
                }
                lastSpace = nil
            }
            if isSpace { lastSpace = SpaceMark(index: index, after: next, width: lineWidth, character: character) }
            lineWidth &+= characterWidth
            index = next
            character &+= 1
        }
        emit(slice(lineStart ..< text.endIndex), lineWidth, hardLine, lineStartCharacter)
    }

    #if !_pointerBitWidth(_32)
        @available(macOS 26.0, iOS 26.0, tvOS 26.0, watchOS 26.0, visionOS 26.0, *)
        private static func walkNative(
            _ text: String,
            width: Int,
            build: Bool,
            emit: (String, Int, Int, Int) -> Void
        ) {
            let utf8 = text.utf8Span
            let bytes = utf8.span
            var characters = utf8.makeCharacterIterator()
            var lineStart = 0
            var lineWidth = 0
            var lastSpace: (offset: Int, width: Int, character: Int)?
            var offset = 0
            var hardLine = 0
            var character = 0
            var lineStartCharacter = 0

            func line(_ range: Range<Int>) -> String { build ? Self.slice(bytes, range) : "" }

            while offset < bytes.count {
                let byte = bytes[offset]
                let next: Int
                let characterWidth: Int
                let isSpace: Bool
                if byte < 0x80, byte != 0x0D, offset &+ 1 == bytes.count || bytes[offset &+ 1] < 0x80 {
                    if byte == 0x0A {
                        emit(line(lineStart ..< offset), lineWidth, hardLine, lineStartCharacter)
                        (lineStart, lineWidth, lastSpace) = (offset &+ 1, 0, nil)
                        (hardLine, character, lineStartCharacter) = (hardLine &+ 1, 0, 0)
                        offset &+= 1
                        continue
                    }
                    next = offset &+ 1
                    characterWidth = byte == 0 ? 0 : 1
                    isSpace = byte == 0x20
                } else {
                    if characters.currentCodeUnitOffset != offset { characters.reset(roundingForwardsFrom: offset) }
                    guard let grapheme = characters.next() else { break }
                    next = characters.currentCodeUnitOffset
                    if grapheme == "\n" {
                        emit(line(lineStart ..< offset), lineWidth, hardLine, lineStartCharacter)
                        (lineStart, lineWidth, lastSpace) = (next, 0, nil)
                        (hardLine, character, lineStartCharacter) = (hardLine &+ 1, 0, 0)
                        offset = next
                        continue
                    }
                    characterWidth = UnicodeWidth.displayWidth(of: grapheme)
                    isSpace = grapheme == " "
                }
                if lineWidth &+ characterWidth > width {
                    if isSpace {
                        emit(line(lineStart ..< offset), lineWidth, hardLine, lineStartCharacter)
                        (lineStart, lineWidth, lastSpace) = (next, 0, nil)
                        lineStartCharacter = character &+ 1
                        character &+= 1
                        offset = next
                        continue
                    }
                    if let space = lastSpace, space.offset > lineStart {
                        emit(line(lineStart ..< space.offset), space.width, hardLine, lineStartCharacter)
                        lineStart = space.offset &+ 1
                        lineStartCharacter = space.character &+ 1
                        lineWidth = lineWidth &- space.width &- 1
                    } else {
                        emit(line(lineStart ..< offset), lineWidth, hardLine, lineStartCharacter)
                        lineStart = offset
                        lineStartCharacter = character
                        lineWidth = 0
                    }
                    lastSpace = nil
                }
                if isSpace { lastSpace = (offset, lineWidth, character) }
                lineWidth &+= characterWidth
                offset = next
                character &+= 1
            }
            emit(line(lineStart ..< bytes.count), lineWidth, hardLine, lineStartCharacter)
        }
    #endif
}

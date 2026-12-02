import TerminalKitText
import Testing

@Suite("TextWrap Knuth-Plass optimal paragraph wrapping")
struct TextWrapOptimalTests {
    @Test func `knuth-plass produces strictly lower cubed raggedness than greedy wrapping`() {
        let prose =
            "The quick brown fox jumps over the lazy dog and then writes a very clear summary of all performance gains across the entire family."
        let width = 32
        let greedy = TextWrap.lines(prose, width: width)
        let optimal = TextWrap.linesOptimal(prose, width: width)

        func cubedBadness(_ rows: [String]) -> Int {
            guard rows.count > 1 else { return 0 }
            return rows.dropLast()
                .reduce(0) { acc, line in
                    let slack = width - UnicodeWidth.displayWidth(of: line)
                    return acc + slack * slack * slack
                }
        }

        for row in optimal {
            #expect(UnicodeWidth.displayWidth(of: row) <= width)
        }
        // Same word sequence preserved identically.
        #expect(optimal.joined(separator: " ") == greedy.joined(separator: " "))
        #expect(cubedBadness(optimal) <= cubedBadness(greedy))
        #expect(cubedBadness(optimal) < cubedBadness(greedy))
    }

    @Test func `preserves hard line breaks and falls back on overlong words`() {
        let text = "short\n\nsupercalifragilisticexpialidocious end"
        let wrapped = TextWrap.linesOptimal(text, width: 12)
        #expect(wrapped[0] == "short")
        #expect(wrapped[1] == "")
        #expect(wrapped.count >= 4)
    }
}

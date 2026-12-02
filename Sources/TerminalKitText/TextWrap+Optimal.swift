/// Knuth–Plass optimal paragraph line breaking (Donald E. Knuth & Michael F. Plass,
/// Software: Practice & Experience 1981: *Breaking Paragraphs into Lines*).
///
/// Minimizes the sum of cubed trailing slack `(width - lineWidth)^3` across all non-final lines
/// of each hard paragraph (plus a small orphan-word penalty on a 1-word final line when a balanced
/// alternative exists), eliminating ragged right edges in monospace terminal prose.
extension TextWrap {
    /// Wraps `text` to `width` columns using Knuth–Plass dynamic programming per hard line.
    ///
    /// Preserves hard line feeds (`\n`), expands tabs to 4 spaces (matching ``lines(_:width:)``),
    /// and falls back cleanly to greedy character breaking for any single word wider than `width`.
    public static func linesOptimal(_ text: String, width: Int) -> [String] {
        let width = Swift.max(1, width)
        let normalized = text.utf8.contains(0x09) ? text.replacing("\t", with: "    ") : text
        var result: [String] = []
        for hardLine in normalized.split(separator: "\n", omittingEmptySubsequences: false) {
            if hardLine.isEmpty {
                result.append("")
                continue
            }
            result.append(contentsOf: wrapParagraphOptimal(String(hardLine), width: width))
        }
        return result.isEmpty ? [""] : result
    }

    private static func wrapParagraphOptimal(_ paragraph: String, width: Int) -> [String] {
        // Split on ASCII spaces while preserving multi-word prose tokens.
        let words = paragraph.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        guard words.count > 1 else {
            return lines(paragraph, width: width)
        }
        let widths = words.map { UnicodeWidth.displayWidth(of: $0) }
        // If any individual word exceeds `width`, fall back to greedy grapheme-safe breaking.
        if widths.contains(where: { $0 > width }) {
            return lines(paragraph, width: width)
        }

        let n = words.count
        // prefix[i] = sum of word widths for words[0 ..< i].
        var prefix = [Int](repeating: 0, count: n + 1)
        for i in 0 ..< n { prefix[i + 1] = prefix[i] + widths[i] }

        // dp[i] = minimum badness to lay out words[i ..< n].
        var dp = [Int64](repeating: Int64.max / 4, count: n + 1)
        var nextBreak = [Int](repeating: n, count: n)
        dp[n] = 0

        for i in stride(from: n - 1, through: 0, by: -1) {
            var bestCost = Int64.max / 4
            var bestJ = i + 1
            for j in (i + 1) ... n {
                let wordsWidth = prefix[j] - prefix[i]
                let spaces = j - i - 1
                let lineW = wordsWidth + spaces
                if lineW > width { break }
                let slack = Int64(width - lineW)
                // Final line (`j == n`) incurs 0 raggedness slack, except a modest penalty for a
                // single-word orphan when the paragraph has > 2 words.
                let linePenalty: Int64
                if j == n {
                    linePenalty = (j - i == 1 && i > 0) ? 256 : 0
                } else {
                    linePenalty = slack * slack * slack
                }
                let total = linePenalty + dp[j]
                if total < bestCost {
                    bestCost = total
                    bestJ = j
                }
            }
            dp[i] = bestCost
            nextBreak[i] = bestJ
        }

        var output: [String] = []
        var cursor = 0
        while cursor < n {
            let end = nextBreak[cursor]
            output.append(words[cursor ..< end].joined(separator: " "))
            cursor = end
        }
        return output
    }
}

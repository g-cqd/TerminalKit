import Foundation
import Testing

@testable import TerminalKitCodecs

@Suite
struct NotificationsTests {
    @Test
    func `notify with title only produces single OSC 99 sequence`() {
        let bytes = EscapeSequences.notify(title: "Build done")
        let asString = String(bytes: bytes, encoding: .utf8) ?? ""
        #expect(asString.contains("99;i=1:d=0:p=title;Build done"))
        // Should not have body part
        #expect(!asString.contains("p=body"))
        // Single ST at end
        #expect(bytes[bytes.count - 2] == 0x1b)
        #expect(bytes[bytes.count - 1] == 0x5c)
    }

    @Test
    func `notify with title and body produces two OSC 99 sequences`() {
        let bytes = EscapeSequences.notify(title: "Alert", body: "Check logs")
        let asString = String(bytes: bytes, encoding: .utf8) ?? ""
        #expect(asString.contains("p=title;Alert"))
        #expect(asString.contains("p=body;Check logs"))
    }

    @Test
    func `notify with empty body produces title-only sequence`() {
        let bytes = EscapeSequences.notify(title: "Test", body: "")
        let asString = String(bytes: bytes, encoding: .utf8) ?? ""
        #expect(!asString.contains("p=body"))
    }

    @Test
    func `notify strips C0 and C1 control bytes to prevent OSC escape injection`() {
        let injectedTitle = "Done\u{1B}\\\u{1B}]52;c;ZXZpbA==\u{07}\u{9C}"
        let injectedBody = "Line1\n\u{1B}[31mred\u{7F}"
        let bytes = EscapeSequences.notify(title: injectedTitle, body: injectedBody)
        // Only the two framing ESC ] openings and two ESC \ terminators may contain 0x1B.
        let escCount = bytes.filter { $0 == 0x1b }.count
        #expect(escCount == 4)
        #expect(!bytes.contains(0x07))
        #expect(!bytes.contains(0x7f))
        let asString = String(bytes: bytes, encoding: .utf8) ?? ""
        #expect(!asString.contains("\u{9C}"))
    }
}

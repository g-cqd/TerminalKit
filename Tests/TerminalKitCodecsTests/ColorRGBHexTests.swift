import Testing

@testable import TerminalKitCodecs

@Suite struct ColorRGBHexTests {
    @Test func `six digits are opaque, eight carry the alpha, with or without the hash`() {
        #expect(ColorRGB(hex: "#1a2B3c") == ColorRGB(r: 0x1A, g: 0x2B, b: 0x3C))
        #expect(ColorRGB(hex: "1a2b3c") == ColorRGB(r: 0x1A, g: 0x2B, b: 0x3C))
        #expect(ColorRGB(hex: "#ff000080") == ColorRGB(r: 0xFF, g: 0, b: 0, alpha: 128.0 / 255))
        #expect(ColorRGB(hex: "00000000")?.alpha == 0)
        #expect(ColorRGB(hex: "FFFFFFFF") == ColorRGB(r: 0xFF, g: 0xFF, b: 0xFF))
    }

    @Test(arguments: [
        "", "#", "#fff", "#12345", "#1234567", "#123456789", "+fffff", "-fffff", "#12345g", "１２３４５６", "#ff 000"
    ])
    func `anything else is nil`(text: String) {
        #expect(ColorRGB(hex: text) == nil)
    }
}

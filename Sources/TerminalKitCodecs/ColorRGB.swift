internal import AemiColor
import Foundation
import TerminalKitStyle

// MARK: - ColorRGB

public struct ColorRGB: Sendable, Equatable, Hashable {
    public var r: UInt8
    public var g: UInt8
    public var b: UInt8
    public var alpha: Double

    public var color: Color { .rgb(r: r, g: g, b: b) }

    public init(r: UInt8, g: UInt8, b: UInt8, alpha: Double = 1) {
        self.r = r
        self.g = g
        self.b = b
        self.alpha = min(1, max(0, alpha))
    }

    /// From `#rrggbb`, `rrggbb`, `#rrggbbaa` or `rrggbbaa` (ASCII hex digits only); nil for anything else.
    public init?(hex: String) {
        var digits = Substring(hex)
        if digits.first == "#" { digits = digits.dropFirst() }
        let isHexDigit = { (byte: UInt8) in
            (0x30 ... 0x39).contains(byte) || (0x41 ... 0x46).contains(byte) || (0x61 ... 0x66).contains(byte)
        }
        // Six or eight digits, and no sign, which `UInt32(_:radix:)` would take.
        guard digits.utf8.count == 6 || digits.utf8.count == 8, digits.utf8.allSatisfy(isHexDigit),
            let packed = UInt32(digits, radix: 16)
        else { return nil }
        // `rrggbb` is `rrggbbff`: opaque.
        let rgba = digits.utf8.count == 6 ? packed << 8 | 0xFF : packed
        self.r = UInt8(truncatingIfNeeded: rgba >> 24)
        self.g = UInt8(truncatingIfNeeded: rgba >> 16)
        self.b = UInt8(truncatingIfNeeded: rgba >> 8)
        self.alpha = Double(rgba & 0xFF) / 255
    }

    // MARK: - HSB Init

    public init(hue: Double, saturation: Double, brightness: Double, alpha: Double = 1) {
        let h = min(1, max(0, hue))
        let s = min(1, max(0, saturation))
        let v = min(1, max(0, brightness))

        let i = Int(h * 6) % 6
        let f = h * 6 - Double(i)
        let p = v * (1 - s)
        let q = v * (1 - f * s)
        let t = v * (1 - (1 - f) * s)

        let (rd, gd, bd): (Double, Double, Double)
        switch i {
            case 0: (rd, gd, bd) = (v, t, p)
            case 1: (rd, gd, bd) = (q, v, p)
            case 2: (rd, gd, bd) = (p, v, t)
            case 3: (rd, gd, bd) = (p, q, v)
            case 4: (rd, gd, bd) = (t, p, v)
            default: (rd, gd, bd) = (v, p, q)
        }

        self.r = UInt8(min(255, max(0, rd * 255)).rounded())
        self.g = UInt8(min(255, max(0, gd * 255)).rounded())
        self.b = UInt8(min(255, max(0, bd * 255)).rounded())
        self.alpha = min(1, max(0, alpha))
    }

    // MARK: - OKLCH Init

    public init(lightness: Double, chroma: Double, hue: Double, alpha: Double = 1) {
        let rgb =
            AemiColor.OKLCH(
                lightness: min(1, max(0, lightness)),
                chroma: max(0, chroma),
                hueDegrees: hue
            )
            .rgb
        self.r = UInt8(min(255, max(0, rgb.red * 255)).rounded())
        self.g = UInt8(min(255, max(0, rgb.green * 255)).rounded())
        self.b = UInt8(min(255, max(0, rgb.blue * 255)).rounded())
        self.alpha = min(1, max(0, alpha))
    }
}

// MARK: - Codable

extension ColorRGB: Codable {
    public init(from decoder: any Decoder) throws {
        if let container = try? decoder.singleValueContainer(),
            let hex = try? container.decode(String.self),
            let color = ColorRGB(hex: hex)
        {
            self = color
            return
        }

        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.r = try container.decode(UInt8.self, forKey: .r)
        self.g = try container.decode(UInt8.self, forKey: .g)
        self.b = try container.decode(UInt8.self, forKey: .b)
        self.alpha = try container.decodeIfPresent(Double.self, forKey: .alpha) ?? 1
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        if alpha < 1 {
            let alphaInt = UInt8(min(255, max(0, alpha * 255)).rounded())
            try container.encode(String(format: "#%02x%02x%02x%02x", r, g, b, alphaInt))
        } else {
            try container.encode(String(format: "#%02x%02x%02x", r, g, b))
        }
    }

    private enum CodingKeys: String, CodingKey {
        case r
        case g
        case b
        case alpha
    }
}

// MARK: - Equatable (alpha-aware)

extension ColorRGB {
    public static func == (lhs: ColorRGB, rhs: ColorRGB) -> Bool {
        lhs.r == rhs.r && lhs.g == rhs.g && lhs.b == rhs.b && lhs.alpha == rhs.alpha
    }
}

extension ColorRGB {
    /// The RGB value of a true-colour cell colour; nil for the default or an indexed colour.
    public init?(_ color: Color) {
        guard case .rgb(let r, let g, let b) = color else { return nil }
        self.init(r: r, g: g, b: b)
    }
}

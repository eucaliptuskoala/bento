public enum ColorHarmony: String, CaseIterable {
    case complementary
    case analogous
    case triadic

    public func swatches(from color: BentoColor) -> [BentoColor] {
        let offsets: [Double]
        switch self {
        case .complementary: offsets = [180]
        case .analogous: offsets = [-30, 30]
        case .triadic: offsets = [120, 240]
        }

        let hsl = color.hsl
        return [color] + offsets.map { offset in
            BentoColor(hue: hsl.hue + offset, saturation: hsl.saturation, lightness: hsl.lightness)
        }
    }
}

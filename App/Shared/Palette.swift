import SwiftUI

/// The colors of the woodcut artwork, for light and dark.
enum Palette {
    static let ink = dynamic(0x0D2B30, 0xEDF5F4)
    static let secondaryInk = dynamic(0x476166, 0xA3B8BA)
    static let page = dynamic(0xFFFFFF, 0x000000)
    static let groupedPage = dynamic(0xEFF4F4, 0x000000)
    static let card = dynamic(0xFFFFFF, 0x16211F)
    static let line = dynamic(0xD5DFDF, 0x2C3A3C)
    /// Behind the verse of the day and search matches.
    static let highlight = dynamic(0xDDEEED, 0x12383C)
    /// The sky of the Today artwork, so the picture has no visible edge.
    static let sky = dynamic(0xCEE4E2, 0x0A232A)
    static let todayButton = dynamic(0xFFFFFF, 0x85D3D6)
    static let todayButtonInk = dynamic(0x0D2B30, 0x06232A)
    /// Text on an accent-colored button.
    static let onAccent = dynamic(0xFFFFFF, 0x06232A)

    private static func dynamic(_ light: Int, _ dark: Int) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

private nonisolated extension UIColor {
    convenience init(hex: Int) {
        self.init(
            red: CGFloat(hex >> 16 & 0xFF) / 255,
            green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

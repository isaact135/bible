import BibleKit
import SwiftUI

/// Scripture in the system serif, with added words in italics and the divine name in small capitals.
struct ScriptureText: View {
    private let text: StyledText
    private let number: Int?
    private let query: SearchQuery?
    @ScaledMetric private var size: CGFloat

    init(
        _ text: StyledText, number: Int? = nil, highlighting query: SearchQuery? = nil,
        size: CGFloat, relativeTo style: Font.TextStyle = .body
    ) {
        self.text = text
        self.number = number
        self.query = query
        _size = ScaledMetric(wrappedValue: size, relativeTo: style)
    }

    var body: some View {
        Text(attributed).lineSpacing(size * 0.3)
    }

    private var attributed: AttributedString {
        let serif = Font.system(size: size, design: .serif)
        var result = AttributedString()
        for run in text.runs {
            var part = AttributedString(run.text)
            part.font = switch run.style {
            case .plain: serif
            case .added: serif.italic()
            case .divineName: serif.smallCaps()
            }
            result += part
        }
        if let query {
            let plain = text.plain
            for range in query.ranges(in: plain) {
                if let range = Range(range, in: result) {
                    result[range].backgroundColor = Palette.highlight
                    result[range].underlineStyle = .single
                }
            }
        }
        if let number {
            var label = AttributedString("\(number)\u{2002}")
            label.font = .system(size: size * 0.65, weight: .semibold)
            label.foregroundColor = Palette.secondaryInk
            result = label + result
        }
        return result
    }
}

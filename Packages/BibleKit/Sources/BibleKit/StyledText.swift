/// Verse text split into runs, so a screen can set added words and the divine name in their own type.
public struct StyledText: Hashable, Sendable {
    public enum Style: String, Sendable {
        case plain
        /// Words the translators supplied, printed in italics.
        case added = "i"
        /// "Lord" or "God" where the Hebrew has the divine name, printed in small capitals.
        case divineName = "sc"
    }

    public struct Run: Hashable, Sendable {
        public var text: String
        public var style: Style
    }

    public let runs: [Run]

    /// The words alone, for sharing and for VoiceOver.
    public var plain: String { runs.map(\.text).joined() }

    /// Reads the `<i>` and `<sc>` tags used in translation files. Tags do not nest.
    public init(markup: String) {
        var runs: [Run] = []
        var style = Style.plain
        var rest = Substring(markup)
        while !rest.isEmpty {
            let text = rest.prefix { $0 != "<" }
            if !text.isEmpty { runs.append(Run(text: String(text), style: style)) }
            rest = rest.dropFirst(text.count)
            guard !rest.isEmpty else { break }
            let tag = rest.dropFirst().prefix { $0 != ">" }
            style = Style(rawValue: String(tag)) ?? .plain
            rest = rest.dropFirst(tag.count + 2)
        }
        self.runs = runs
    }

    private init(runs: [Run]) { self.runs = runs }

    /// Where each word after the first begins, counted in characters.
    public var wordStarts: [Int] {
        var starts: [Int] = []
        var afterSpace = false
        for (index, character) in plain.enumerated() {
            if afterSpace, character != " " { starts.append(index) }
            afterSpace = character == " "
        }
        return starts
    }

    /// These characters of the text, in the same styles.
    public func part(_ range: Range<Int>) -> StyledText {
        var start = 0
        var parts: [Run] = []
        for run in runs {
            let end = start + run.text.count
            let from = max(range.lowerBound, start), to = min(range.upperBound, end)
            if from < to {
                parts.append(Run(text: String(run.text.dropFirst(from - start).prefix(to - from)), style: run.style))
            }
            start = end
        }
        return StyledText(runs: parts)
    }
}

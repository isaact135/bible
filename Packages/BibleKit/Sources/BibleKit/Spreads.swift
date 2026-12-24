/// Divides a chapter into facing pages for a wide display, so a long chapter reads
/// left page, right page, then down to the next pair.
public enum Spreads {
    /// - Parameters:
    ///   - lengths: The length of each verse, in characters.
    ///   - pageCapacity: About how many characters fill one page.
    /// - Returns: For each spread, the verse indexes on its left and right pages.
    public static func divide(lengths: [Int], pageCapacity: Int) -> [(left: Range<Int>, right: Range<Int>)] {
        var spreads: [(left: Range<Int>, right: Range<Int>)] = []
        var start = 0
        while start < lengths.count {
            // Take up to two pages of verses, always at least one verse.
            var end = start, filled = 0
            while end < lengths.count, end == start || filled + lengths[end] <= pageCapacity * 2 {
                filled += lengths[end]
                end += 1
            }
            // Split where the two pages come closest to equal, with any extra on the left.
            var split = start, left = 0
            while split < end, left * 2 < filled {
                left += lengths[split]
                split += 1
            }
            spreads.append((start..<split, split..<end))
            start = end
        }
        return spreads
    }
}

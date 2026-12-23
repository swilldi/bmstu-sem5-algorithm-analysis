public enum SearchMode: CaseIterable {
    case first, all
}

public struct Operations: Equatable {
    public internal(set) var comparisons = 0
    public internal(set) var assignments = 0
}

public struct SearchResult {
    public internal(set) var positions: [Int] = []
    public internal(set) var preparation = Operations()
    public internal(set) var search = Operations()

    public var totalComparisons: Int {
        preparation.comparisons + search.comparisons
    }

    // Пустая строка встречается на каждой границе, включая конец.
    init(n: Int, m: Int, mode: SearchMode) {
        if m == 0 {
            positions = mode == .first ? [0] : Array(0...n)
        }
    }
}

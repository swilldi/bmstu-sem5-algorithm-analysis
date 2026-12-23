public func standardSearch(
    _ text: [Character], pattern: [Character],
    mode: SearchMode = .all
) -> SearchResult {
    let n = text.count, m = pattern.count
    var result = SearchResult(n: n, m: m, mode: mode)
    guard m > 0, m <= n else { return result }

    var i = 0
    result.search.assignments += 1
    while i <= n - m {
        var j = 0
        result.search.assignments += 1
        while j < m {
            result.search.comparisons += 1
            if text[i + j] != pattern[j] { break }
            j += 1
            result.search.assignments += 1
        }
        if j == m {
            result.positions.append(i)
            if mode == .first { return result }
        }
        i += 1
        result.search.assignments += 1
    }
    return result
}

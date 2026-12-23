public func kmpSearch(
    _ text: [Character], pattern: [Character],
    mode: SearchMode = .all
) -> SearchResult {
    let n = text.count, m = pattern.count
    var result = SearchResult(n: n, m: m, mode: mode)
    guard m > 0, m <= n else { return result }

    let pi = prefixFunction(pattern,
                            counts: &result.preparation)
    var i = 0, j = 0
    result.search.assignments += 2
    while i < n {
        result.search.comparisons += 1
        if text[i] == pattern[j] {
            i += 1
            j += 1
            result.search.assignments += 2
            if j == m {
                result.positions.append(i - m)
                if mode == .first { return result }
                j = pi[j - 1]
                result.search.assignments += 1
            }
        } else if j > 0 {
            j = pi[j - 1]
            result.search.assignments += 1
        } else {
            i += 1
            result.search.assignments += 1
        }
    }
    return result
}

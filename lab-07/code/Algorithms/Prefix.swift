func prefixFunction(
    _ pattern: [Character], counts: inout Operations
) -> [Int] {
    guard !pattern.isEmpty else { return [] }
    var pi = [0]
    var i = 1, j = 0
    counts.assignments += 3
    while i < pattern.count {
        counts.comparisons += 1
        if pattern[i] == pattern[j] {
            j += 1
            pi.append(j)
            i += 1
            counts.assignments += 3
        } else if j > 0 {
            j = pi[j - 1]
            counts.assignments += 1
        } else {
            pi.append(0)
            i += 1
            counts.assignments += 2
        }
    }
    return pi
}

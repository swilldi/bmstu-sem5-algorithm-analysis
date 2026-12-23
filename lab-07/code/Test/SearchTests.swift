import Testing
@testable import Algorithms

struct SearchTests {
    struct Example: Sendable {
        let text: String
        let pattern: String
        let positions: [Int]

        init(_ text: String, _ pattern: String, _ positions: [Int]) {
            self.text = text
            self.pattern = pattern
            self.positions = positions
        }
    }

    @Test("Позиции в двух режимах", arguments: [
        Example("", "", [0]),
        Example("", "a", []),
        Example("ab", "", [0, 1, 2]),
        Example("a", "ab", []),
        Example("abc", "abc", [0]),
        Example("abc", "d", []),
        Example("aaba", "a", [0, 1, 3]),
        Example("xxabc", "abc", [2]),
        Example("aaaaa", "aaa", [0, 1, 2]),
        Example("ababa", "aba", [0, 2]),
        Example("aaabaaab", "aab", [1, 5]),
        Example("Swift swift", "swift", [6]),
        Example("ёж🍏ёж", "ёж", [0, 3]),
        Example("e\u{301}é", "é", [0, 1]),
    ])
    func positions(_ example: Example) {
        let t = Array(example.text), p = Array(example.pattern)
        for mode in SearchMode.allCases {
            let expected = mode == .first ? Array(example.positions.prefix(1)) : example.positions
            let a = standardSearch(t, pattern: p, mode: mode)
            let b = kmpSearch(t, pattern: p, mode: mode)
            #expect(a.positions == expected)
            #expect(b.positions == expected)
            #expect(a.preparation == Operations())
            if p.isEmpty || p.count > t.count {
                #expect(a.search == Operations())
                #expect(b.preparation == Operations())
                #expect(b.search == Operations())
            }
        }
    }

    @Test("Точные значения счётчиков")
    func counters() {
        let t = Array("ababa"), p = Array("aba")
        let a = standardSearch(t, pattern: p)
        let b = kmpSearch(t, pattern: p)
        #expect(a.search == Operations(comparisons: 7, assignments: 13))
        #expect(b.preparation == Operations(comparisons: 2, assignments: 8))
        #expect(b.search == Operations(comparisons: 5, assignments: 14))
        #expect(b.totalComparisons == 7)
        let firstA = standardSearch(t, pattern: p, mode: .first)
        let firstB = kmpSearch(t, pattern: p, mode: .first)
        #expect(firstA.search == Operations(comparisons: 3, assignments: 5))
        #expect(firstB.search == Operations(comparisons: 3, assignments: 8))
        #expect(firstB.preparation == b.preparation)
    }

    @Test("Префикс-функция и переходы по ссылкам")
    func prefixes() {
        var counts = Operations()
        #expect(prefixFunction(Array("ababaca"), counts: &counts) == [0, 0, 1, 2, 3, 0, 1])
        #expect(counts == Operations(comparisons: 8, assignments: 21))
        counts = Operations()
        #expect(prefixFunction(Array("aaab"), counts: &counts) == [0, 1, 2, 0])
        #expect(counts == Operations(comparisons: 5, assignments: 13))
    }

    @Test("Лучший и худший случаи подготовки")
    func prefixBounds() {
        for m in [1, 2, 3, 6, 100] {
            var best = Operations(), worst = Operations()
            let a = Array(repeating: Character("a"), count: m)
            let b = Array(repeating: Character("b"), count: m)
            _ = prefixFunction(["a"] + b.dropFirst(), counts: &best)
            let pattern = m < 3 ? a : Array(a.dropLast()) + ["b"]
            _ = prefixFunction(pattern, counts: &worst)
            #expect(best == Operations(comparisons: m - 1, assignments: 2 * m + 1))
            #expect(worst == Operations(comparisons: max(0, 2 * m - 3),
                                        assignments: max(3 * m, 4 * m - 3)))
        }
    }

    @Test("Границы трудоёмкости достигаются при разных входных данных")
    func extremes() {
        for n in [200, 400, 600, 800, 1000] {
            let t = Array(repeating: Character("a"), count: n)
            for m in [2, 3, 6, n] {
                let w = n - m + 1
                let same = Array(t.prefix(m))
                let different = Array(repeating: Character("b"), count: m)
                let fallback = ["a"] + Array(different.dropFirst())
                let late = Array(t.prefix(n - m)) + fallback
                #expect(standardSearch(t, pattern: different).search ==
                    Operations(comparisons: w, assignments: 1 + 2 * w))
                #expect(standardSearch(t, pattern: same).search ==
                    Operations(comparisons: m * w, assignments: 1 + (m + 2) * w))
                #expect(kmpSearch(t, pattern: different).search ==
                    Operations(comparisons: n, assignments: n + 2))
                #expect(kmpSearch(t, pattern: fallback).search ==
                    Operations(comparisons: 2 * n - 1, assignments: 3 * n + 1))
                #expect(kmpSearch(late, pattern: fallback, mode: .first).search ==
                    Operations(comparisons: 2 * n - m, assignments: 2 + 3 * n - m))
                let last = Array(same.dropLast()) + ["b"]
                let result = standardSearch(Array(t.dropLast()) + ["b"], pattern: last, mode: .first)
                #expect(result.search == Operations(comparisons: m * w, assignments: 1 + (m + 1) * w))
            }
        }
    }

    @Test("Полный перебор коротких двоичных строк")
    func exhaustive() {
        func words(upTo limit: Int) -> [[Character]] {
            (0...limit).flatMap { length in
                (0..<(1 << length)).map { bits in
                    (0..<length).map { bits & (1 << $0) == 0 ? Character("a") : Character("b") }
                }
            }
        }
        let patterns = words(upTo: 4)
        for t in words(upTo: 7) {
            for p in patterns {
                let matches = (0...t.count).filter { t[$0...].starts(with: p) }
                for mode in SearchMode.allCases {
                    let expected = mode == .first ? Array(matches.prefix(1)) : matches
                    let a = standardSearch(t, pattern: p, mode: mode)
                    let b = kmpSearch(t, pattern: p, mode: mode)
                    #expect(a.positions == expected)
                    #expect(b.positions == expected)
                }
            }
        }
    }
}

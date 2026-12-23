import Algorithms
import Foundation

private struct Sample {
    let length: Int
    let left: [String]
    let right: [String]

    func arrangements(moving name: String) -> [(String, [String])] {
        [
            ("start", [name] + left + right),
            ("middle", left + [name] + right),
            ("end", left + right + [name]),
        ]
    }
}

private let samples = [
    Sample(length: 200, left: ["print"], right: ["cpuTimeNs"]),
    Sample(length: 400, left: ["matrixInit", "cpuTimeNs"], right: ["print", "cpuTimeNs"]),
    Sample(length: 600, left: ["matrixInit", "print", "cpuTimeNs"],
           right: ["matrixInit", "cpuTimeNs", "cpuTimeNs"]),
    Sample(length: 800, left: ["brute_force_search", "runTests", "print"],
           right: ["matrixInit", "countRecursive"]),
    Sample(length: 1000, left: ["brute_force_search", "matrixInit", "print", "cpuTimeNs"],
           right: ["runTests", "matrixInit", "countRecursive"]),
]

private let binary = "bin_search_1"
private let recursive = "bin_search_recursion"

// Два вхождения bin_search_recursion на каждую копию функции.
private let sharedPrefixes = [
    Sample(length: 600, left: [recursive], right: ["main02", "main02", "main02"]),
    Sample(length: 800, left: [recursive, recursive], right: [recursive, "main02", "main02"]),
    Sample(length: 1000, left: Array(repeating: recursive, count: 4), right: [recursive, "main02"]),
]

private let repetitions: [(length: Int, copies: Int, tail: [String])] = [
    (200, 1, ["main", "blackHole"]),
    (400, 2, ["runTests", "blackHole"]),
    (600, 3, ["runTests", "runTests"]),
    (800, 5, ["print", "print"]),
    (1000, 7, ["runTests"]),
]

func runStudy() throws {
    print("n\tplace\tpattern\tmode\tpositions\tstandardC\tstandardA\tprefixC\tprefixA\tkmpC\tkmpA\tblocks")
    for sample in samples {
        for (place, blocks) in sample.arrangements(moving: "main") {
            try measure(sample.length, place, blocks, words: ["static", "main", "func", "print"])
        }
    }
    for sample in sharedPrefixes {
        for (place, blocks) in sample.arrangements(moving: binary) {
            try measure(sample.length, place, blocks, words: [binary])
        }
    }
    for (length, copies, tail) in repetitions {
        let blocks = Array(repeating: recursive, count: copies) + tail
        try measure(length, "start", blocks, words: [recursive])
    }
}

private func measure(_ length: Int, _ place: String, _ blocks: [String], words: [String]) throws {
    let code = try blocks.map { name in
        try String(contentsOfFile: "data/\(name).swift", encoding: .utf8)
    }
    // Добавляем не более одной пустой строки между соседними функциями.
    let blanks = length + 1 - code.reduce(0) { $0 + $1.count }
    guard (0..<code.count).contains(blanks), code.allSatisfy({ $0.hasSuffix("}\n") }) else {
        throw CommandError(message: "Проверьте состав текста длины \(length).")
    }
    let source = code.enumerated().map { i, part in part + (i < blanks ? "\n" : "") }.joined()
    let text = Array(source.dropLast())
    for word in words {
        let pattern = Array(word)
        for mode in SearchMode.allCases {
            let a = standardSearch(text, pattern: pattern, mode: mode)
            let b = kmpSearch(text, pattern: pattern, mode: mode)
            guard !a.positions.isEmpty, a.positions == b.positions else {
                throw CommandError(message: "Ошибка поиска \(word) для n = \(text.count).")
            }
            let positions = a.positions.map(String.init).joined(separator: ",")
            let counts = [a.search, b.preparation, b.search].flatMap {
                [String($0.comparisons), String($0.assignments)]
            }
            let keys = [String(text.count), place, word, mode == .all ? "all" : "first", positions]
            print((keys + counts + [blocks.joined(separator: ",")]).joined(separator: "\t"))
        }
    }
}

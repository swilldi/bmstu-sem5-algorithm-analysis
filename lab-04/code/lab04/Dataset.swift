import Algorithms
import Foundation

enum DatasetError: Error, CustomStringConvertible {
    case invalidRow(Int, String)
    case empty

    var description: String {
        switch self {
        case .invalidRow(let line, let reason): "Строка \(line): \(reason)"
        case .empty: "Файл не содержит документов"
        }
    }
}

enum Dataset {
    static let trainingSizes = [500, 1_000, 1_500, 2_000, 2_500]
    static let validationSize = 256

    static func loadCSV(from url: URL) throws -> [Document] {
        try parseCSV(String(contentsOf: url, encoding: .utf8))
    }

    static func parseCSV(_ data: String) throws -> [Document] {
        var documents: [Document] = []
        var featureCount: Int?

        for (offset, rawLine) in data.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).enumerated() {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }

            let fields = line.split(separator: ",", omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: .whitespaces) }
            guard fields.count >= 2, let label = Label(rawValue: Int(fields[0]) ?? -1) else {
                throw DatasetError.invalidRow(offset + 1, "ожидались метка 0 или 1 и признаки")
            }

            let features = try fields.dropFirst().map { field in
                switch field {
                case "0": false
                case "1": true
                default: throw DatasetError.invalidRow(offset + 1, "признаки должны быть равны 0 или 1")
                }
            }
            guard featureCount == nil || featureCount == features.count else {
                throw DatasetError.invalidRow(offset + 1, "число признаков не совпадает с первой записью")
            }

            featureCount = features.count
            documents.append(Document(features: features, label: label))
        }

        guard !documents.isEmpty else { throw DatasetError.empty }
        return documents
    }
}

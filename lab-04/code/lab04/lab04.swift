import Algorithms
import Darwin
import Foundation

private enum CLIError: Error, CustomStringConvertible {
    case usage
    case invalidBits

    var description: String {
        switch self {
        case .usage: "Некорректная команда. Список команд доступен через --help"
        case .invalidBits: "Введите признаки строкой из 0 и 1 по числу столбцов признаков в CSV"
        }
    }
}

@main
enum Lab04 {
    static func main() {
        do {
            try run(Array(CommandLine.arguments.dropFirst()))
        } catch {
            FileHandle.standardError.write(Data("Ошибка: \(error)\n".utf8))
            exit(EXIT_FAILURE)
        }
    }

    private static func run(_ arguments: [String]) throws {
        switch arguments.first {
        case nil, "-h", "--help":
            print("""
                lab04 classify <training.csv> <признаки> [число потоков]
                lab04 benchmark <выборка.csv> <повторы> <results.json>
                """)
        case "classify":
            guard arguments.count == 3 || arguments.count == 4 else { throw CLIError.usage }
            let training = try Dataset.loadCSV(from: URL(fileURLWithPath: arguments[1]))
            let bits = arguments[2]
            guard bits.count == training[0].features.count, bits.allSatisfy({ $0 == "0" || $0 == "1" }) else {
                throw CLIError.invalidBits
            }
            let features = bits.map { $0 == "1" }
            let tree: DecisionTree
            if arguments.count == 4 {
                guard let workers = Int(arguments[3]), workers > 0 else {
                    throw AlgorithmError.invalidWorkerCount
                }
                tree = try trainParallel(training, workers: workers)
            } else {
                tree = try trainSequential(training)
            }
            print(try predict(features, using: tree).rawValue)
        case "benchmark":
            guard arguments.count == 4, let repetitions = Int(arguments[2]), repetitions > 0 else {
                throw CLIError.usage
            }
            let sample = URL(fileURLWithPath: arguments[1])
            let report = try Benchmark.run(sample: sample, repetitions: repetitions)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let destination = URL(fileURLWithPath: arguments[3])
            try encoder.encode(report).write(to: destination, options: .atomic)
            print("Результаты записаны в \(destination.path)")
        default:
            throw CLIError.usage
        }
    }
}

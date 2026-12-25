import Algorithms
import CryptoKit
import Foundation

enum BenchmarkError: Error, CustomStringConvertible {
    case invalidSampleSize(expected: Int, actual: Int)
    case inconsistentPredictions(size: Int, workers: Int)

    var description: String {
        switch self {
        case .invalidSampleSize(let expected, let actual):
            "В выборке ожидалось \(expected) записей, получено \(actual)"
        case .inconsistentPredictions(let size, let workers):
            "Предсказания различаются при N = \(size) и q = \(workers)"
        }
    }
}

struct BenchmarkReport: Encodable {
    struct Measurement: Encodable {
        let size: Int
        let workers: Int
        let samplesMS: [Double]
    }

    let logicalCores: Int
    let sampleSHA256: String
    let features: Int
    let validationSize: Int
    let functionalTestsPassed: Bool
    let measurements: [Measurement]
}

enum Benchmark {
    static func workerCounts(logicalCores: Int) -> [Int] {
        let limit = 8 * logicalCores
        var counts = [1]
        while counts.last! * 2 <= limit {
            counts.append(counts.last! * 2)
        }
        if counts.last != limit { counts.append(limit) }
        return counts
    }

    static func run(sample: URL, repetitions: Int) throws -> BenchmarkReport {
        let data = try Data(contentsOf: sample)
        let documents = try Dataset.parseCSV(String(decoding: data, as: UTF8.self))
        let expectedSampleSize = Dataset.trainingSizes.last! + Dataset.validationSize
        guard documents.count == expectedSampleSize else {
            throw BenchmarkError.invalidSampleSize(expected: expectedSampleSize, actual: documents.count)
        }
        let sampleSHA256 = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        let logicalCores = ProcessInfo.processInfo.processorCount
        let modes = [0] + workerCounts(logicalCores: logicalCores)
        let validation = Array(documents.suffix(Dataset.validationSize))
        let clock = ContinuousClock()
        var measurements: [BenchmarkReport.Measurement] = []

        for size in Dataset.trainingSizes {
            let training = Array(documents.prefix(size))
            let reference = try trainSequential(training)
            let expected = try validation.map { try predict($0.features, using: reference) }
            for workers in modes.dropFirst() {
                let tree = try trainParallel(training, workers: workers)
                let actual = try validation.map { try predict($0.features, using: tree) }
                guard actual == expected else {
                    throw BenchmarkError.inconsistentPredictions(size: size, workers: workers)
                }
            }

            var samples = Array(repeating: [Double](), count: modes.count)
            for round in 0..<repetitions {
                for offset in modes.indices {
                    let index = (round + offset) % modes.count
                    let workers = modes[index]
                    let start = clock.now
                    let tree: DecisionTree
                    if workers == 0 {
                        tree = try trainSequential(training)
                    } else {
                        tree = try trainParallel(training, workers: workers)
                    }
                    let elapsed = (clock.now - start).components
                    let milliseconds = Double(elapsed.seconds) * 1_000
                        + Double(elapsed.attoseconds) / 1e15
                    // Consume each trained model after stopping the clock.
                    guard try predict(validation[0].features, using: tree) == expected[0] else {
                        throw BenchmarkError.inconsistentPredictions(size: size, workers: workers)
                    }
                    samples[index].append(milliseconds)
                }
            }

            measurements += zip(modes, samples).map { workers, timings in
                BenchmarkReport.Measurement(size: size, workers: workers, samplesMS: timings)
            }
            print("Замеры для N = \(size) завершены")
        }

        return BenchmarkReport(
            logicalCores: logicalCores,
            sampleSHA256: sampleSHA256,
            features: documents[0].features.count,
            validationSize: Dataset.validationSize,
            functionalTestsPassed: ProcessInfo.processInfo.environment["LAB04_TESTS_PASSED"] == "1",
            measurements: measurements
        )
    }
}

import Algorithms
import Foundation

private struct Measurement: Encodable {
    let size: Int
    let count: Int
    let mode: String
    let repetition: Int
    let elapsedMS: Double
    let serviceMS: [Double]
}

private struct Report: Encodable {
    let workers: Int
    let repeats: Int
    let measurements: [Measurement]
}

func benchmark(input: URL, output: URL, repeats: Int, workers: Int) throws {
    let manager = FileManager.default
    let temp = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try manager.createDirectory(at: temp, withIntermediateDirectories: true)
    defer { try? manager.removeItem(at: temp) }
    try manager.createDirectory(at: output, withIntermediateDirectories: true)
    var measurements: [Measurement] = []
    let modes = Mode.allCases

    for size in [500, 1000, 1500, 2000, 2500] {
        let inputFile = input.appendingPathComponent("steam-\(size).csv")
        let rows = try String(contentsOf: inputFile, encoding: .utf8).split(whereSeparator: \.isNewline)
        guard rows.count == size else { throw Message("Неверный размер \(inputFile.path)") }
        var reference: Data?
        for count in (size == 1500 ? [1, 4, 8, 16] : [8]) {
            let files = Array(repeating: inputFile, count: count)
            for rep in 0...repeats {
                for index in modes.indices {
                    let mode = modes[(index + rep) % modes.count]
                    let folder = temp.appendingPathComponent(UUID().uuidString)
                    let run = try execute(mode, files: files, directory: folder, workers: workers)
                    guard run.jobs.count == count else { throw Message("Потеря заявок") }
                    for job in run.jobs {
                        let data = try Data(contentsOf: job.output)
                        if reference == nil { reference = data }
                        guard data == reference else { throw Message("Деревья различаются") }
                    }
                    try manager.removeItem(at: folder)
                    if rep == 0 { continue }
                    if size == 1500 && count == 8 && rep == 1 && mode == .pipeline {
                        try run.log().write(to: output.appendingPathComponent("events.log"),
                                            atomically: true, encoding: .utf8)
                    }
                    let totals = (0..<3).map { stage in
                        run.jobs.reduce(0.0) { sum, job in
                            let i = 2 * stage
                            return sum + (job.marks[i+1] - job.marks[i]).milliseconds
                        }
                    }
                    measurements.append(Measurement(size: size, count: count, mode: mode.rawValue,
                        repetition: rep, elapsedMS: run.elapsed.milliseconds, serviceMS: totals))
                }
            }
            print("N = \(size), заявок = \(count), повторов = \(repeats). Деревья совпадают.")
        }
    }
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    let report = Report(workers: workers, repeats: repeats, measurements: measurements)
    try encoder.encode(report).write(to: output.appendingPathComponent("results.json"), options: .atomic)
}

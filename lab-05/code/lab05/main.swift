import Algorithms
import Foundation

let help = """
lab05 pipeline|sequential|single КАТАЛОГ CSV [CSV ...]
lab05 benchmark КАТАЛОГ_CSV КАТАЛОГ_ЗАМЕРОВ ПОВТОРЫ

pipeline    — конвейер из трёх нативных потоков
sequential  — заявки по очереди с тем же параллельным обучением
single      — полностью однопоточная обработка
LAB05_WORKERS задаёт число потоков оценки признаков (по умолчанию 3).
Для каждого запуска используйте новый каталог результатов.
"""

struct Message: Error, CustomStringConvertible {
    let description: String
    init(_ text: String) { description = text }
}

do {
    let args = Array(CommandLine.arguments.dropFirst())
    let workers = Int(ProcessInfo.processInfo.environment["LAB05_WORKERS"] ?? "3") ?? 0
    if args.isEmpty || args == ["--help"] {
        print(help)
    } else if args.count >= 3, let mode = Mode(rawValue: args[0]) {
        let directory = URL(fileURLWithPath: args[1])
        let files = args.dropFirst(2).map { URL(fileURLWithPath: $0) }
        let result = try execute(mode, files: files, directory: directory, workers: workers)
        if mode == .pipeline {
            let log = result.log()
            try Data(log.utf8).write(to: directory.appendingPathComponent("events.log"), options: .withoutOverwriting)
            print(log, terminator: "")
        } else {
            print("Заявок: \(result.jobs.count). Общее время: \(result.elapsed.milliseconds) мс.")
        }
    } else if args.count == 4, args[0] == "benchmark", let repeats = Int(args[3]), repeats > 0 {
        try benchmark(input: URL(fileURLWithPath: args[1]), output: URL(fileURLWithPath: args[2]),
                      repeats: repeats, workers: workers)
    } else {
        throw Message(help)
    }
} catch {
    FileHandle.standardError.write(Data("Ошибка: \(error)\n".utf8))
    exit(1)
}

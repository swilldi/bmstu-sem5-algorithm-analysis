import Algorithms
import Foundation

struct CommandError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

@main
enum Lab07 {
    static let usage = """
    swift run lab07 [--first] ТЕКСТ ОБРАЗЕЦ
    swift run lab07 [--first] --file ПУТЬ ОБРАЗЕЦ
    swift run lab07 --study
    Без --first выводятся все вхождения, включая перекрывающиеся.
    Индексы символов начинаются с нуля. Файлы читаются в UTF-8.
    """

    static func main() {
        do {
            var args = Array(CommandLine.arguments.dropFirst())
            if args.isEmpty || args == ["--help"] || args == ["-h"] {
                print(usage)
                return
            }
            if args == ["--study"] {
                try runStudy()
                return
            }
            let mode: SearchMode = args.first == "--first" ? .first : .all
            if mode == .first { args.removeFirst() }
            guard let pattern = args.popLast() else { throw CommandError(message: usage) }
            let text: String
            if args.first == "--file" {
                guard args.count == 2 else { throw CommandError(message: usage) }
                text = try String(contentsOfFile: args[1], encoding: .utf8)
            } else if args.count == 1 {
                text = args[0]
            } else {
                throw CommandError(message: usage)
            }
            let t = Array(text), p = Array(pattern)
            print("Длина текста \(t.count), образца \(p.count)")
            show("Стандартный", standardSearch(t, pattern: p, mode: mode))
            show("КМП", kmpSearch(t, pattern: p, mode: mode))
        } catch {
            FileHandle.standardError.write(Data("Ошибка. \(error.localizedDescription)\n".utf8))
            exit(EXIT_FAILURE)
        }
    }

    static func show(_ name: String, _ result: SearchResult) {
        let search = result.search, prep = result.preparation
        print("\(name) — позиции \(result.positions)")
        print("  Сравнения символов — подготовка \(prep.comparisons), поиск \(search.comparisons), всего \(result.totalComparisons)")
        print("  Присваивания — подготовка \(prep.assignments), поиск \(search.assignments)")
    }
}

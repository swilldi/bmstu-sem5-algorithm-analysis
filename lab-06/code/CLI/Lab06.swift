import Algorithms
import Foundation

struct FlightGraph: Decodable {
    let id: Int
    let times: [[Int]]
}

private struct FlightData: Decodable {
    let graphs: [FlightGraph]
}

private enum SearchMethod: String {
    case both
    case exact
    case ant
}

private struct Options {
    var input = "data/flight-graphs.json"
    var method: SearchMethod?
    var alpha: Double?
    var evaporation: Double?
    var days: Int?
    var study = false

    init(arguments: [String]) throws {
        var arguments = arguments.makeIterator()

        func value(for option: String) throws -> String {
            guard let value = arguments.next() else {
                throw CommandError(message: "Укажите значение для \(option).")
            }
            return value
        }

        while let option = arguments.next() {
            switch option {
            case "--input":
                input = try value(for: option)
            case "--algorithm":
                let name = try value(for: option)
                guard let method = SearchMethod(rawValue: name) else {
                    throw CommandError(message: "Для --algorithm выберите both, exact или ant.")
                }
                self.method = method
            case "--alpha":
                let number = try value(for: option)
                guard let alpha = Double(number), (0...1).contains(alpha) else {
                    throw CommandError(message: "Параметр --alpha должен быть числом от 0 до 1 включительно.")
                }
                self.alpha = alpha
            case "--evaporation":
                let number = try value(for: option)
                guard let evaporation = Double(number), evaporation > 0, evaporation < 1 else {
                    throw CommandError(message: "Параметр --evaporation должен быть больше 0 и меньше 1.")
                }
                self.evaporation = evaporation
            case "--days":
                let number = try value(for: option)
                guard let days = Int(number), days >= 1 else {
                    throw CommandError(message: "Параметр --days должен быть целым числом не меньше 1.")
                }
                self.days = days
            case "--study":
                study = true
            default:
                throw CommandError(message: "Неизвестный аргумент \(option). Используйте --help.")
            }
        }

        if study, method != nil || alpha != nil || evaporation != nil || days != nil {
            throw CommandError(message: "В режиме --study можно указать только путь --input.")
        }
    }
}

private struct CommandError: LocalizedError {
    let message: String

    var errorDescription: String? { message }
}

@main
enum Lab06 {
    private static let usage = """
        swift run lab06 [--input ФАЙЛ] [--algorithm both|exact|ant]
                        [--alpha ЧИСЛО] [--evaporation ЧИСЛО] [--days ЧИСЛО]
        swift run lab06 --study [--input ФАЙЛ]

        По умолчанию читаются три графа из data/flight-graphs.json и запускаются оба метода.
        --input принимает JSON с одной матрицей или набором графов в формате исходного файла.
        Параметры одного муравьиного поиска по умолчанию равны 0.5, 0.5 и 20.
        --study сравнивает настройки муравьиного метода на всём наборе графов.
        """

    static func main() {
        let arguments = Array(CommandLine.arguments.dropFirst())
        if arguments.contains("--help") || arguments.contains("-h") {
            print(usage)
            return
        }

        do {
            let options = try Options(arguments: arguments)
            let graphs = try readGraphs(from: options.input)
            if options.study {
                try runStudy(graphs: graphs)
            } else {
                try solve(graphs: graphs, options: options)
            }
        } catch {
            FileHandle.standardError.write(Data("Ошибка. \(error.localizedDescription)\n".utf8))
            exit(EXIT_FAILURE)
        }
    }

    private static func readGraphs(from path: String) throws -> [FlightGraph] {
        let data = try Data(contentsOf: URL(fileURLWithPath: path))
        let decoder = JSONDecoder()
        if let costs = try? decoder.decode([[Int]].self, from: data) {
            return [FlightGraph(id: 1, times: costs)]
        }
        guard let input = try? decoder.decode(FlightData.self, from: data), !input.graphs.isEmpty else {
            throw CommandError(message: "Ожидается матрица целых чисел или непустой набор графов в файле \(path).")
        }
        return input.graphs
    }

    private static func solve(graphs: [FlightGraph], options: Options) throws {
        let method = options.method ?? .both
        for graph in graphs {
            print("Граф \(graph.id)")
            if method != .ant {
                let route = try exhaustiveSearch(costs: graph.times)
                printRoute(route, method: "Полный перебор")
            }
            if method != .exact {
                let route = try antColonySearch(
                    costs: graph.times,
                    alpha: options.alpha ?? 0.5,
                    evaporation: options.evaporation ?? 0.5,
                    days: options.days ?? 20
                ) { upperBound in
                    UInt64.random(in: 0..<upperBound)
                }
                printRoute(route, method: "Муравьиный алгоритм")
            }
        }
    }

    private static func printRoute(_ route: Route, method: String) {
        let cities = route.cities.map(String.init).joined(separator: " → ")
        print("\(method) — \(cities) (\(route.cost) с)")
    }
}

import Algorithms
import Foundation

private enum StudyError: LocalizedError {
    case tooFewGraphs
    case tooFewCities(Int)
    case nonSquareMatrix(Int)
    case differentArcRanges

    var errorDescription: String? {
        switch self {
        case .tooFewGraphs:
            "Для параметризации нужны минимум три графа."
        case .tooFewCities(let id):
            "В графе \(id) должно быть минимум восемь городов."
        case .nonSquareMatrix(let id):
            "Матрица времени графа \(id) должна быть квадратной."
        case .differentArcRanges:
            "Для параметризации минимальный и максимальный веса дуг должны совпадать у всех графов."
        }
    }
}

private struct StudySetting {
    let alpha: Double
    let evaporation: Double
    let days: Int

    var columns: [String] {
        [String(alpha), String(evaporation), String(days)]
    }
}

private struct StudyResult {
    let setting: StudySetting
    let graphDeviations: [Int]

    var maximumDeviation: Int {
        graphDeviations.reduce(0, max)
    }
}

func runStudy(graphs: [FlightGraph]) throws {
    let trialCount = 10
    let alphaValues = [0.0, 0.25, 0.5, 0.75, 1.0]
    let evaporationValues = [0.1, 0.3, 0.5, 0.7, 0.9]
    let dayValues = [10, 20, 50]

    guard graphs.count >= 3 else {
        throw StudyError.tooFewGraphs
    }
    let ranges = try graphs.map(arcRange)
    guard Set(ranges).count == 1 else {
        throw StudyError.differentArcRanges
    }

    let references = try graphs.map { try exhaustiveSearch(costs: $0.times) }
    var seedGenerator = SplitMix64(state: 0)
    let trialSeeds = graphs.map { _ in (0..<trialCount).map { _ in seedGenerator.next() } }

    print("Эталонные маршруты полного перебора")
    for (graph, route) in zip(graphs, references) {
        let cities = route.cities.map(String.init).joined(separator: " → ")
        print("Граф \(graph.id)\t\(route.cost) с\t\(cities)")
    }
    print()
    print("Максимальные отклонения от эталона в секундах за \(trialCount) запусков на граф")
    let graphColumns = graphs.map { "Граф \($0.id)" }
    print((["α", "ρ", "Дни"] + graphColumns + ["Весь класс"]).joined(separator: "\t"))

    var results: [StudyResult] = []
    for alpha in alphaValues {
        for evaporation in evaporationValues {
            for days in dayValues {
                let setting = StudySetting(alpha: alpha, evaporation: evaporation, days: days)
                let deviations = try graphs.indices.map { index in
                    try maximumDeviation(
                        costs: graphs[index].times,
                        referenceCost: references[index].cost,
                        setting: setting,
                        seeds: trialSeeds[index]
                    )
                }
                let result = StudyResult(setting: setting, graphDeviations: deviations)
                results.append(result)
                let columns = setting.columns + deviations.map(String.init) + [String(result.maximumDeviation)]
                print(columns.joined(separator: "\t"))
            }
        }
    }

    guard let best = results.min(by: { lhs, rhs in
        (lhs.maximumDeviation, lhs.setting.days) < (rhs.maximumDeviation, rhs.setting.days)
    }) else {
        return
    }
    print()
    print("Минимальное максимальное отклонение по классу — \(best.maximumDeviation) с.")
    print("Рекомендуемые настройки с минимальным числом дней среди настроек с таким отклонением")
    print("α\tρ\tДни")
    for result in results where result.maximumDeviation == best.maximumDeviation && result.setting.days == best.setting.days {
        print(result.setting.columns.joined(separator: "\t"))
    }
}

private func arcRange(_ graph: FlightGraph) throws -> ClosedRange<Int> {
    let count = graph.times.count
    guard count >= 8 else {
        throw StudyError.tooFewCities(graph.id)
    }
    guard graph.times.allSatisfy({ $0.count == count }) else {
        throw StudyError.nonSquareMatrix(graph.id)
    }

    var minimum = graph.times[0][1]
    var maximum = minimum
    for i in graph.times.indices {
        for j in graph.times.indices where i != j {
            minimum = min(minimum, graph.times[i][j])
            maximum = max(maximum, graph.times[i][j])
        }
    }
    return minimum...maximum
}

private func maximumDeviation(
    costs: [[Int]],
    referenceCost: Int,
    setting: StudySetting,
    seeds: [UInt64]
) throws -> Int {
    var maximum = 0
    for seed in seeds {
        var generator = SplitMix64(state: seed)
        let result = try antColonySearch(
            costs: costs, alpha: setting.alpha, evaporation: setting.evaporation, days: setting.days
        ) { upperBound in
            UInt64.random(in: 0..<upperBound, using: &generator)
        }
        maximum = max(maximum, result.cost - referenceCost)
    }
    return maximum
}

private struct SplitMix64: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58476D1CE4E5B9
        value = (value ^ (value >> 27)) &* 0x94D049BB133111EB
        return value ^ (value >> 31)
    }
}

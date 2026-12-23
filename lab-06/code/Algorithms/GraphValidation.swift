import Foundation

enum AlgorithmError: LocalizedError {
    case invalidCosts
    case invalidAntParameters
    case invalidTransition
    case invalidDraw
    case invalidPheromoneUpdate

    var errorDescription: String? {
        switch self {
        case .invalidCosts:
            "Ожидается непустая квадратная матрица с нулями на диагонали и весами от 1 до Int.max / (N − 1) вне диагонали."
        case .invalidAntParameters:
            "Коэффициент α должен лежать в диапазоне [0, 1], испарение ρ в диапазоне (0, 1), а число дней должно быть положительным."
        case .invalidTransition:
            "Некорректные данные для выбора следующего города."
        case .invalidDraw:
            "Генератор вернул билет за пределами заданного диапазона."
        case .invalidPheromoneUpdate:
            "Некорректные данные для обновления феромонов."
        }
    }
}

func validateCosts(_ costs: [[Int]]) throws {
    let cityCount = costs.count
    guard cityCount > 0 else {
        throw AlgorithmError.invalidCosts
    }

    let maximumArcCost = Int.max / max(1, cityCount - 1)
    for (from, row) in costs.enumerated() {
        guard row.count == cityCount else {
            throw AlgorithmError.invalidCosts
        }
        for (to, cost) in row.enumerated() {
            let isValid = from == to ? cost == 0 : (1...maximumArcCost).contains(cost)
            guard isValid else {
                throw AlgorithmError.invalidCosts
            }
        }
    }
}

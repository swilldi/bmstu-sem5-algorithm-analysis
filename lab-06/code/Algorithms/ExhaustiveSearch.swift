public func exhaustiveSearch(costs: [[Int]]) throws -> Route {
    try validateCosts(costs)

    let cityCount = costs.count
    var cities = Array(costs.indices)
    var bestCities = Array(repeating: 0, count: cityCount)
    var bestCost: Int?

    func visitPrefix(depth: Int, cost: Int) -> Bool {
        if depth == cityCount {
            if let bestCost, cost >= bestCost {
                return false
            }
            bestCost = cost
            return true
        }

        var improved = false
        for position in depth..<cityCount {
            cities.swapAt(depth, position)
            var nextCost = cost
            if depth > 0 {
                nextCost += costs[cities[depth - 1]][cities[depth]]
            }
            if visitPrefix(depth: depth + 1, cost: nextCost) {
                bestCities[depth] = cities[depth]
                improved = true
            }
            cities.swapAt(depth, position)
        }
        return improved
    }

    _ = visitPrefix(depth: 0, cost: 0)
    guard let bestCost else {
        preconditionFailure("Обход непустой матрицы должен найти хотя бы один маршрут")
    }
    return Route(cities: bestCities, cost: bestCost)
}

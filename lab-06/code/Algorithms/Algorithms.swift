import Foundation

public struct Route {
    public let cities: [Int]
    public let cost: Int
}

struct AntColonyState {
    let heuristic: [[Double]]
    let pheromones: [[Double]]
    let quota: Double
}

public func antColonySearch(
    costs: [[Int]],
    alpha: Double,
    evaporation: Double,
    days: Int,
    draw: (UInt64) -> UInt64
) throws -> Route {
    guard (0...1).contains(alpha), evaporation > 0, evaporation < 1, days > 0 else {
        throw AlgorithmError.invalidAntParameters
    }
    if costs.count == 1 {
        try validateCosts(costs)
        return Route(cities: [0], cost: 0)
    }

    let state = try initializeAntColony(costs: costs)
    var pheromones = state.pheromones
    var best: Route?
    for _ in 0..<days {
        var dailyRoutes: [Route] = []
        dailyRoutes.reserveCapacity(costs.count)
        for start in costs.indices {
            let route = try buildAntRoute(
                start: start, costs: costs, heuristic: state.heuristic,
                pheromones: pheromones, alpha: alpha, draw: draw
            )
            dailyRoutes.append(route)
            if let best, best.cost <= route.cost {
                continue
            }
            best = route
        }
        pheromones = try updatePheromones(
            pheromones, routes: dailyRoutes, evaporation: evaporation, quota: state.quota
        )
    }

    // Граф непустой, поэтому первый муравей первого дня задаёт лучший маршрут.
    return best!
}

func initializeAntColony(costs: [[Int]]) throws -> AntColonyState {
    try validateCosts(costs)

    let size = costs.count
    var heuristic = Array(repeating: Array(repeating: 0.0, count: size), count: size)
    var pheromones = heuristic
    var sum = 0.0
    for from in costs.indices {
        for to in costs.indices where from != to {
            let cost = Double(costs[from][to])
            heuristic[from][to] = 1 / cost
            pheromones[from][to] = 1
            sum += cost
        }
    }

    return AntColonyState(heuristic: heuristic, pheromones: pheromones, quota: sum / Double(size))
}

private func buildAntRoute(
    start: Int,
    costs: [[Int]],
    heuristic: [[Double]],
    pheromones: [[Double]],
    alpha: Double,
    draw: (UInt64) -> UInt64
) throws -> Route {
    var cities = [start]
    cities.reserveCapacity(costs.count)
    var cost = 0
    var visited = Array(repeating: false, count: costs.count)
    visited[start] = true
    var current = start

    for _ in 1..<costs.count {
        let tickets = try transitionTickets(
            heuristic: heuristic[current], pheromones: pheromones[current], visited: visited, alpha: alpha
        )
        let next = try chooseNextCity(tickets: tickets, draw: draw)
        cities.append(next)
        visited[next] = true
        cost += costs[current][next]
        current = next
    }

    return Route(cities: cities, cost: cost)
}

func transitionTickets(
    heuristic: [Double],
    pheromones: [Double],
    visited: [Bool],
    alpha: Double
) throws -> [UInt64] {
    guard heuristic.count == visited.count, pheromones.count == visited.count, (0...1).contains(alpha) else {
        throw AlgorithmError.invalidTransition
    }
    let candidates = visited.indices.filter { !visited[$0] }
    guard !candidates.isEmpty else {
        throw AlgorithmError.invalidTransition
    }

    var logWeights: [Double] = []
    logWeights.reserveCapacity(candidates.count)
    var maxLogWeight = -Double.infinity
    for city in candidates {
        let eta = heuristic[city]
        let tau = pheromones[city]
        guard eta.isFinite, eta > 0, tau.isFinite, tau > 0 else {
            throw AlgorithmError.invalidTransition
        }
        let logWeight = alpha * log(eta) + (1 - alpha) * log(tau)
        logWeights.append(logWeight)
        maxLogWeight = max(maxLogWeight, logWeight)
    }

    let scale = Double(max(1, (UInt64(1) << 32) / UInt64(candidates.count)))
    var tickets = Array(repeating: UInt64(0), count: visited.count)
    for (city, logWeight) in zip(candidates, logWeights) {
        let weight = exp(logWeight - maxLogWeight)
        // Единица сохраняет шанс перехода даже после округления веса к нулю.
        tickets[city] = UInt64(scale * weight) + 1
    }
    return tickets
}

func chooseNextCity(tickets: [UInt64], draw: (UInt64) -> UInt64) throws -> Int {
    var total: UInt64 = 0
    for count in tickets {
        let (sum, overflow) = total.addingReportingOverflow(count)
        guard !overflow else {
            throw AlgorithmError.invalidTransition
        }
        total = sum
    }
    guard total > 0 else {
        throw AlgorithmError.invalidTransition
    }

    let ticket = draw(total)
    guard ticket < total else {
        throw AlgorithmError.invalidDraw
    }
    var accumulated: UInt64 = 0
    for (city, count) in tickets.enumerated() where count > 0 {
        accumulated += count
        if ticket < accumulated {
            return city
        }
    }
    throw AlgorithmError.invalidTransition
}

func updatePheromones(
    _ pheromones: [[Double]],
    routes: [Route],
    evaporation: Double,
    quota: Double
) throws -> [[Double]] {
    let size = pheromones.count
    guard size > 1, pheromones.allSatisfy({ $0.count == size }),
          evaporation > 0, evaporation < 1, quota.isFinite, quota > 0 else {
        throw AlgorithmError.invalidPheromoneUpdate
    }

    let cities = pheromones.indices
    let remaining = 1 - evaporation
    var updated = Array(repeating: Array(repeating: 0.0, count: size), count: size)
    for from in cities {
        for to in cities where from != to {
            let concentration = pheromones[from][to]
            guard concentration.isFinite, concentration >= 0 else {
                throw AlgorithmError.invalidPheromoneUpdate
            }
            updated[from][to] = remaining * concentration
        }
    }

    for route in routes {
        guard route.cost > 0, route.cities.count == size,
              route.cities.allSatisfy(cities.contains), Set(route.cities).count == size else {
            throw AlgorithmError.invalidPheromoneUpdate
        }
        let deposit = quota / Double(route.cost)
        for (from, to) in zip(route.cities, route.cities.dropFirst()) {
            updated[from][to] += deposit
        }
    }

    for from in cities {
        for to in cities where from != to {
            guard updated[from][to].isFinite else {
                throw AlgorithmError.invalidPheromoneUpdate
            }
            updated[from][to] = max(1e-6, updated[from][to])
        }
    }
    return updated
}

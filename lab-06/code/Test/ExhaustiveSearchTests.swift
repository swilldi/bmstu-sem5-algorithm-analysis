import Testing
@testable import Algorithms

struct ExhaustiveSearchTests {
    struct Example: Sendable {
        let id: String
        let costs: [[Int]]
        let optimalRoutes: [[Int]]
        let optimalCost: Int
    }

    @Test("Полный перебор находит эталонный маршрут", arguments: [
        Example(
            id: "П1",
            costs: [[0]],
            optimalRoutes: [[0]],
            optimalCost: 0
        ),
        Example(
            id: "П2",
            costs: [[0, 9], [2, 0]],
            optimalRoutes: [[1, 0]],
            optimalCost: 2
        ),
        Example(
            id: "П3",
            costs: fourCityCosts,
            optimalRoutes: [[2, 1, 0, 3]],
            optimalCost: 6
        ),
        Example(
            id: "П4",
            costs: [[0, 1, 9], [9, 0, 1], [1, 9, 0]],
            optimalRoutes: [[0, 1, 2], [1, 2, 0], [2, 0, 1]],
            optimalCost: 2
        ),
        Example(
            id: "П5",
            costs: [[0, Int.max], [Int.max, 0]],
            optimalRoutes: [[0, 1], [1, 0]],
            optimalCost: Int.max
        ),
    ])
    func findsOptimalRoute(example: Example) throws {
        let result = try exhaustiveSearch(costs: example.costs)

        #expect(example.optimalRoutes.contains(result.cities), "\(example.id)")
        #expect(result.cost == example.optimalCost, "\(example.id)")
    }
}

let fourCityCosts = [
    [0, 20, 20, 3],
    [2, 0, 20, 20],
    [20, 1, 0, 20],
    [20, 20, 20, 0],
]

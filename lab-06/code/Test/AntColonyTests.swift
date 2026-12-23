import Testing
@testable import Algorithms

struct AntColonyTests {
    private let threeCityCosts = [[0, 2, 8], [4, 0, 5], [3, 10, 0]]
    private let quota = 32.0 / 3
    private let dailyRoutes = [
        Route(cities: [0, 1, 2], cost: 7),
        Route(cities: [1, 2, 0], cost: 8),
        Route(cities: [2, 0, 1], cost: 5),
    ]

    @Test("М1. Для одного города случайный выбор не требуется")
    func singletonNeedsNoDraw() throws {
        var draws = 0
        let result = try antColonySearch(costs: [[0]], alpha: 0.5, evaporation: 0.5, days: 2) { _ in
            draws += 1
            return 0
        }

        #expect(result.cities == [0])
        #expect(result.cost == 0)
        #expect(draws == 0)
    }

    @Test("М2. Маршрут проходит через все города, длина учитывает направления дуг")
    func returnsValidDirectedOpenRoute() throws {
        let result = try antColonySearch(costs: fourCityCosts, alpha: 0.5, evaporation: 0.5, days: 2) { _ in 0 }

        try #require(result.cities.count == fourCityCosts.count)
        try #require(Set(result.cities) == Set(fourCityCosts.indices))
        var expectedCost = 0
        for (from, to) in zip(result.cities, result.cities.dropFirst()) {
            expectedCost += fourCityCosts[from][to]
        }
        #expect(result.cost == expectedCost)
    }

    @Test("М3. Инициализация эвристики, феромона и квоты")
    func initializesAntColony() throws {
        let state = try initializeAntColony(costs: threeCityCosts)
        let expectedHeuristic: [[Double]] = [
            [0, 1.0 / 2, 1.0 / 8],
            [1.0 / 4, 0, 1.0 / 5],
            [1.0 / 3, 1.0 / 10, 0],
        ]

        try expectMatrix(state.heuristic, equals: expectedHeuristic)
        #expect(state.pheromones == [[0, 1, 1], [1, 0, 1], [1, 1, 0]])
        #expect(abs(state.quota - quota) < 1e-12)
    }

    @Test("М4. Испарение и сумма взносов по направленным дугам открытых маршрутов")
    func updatesPheromonesAfterAllRoutes() throws {
        let initial: [[Double]] = [[0, 2, 7], [11, 0, 4], [5, 13, 0]]
        let result = try updatePheromones(initial, routes: dailyRoutes, evaporation: 0.5, quota: quota)
        let expected: [[Double]] = [
            [0, 1 + quota / 7 + quota / 5, 3.5],
            [5.5, 0, 2 + quota / 7 + quota / 8],
            [2.5 + quota / 8 + quota / 5, 6.5, 0],
        ]

        try expectMatrix(result, equals: expected)
    }

    @Test("М5. Невостребованные дуги сохраняют фоновую концентрацию феромона")
    func enforcesPheromoneFloor() throws {
        let floor = 1e-6
        let initial = [[0, floor, floor], [floor, 0, floor], [floor, floor, 0]]
        let result = try updatePheromones(initial, routes: dailyRoutes, evaporation: 0.9, quota: quota)
        let remaining = 1e-7
        let expected = [
            [0, remaining + quota / 7 + quota / 5, floor],
            [floor, 0, remaining + quota / 7 + quota / 8],
            [remaining + quota / 8 + quota / 5, floor, 0],
        ]

        try expectMatrix(result, equals: expected)
    }

    @Test("М6. Число билетов учитывает эвристику и феромон")
    func combinesHeuristicAndPheromones() throws {
        let tickets = try transitionTickets(
            heuristic: [0, 1, 1.0 / 4, 1.0 / 16],
            pheromones: [0, 1.0 / 16, 1, 1],
            visited: [true, false, false, false],
            alpha: 0.5
        )

        #expect(tickets == [0, 715_827_883, 1_431_655_766, 715_827_883])
    }

    @Test("М7. Дуга с малой привлекательностью остаётся доступной")
    func preservesASelectableTicketForSmallWeight() throws {
        let tickets = try transitionTickets(
            heuristic: [0, 1, 1.0 / 4, 1e-18],
            pheromones: [0, 1e6, 1, 1e-6],
            visited: [true, false, true, false],
            alpha: 0.5
        )
        try #require(tickets == [0, 2_147_483_649, 0, 1])

        let selected = try chooseNextCity(tickets: tickets) { total in total - 1 }
        #expect(selected == 3)
    }

    @Test("М8. Рулетка учитывает границы интервалов и пропускает посещённые города")
    func choosesCityAtIntervalBoundaries() throws {
        let tickets: [UInt64] = [0, 2, 0, 5, 1]
        let choices: [(draw: UInt64, city: Int)] = [(0, 1), (1, 1), (2, 3), (6, 3), (7, 4)]
        for choice in choices {
            let city = try chooseNextCity(tickets: tickets) { total in
                #expect(total == 8)
                return choice.draw
            }
            #expect(city == choice.city, "Билет \(choice.draw)")
        }
    }

    @Test("М9. Все муравьи дня используют одну матрицу, очередной день получает обновление")
    func updatesOnlyBetweenDays() throws {
        let costs = [[0, 1, 1], [1, 0, 1], [1, 1, 0]]
        var bounds: [UInt64] = []
        _ = try antColonySearch(costs: costs, alpha: 0, evaporation: 0.5, days: 2) { total in
            bounds.append(total)
            return 0
        }
        let firstDay: [UInt64] = [
            4_294_967_298, 4_294_967_297, 4_294_967_298, 4_294_967_297, 4_294_967_298, 4_294_967_297,
        ]
        let secondDay: [UInt64] = [
            3_435_973_838, 4_294_967_297, 4_294_967_298, 4_294_967_297, 2_863_311_532, 4_294_967_297,
        ]

        #expect(bounds == firstDay + secondDay)
    }

    private func expectMatrix(_ actual: [[Double]], equals expected: [[Double]]) throws {
        try #require(actual.count == expected.count)
        for row in expected.indices {
            try #require(actual[row].count == expected[row].count)
            for column in expected[row].indices {
                #expect(abs(actual[row][column] - expected[row][column]) < 1e-12, "Элемент [\(row), \(column)]")
            }
        }
    }
}

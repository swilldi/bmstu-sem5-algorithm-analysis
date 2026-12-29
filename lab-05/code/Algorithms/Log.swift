import Foundation

extension Duration {
    public var milliseconds: Double {
        let c = components
        return Double(c.seconds) * 1000 + Double(c.attoseconds) / 1e15
    }
}

struct Statistics {
    let median: Double
    let mean: Double
    let maximum: Double

    init(_ times: [Double]) {
        let a = times.sorted()
        let n = a.count
        median = (a[(n - 1) / 2] + a[n / 2]) / 2
        mean = a.reduce(0, +) / Double(n)
        maximum = a[n - 1]
    }
}

struct Event {
    let time: Duration
    let id: Int
    let index: Int
    var device: Int { index / 2 + 1 }
    var begins: Bool { index.isMultiple(of: 2) }
}

extension Run {
    var events: [Event] {
        jobs.flatMap { job in
            job.marks.enumerated().map { Event(time: $1, id: job.id, index: $0) }
        }.sorted { ($0.time, $0.id, $0.index) < ($1.time, $1.id, $1.index) }
    }

    public func log() -> String {
        func number(_ x: Double) -> String { String(format: "%.6f", x) }
        let title = """
        ЖУРНАЛ КОНВЕЙЕРА
        Заявок: \(jobs.count)    Общее время: \(number(elapsed.milliseconds)) мс
        """
        guard !jobs.isEmpty else { return title + "\n\nНет событий.\n" }

        var rows: [[String]] = []
        var previous: Duration?
        var active: [Int: Int] = [:]
        for e in events {
            let near = previous.map { e.time - $0 <= .microseconds(100) } ?? false
            let kind = e.begins ? "начало" : "конец"
            active[e.device] = nil
            let others = active.keys.sorted().map { "ОУ\($0)/№\(active[$0]!)" }.joined(separator: ", ")
            let time = number(e.time.milliseconds) + (near ? "*" : " ")
            rows.append([time, String(e.id), String(e.device), kind, others.isEmpty ? "—" : others])
            if e.begins { active[e.device] = e.id }
            previous = e.time
        }
        let timeline = table(["Время, мс", "Заявка", "ОУ", "Событие", "Другие активные ОУ"],
                             rows, rightAligned: [0, 1, 2])
        var totals: [[String]] = []
        func summary(_ name: String, _ value: ([Duration]) -> Duration) {
            let stats = Statistics(jobs.map { value($0.marks).milliseconds })
            totals.append([name, number(stats.median), number(stats.mean), number(stats.maximum)])
        }
        summary("Система") { $0[5] - $0[0] }
        summary("Очередь 2") { $0[2] - $0[1] }
        summary("Очередь 3") { $0[4] - $0[3] }
        summary("Сумма очередей") { ($0[2] - $0[1]) + ($0[4] - $0[3]) }
        let statistics = table(["Время, мс", "Медиана", "Среднее", "Максимум"],
                               totals, rightAligned: [1, 2, 3])
        return """
        \(title)

        ОУ1 — чтение     ОУ2 — обучение     ОУ3 — запись
        \(timeline)
        * Интервал с предыдущим событием не превышает 0,1 мс.

        СТАТИСТИКА ПО ЗАЯВКАМ
        \(statistics)
        Время ожидания в очереди 1 не учитывается.

        """
    }
}

private func table(_ header: [String], _ rows: [[String]], rightAligned: Set<Int>) -> String {
    var widths = header.map(\.count)
    for row in rows {
        for i in header.indices { widths[i] = max(widths[i], row[i].count) }
    }
    // Обе таблицы занимают не менее 60 символов с учётом рамки и отступов.
    let extra = max(0, 60 - (3 * header.count + 1) - widths.reduce(0, +))
    for i in 0..<extra { widths[i % header.count] += 1 }

    func border(_ left: String, _ joint: String, _ right: String) -> String {
        let bars = widths.map { String(repeating: "─", count: $0 + 2) }
        return left + bars.joined(separator: joint) + right
    }
    func line(_ row: [String]) -> String {
        let cells = row.enumerated().map { i, cell in
            let spaces = String(repeating: " ", count: widths[i] - cell.count)
            return rightAligned.contains(i) ? spaces + cell : cell + spaces
        }
        return "│ " + cells.joined(separator: " │ ") + " │"
    }
    let top = [border("┌", "┬", "┐"), line(header), border("├", "┼", "┤")]
    return (top + rows.map(line) + [border("└", "┴", "┘")]).joined(separator: "\n")
}

@testable import Algorithms
import Foundation
import Testing

struct PipelineTests {
    private let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    private var input: URL { root.appendingPathComponent("input.csv") }

    private func prepare(_ csv: String = "0,0\n1,1\n") throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try csv.write(to: input, atomically: true, encoding: .utf8)
    }

    @Test func identicalResults() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        try prepare()
        let other = root.appendingPathComponent("other.csv")
        try "1,0\n1,1\n".write(to: other, atomically: true, encoding: .utf8)
        let tree = DecisionTree.split(feature: 0, absent: .leaf(.negative), present: .leaf(.positive))
        for mode in Mode.allCases {
            let run = try execute(mode, files: [input, other, input],
                                  directory: root.appendingPathComponent(mode.rawValue))
            #expect(run.jobs.map(\.id) == [1, 2, 3])
            #expect(Set(run.jobs.map(\.output)).count == 3)
            let trees = try run.jobs.map { try JSONDecoder().decode(DecisionTree.self, from: Data(contentsOf: $0.output)) }
            #expect(trees == [tree, .leaf(.positive), tree])
            if mode != .pipeline {
                #expect(run.events.map(\.id) == run.events.map(\.id).sorted())
            }
        }
    }

    @Test func pipelineTimingAndFIFO() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        try prepare()
        let run = try execute(.pipeline, files: Array(repeating: input, count: 64), directory: root)
        #expect(run.jobs.map(\.id) == Array(1...64))
        #expect(run.events.count == 384)
        #expect(run.events.map(\.time) == run.events.map(\.time).sorted())
        let timeline = run.log().split(separator: "\n")
            .map { $0.split(separator: "│").map(\.count) }
            .filter { $0.count == 5 }
        #expect(timeline.count == run.events.count + 1)
        #expect(Set(timeline).count == 1)
        for job in run.jobs {
            #expect(job.marks.count == 6)
            #expect(job.marks == job.marks.sorted())
            #expect(job.marks.allSatisfy { $0 >= .zero && $0 <= run.elapsed })
        }
        for (a, b) in zip(run.jobs, run.jobs.dropFirst()) {
            for i in [0, 2, 4] { #expect(a.marks[i+1] <= b.marks[i]) }
        }
    }

    @Test func emptyQueueCloses() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let run = try execute(.pipeline, files: [], directory: root)
        #expect(run.jobs.isEmpty)
        #expect(run.events.isEmpty)
        #expect(run.log().contains("Заявок: 0"))
        #expect(run.log().contains("Нет событий."))
    }

    @Test func oneRequest() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        try prepare()
        let run = try execute(.pipeline, files: [input], directory: root, workers: 1)
        #expect(run.events.map(\.index) == Array(0...5))
        #expect(run.log().contains("Сумма очередей"))
    }

    @Test func invalidCSVDoesNotBlockNextJob() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        try prepare()
        let bad = root.appendingPathComponent("bad.csv")
        try "0,2".write(to: bad, atomically: true, encoding: .utf8)
        #expect(throws: DatasetError.self) {
            try execute(.pipeline, files: [bad, input], directory: root)
        }
        #expect(!FileManager.default.fileExists(atPath: root.appendingPathComponent("tree-1.json").path))
        #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent("tree-2.json").path))
    }

    @Test func noOverwriting() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        try prepare()
        let output = root.appendingPathComponent("tree-1.json")
        try "old".write(to: output, atomically: true, encoding: .utf8)
        #expect(throws: (any Error).self) { try execute(.pipeline, files: [input], directory: root) }
        #expect(try String(contentsOf: output, encoding: .utf8) == "old")
    }

    @Test func rejectsInvalidWorkerCount() {
        #expect(throws: AlgorithmError.invalidWorkerCount) {
            try execute(.pipeline, files: [input], directory: root, workers: 0)
        }
    }

    @Test func statistics() {
        let even = Statistics([9, 3, 6, 2])
        #expect(even.median == 4.5)
        #expect(even.mean == 5)
        #expect(even.maximum == 9)
        #expect(Statistics([8, 7, 2]).median == 7)
    }
}

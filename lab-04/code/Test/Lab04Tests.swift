import Algorithms
import Testing

struct Lab04Tests {
    // Признаки по порядку — китайский, пекин, шанхай, макао, токио, япония.
    private let chinaTraining = [
        Document(features: [true, true, false, false, false, false], label: .positive),
        Document(features: [true, false, true, false, false, false], label: .positive),
        Document(features: [true, false, false, true, false, false], label: .positive),
        Document(features: [true, false, false, false, true, true], label: .negative)
    ]

    @Test func textbookExample() throws {
        let expected = DecisionTree.split(feature: 4, absent: .leaf(.positive), present: .leaf(.negative))
        let unknown = [true, false, false, false, true, true]
        for tree in try trainedTrees(chinaTraining) {
            #expect(tree == expected)
            #expect(try predict(unknown, using: tree) == .negative)
        }
    }

    @Test func onlyLastFeatureSplits() throws {
        let documents = [
            Document(features: [false, true, false], label: .negative),
            Document(features: [false, true, true], label: .positive)
        ]
        let expected = DecisionTree.split(feature: 2, absent: .leaf(.negative), present: .leaf(.positive))
        for tree in try trainedTrees(documents) {
            #expect(tree == expected)
        }
    }

    @Test func equalGainsChooseFirstFeatureDespiteRounding() throws {
        // У двух признаков одинаковый прирост, но разные ошибки округления.
        let documents = [
            Document(features: [true, false], label: .positive),
            Document(features: [false, false], label: .positive),
            Document(features: [false, false], label: .positive),
            Document(features: [true, true], label: .negative),
            Document(features: [true, true], label: .negative),
            Document(features: [true, true], label: .negative),
            Document(features: [true, false], label: .negative),
            Document(features: [true, false], label: .negative),
            Document(features: [true, false], label: .negative),
            Document(features: [false, false], label: .negative)
        ]
        for tree in try trainedTrees(documents) {
            guard case .split(let feature, _, _) = tree else {
                Issue.record("Ожидалось разбиение в корне")
                continue
            }
            #expect(feature == 0)
            #expect(try predict([false, true], using: tree) == .positive)
        }
    }

    @Test func pureNode() throws {
        let documents = [
            Document(features: [false], label: .positive),
            Document(features: [true], label: .positive)
        ]
        for tree in try trainedTrees(documents) {
            #expect(tree == .leaf(.positive))
            #expect(try predict([false], using: tree) == .positive)
        }
    }

    @Test func unsplittableNode() throws {
        let documents = [
            Document(features: [true], label: .positive),
            Document(features: [true], label: .negative)
        ]
        for tree in try trainedTrees(documents) {
            #expect(tree == .leaf(.negative))
        }
    }

    @Test func xorNeedsZeroGainSplit() throws {
        let documents = [false, true].flatMap { first in
            [false, true].map { second in
                Document(features: [first, second], label: first != second ? .positive : .negative)
            }
        }
        let trees = try trainedTrees(documents)
        for tree in trees {
            #expect(tree == trees[0])
            for document in documents {
                #expect(try predict(document.features, using: tree) == document.label)
            }
        }
    }

    @Test func majorityWithoutFeatures() throws {
        let documents = [
            Document(features: [], label: .negative),
            Document(features: [], label: .positive),
            Document(features: [], label: .positive)
        ]
        for tree in try trainedTrees(documents) {
            #expect(tree == .leaf(.positive))
        }
    }

    @Test func emptyTrainingSet() {
        #expect(throws: AlgorithmError.emptyTrainingSet) {
            try trainSequential([])
        }
        #expect(throws: AlgorithmError.emptyTrainingSet) {
            try trainParallel([], workers: 1)
        }
    }

    @Test func inconsistentFeatureCount() {
        let documents = chinaTraining + [Document(features: [true], label: .negative)]
        #expect(throws: AlgorithmError.inconsistentFeatureCount) {
            try trainSequential(documents)
        }
        #expect(throws: AlgorithmError.inconsistentFeatureCount) {
            try trainParallel(documents, workers: 2)
        }
    }

    @Test(arguments: [-1, 0])
    func invalidWorkerCount(_ workers: Int) {
        #expect(throws: AlgorithmError.invalidWorkerCount) {
            try trainParallel(chinaTraining, workers: workers)
        }
    }

    @Test func predictionRequiresFeature() {
        let tree = DecisionTree.split(feature: 0, absent: .leaf(.positive), present: .leaf(.negative))
        #expect(throws: AlgorithmError.missingFeature(0)) {
            try predict([], using: tree)
        }
    }

    private func trainedTrees(_ documents: [Document]) throws -> [DecisionTree] {
        var trees = [try trainSequential(documents)]
        for workers in [1, 2, 3, 8] {
            trees.append(try trainParallel(documents, workers: workers))
        }
        return trees
    }
}

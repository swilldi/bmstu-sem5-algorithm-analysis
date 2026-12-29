import Darwin

public enum Label: Int, Codable, Sendable {
    case negative = 0
    case positive = 1
}

public struct Document: Sendable {
    public let features: [Bool]
    public let label: Label

    public init(features: [Bool], label: Label) {
        self.features = features
        self.label = label
    }
}

public indirect enum DecisionTree: Equatable, Codable, Sendable {
    case leaf(Label)
    case split(feature: Int, absent: DecisionTree, present: DecisionTree)
}

public enum AlgorithmError: Error, Equatable, CustomStringConvertible {
    case emptyTrainingSet
    case inconsistentFeatureCount
    case invalidWorkerCount
    case missingFeature(Int)

    public var description: String {
        switch self {
        case .emptyTrainingSet: "Обучающая выборка пуста"
        case .inconsistentFeatureCount: "Число признаков в документах различается"
        case .invalidWorkerCount: "Число рабочих потоков должно быть положительным"
        case .missingFeature(let index): "Отсутствует признак с индексом \(index)"
        }
    }
}

private func validateDocuments(_ documents: [Document]) throws -> Int {
    guard let count = documents.first?.features.count else {
        throw AlgorithmError.emptyTrainingSet
    }
    guard documents.dropFirst().allSatisfy({ $0.features.count == count }) else {
        throw AlgorithmError.inconsistentFeatureCount
    }
    return count
}

public func trainSequential(_ documents: [Document]) throws -> DecisionTree {
    let count = try validateDocuments(documents)
    return try buildTree(documents, features: Array(0..<count))
}

public func trainParallel(_ documents: [Document], workers: Int) throws -> DecisionTree {
    guard workers > 0 else {
        throw AlgorithmError.invalidWorkerCount
    }
    let count = try validateDocuments(documents)
    return try buildTree(documents, features: Array(0..<count), workers: workers)
}

public func predict(_ features: [Bool], using tree: DecisionTree) throws -> Label {
    var node = tree
    var label: Label?

    while label == nil {
        switch node {
        case .leaf(let leafLabel):
            label = leafLabel
        case .split(let feature, let absent, let present):
            guard features.indices.contains(feature) else {
                throw AlgorithmError.missingFeature(feature)
            }
            node = features[feature] ? present : absent
        }
    }

    return label!
}

private func entropy(positive: Int, negative: Int) -> Double {
    if positive == 0 || negative == 0 {
        return 0
    }

    let total = Double(positive + negative)
    let p0 = Double(negative) / total
    let p1 = Double(positive) / total
    return -p0 * log2(p0) - p1 * log2(p1)
}

private func informationGain(_ documents: [Document], feature: Int, parentEntropy: Double) -> Double? {
    var absentPositive = 0, absentNegative = 0
    var presentPositive = 0, presentNegative = 0

    for document in documents {
        switch (document.features[feature], document.label) {
        case (false, .positive):
            absentPositive += 1
        case (false, .negative):
            absentNegative += 1
        case (true, .positive):
            presentPositive += 1
        case (true, .negative):
            presentNegative += 1
        }
    }

    let presentCount = presentPositive + presentNegative
    let absentCount = absentPositive + absentNegative

    guard presentCount > 0, absentCount > 0 else { return nil }

    let presentEntropy = entropy(
        positive: presentPositive,
        negative: presentNegative
    )

    let absentEntropy = entropy(
        positive: absentPositive,
        negative: absentNegative
    )

    let currentEntropy = (
        Double(presentCount) * presentEntropy +
        Double(absentCount) * absentEntropy
    ) / Double(documents.count)

    // Погрешность Double в последних разрядах может нарушить равенство приростов.
    let gain = parentEntropy - currentEntropy
    return (gain * 1e14).rounded() / 1e14
}

struct SplitCandidate: Sendable {
    let feature: Int
    let gain: Double

    func isBetter(than other: SplitCandidate?) -> Bool {
        guard let other else { return true }
        return gain > other.gain || (gain == other.gain && feature < other.feature)
    }
}

func findBestSplit(
    _ documents: [Document], features: ArraySlice<Int>, parentEntropy: Double
) -> SplitCandidate? {
    var bestCandidate: SplitCandidate?
    for feature in features {
        if let gain = informationGain(documents, feature: feature, parentEntropy: parentEntropy) {
            let candidate = SplitCandidate(feature: feature, gain: gain)
            if candidate.isBetter(than: bestCandidate) {
                bestCandidate = candidate
            }
        }
    }

    return bestCandidate
}

private func buildTree(_ documents: [Document], features: [Int], workers: Int? = nil) throws -> DecisionTree {
    let positive = documents.count { $0.label == .positive }
    let negative = documents.count - positive
    let majority: Label = positive > negative ? .positive : .negative

    if positive == 0 || negative == 0 || features.isEmpty {
        return .leaf(majority)
    }

    let parentEntropy = entropy(positive: positive, negative: negative)

    let candidate = if let workers {
        try findBestSplitParallel(documents, features: features, parentEntropy: parentEntropy, workers: workers)
    } else {
        findBestSplit(documents, features: features[...], parentEntropy: parentEntropy)
    }

    guard let best = candidate else {
        return .leaf(majority)
    }

    let feature = best.feature

    var absent: [Document] = []
    var present: [Document] = []
    for document in documents {
        if document.features[feature] {
            present.append(document)
        } else {
            absent.append(document)
        }
    }

    let remainingFeatures = features.filter { $0 != feature }
    let leftTree = try buildTree(absent, features: remainingFeatures, workers: workers)
    let rightTree = try buildTree(present, features: remainingFeatures, workers: workers)

    return .split(feature: feature, absent: leftTree, present: rightTree)
}

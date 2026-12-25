import Darwin

public enum NativeThreadError: Error, CustomStringConvertible {
    case create(Int32)
    case join(Int32)

    public var description: String {
        switch self {
        case .create(let code): "pthread_create: \(String(cString: strerror(code))) (\(code))"
        case .join(let code): "pthread_join: \(String(cString: strerror(code))) (\(code))"
        }
    }
}

private final class WorkerData {
    let documents: [Document]
    let features: ArraySlice<Int>
    let parentEntropy: Double
    var result: SplitCandidate?

    init(documents: [Document], features: ArraySlice<Int>, parentEntropy: Double) {
        self.documents = documents
        self.features = features
        self.parentEntropy = parentEntropy
    }
}

private func worker(_ pointer: UnsafeMutableRawPointer) -> UnsafeMutableRawPointer? {
    let data = Unmanaged<WorkerData>
        .fromOpaque(pointer)
        .takeRetainedValue()

    data.result = findBestSplit(
        data.documents,
        features: data.features,
        parentEntropy: data.parentEntropy
    )

    return nil
}

func findBestSplitParallel(
    _ documents: [Document], features: [Int], parentEntropy: Double, workers: Int
) throws -> SplitCandidate? {
    let size = features.count / workers
    let remainder = features.count % workers
    var start = 0
    var started: [(thread: pthread_t, data: WorkerData)] = []
    var failure: NativeThreadError?

    // запуск потоков
    for i in 0..<workers {
        let end = start + size + (i < remainder ? 1 : 0)
        let data = WorkerData(
            documents: documents, features: features[start..<end], parentEntropy: parentEntropy
        )
        let pointer = Unmanaged.passRetained(data).toOpaque()
        var thread: pthread_t?
        let status = pthread_create(&thread, nil, worker, pointer)
        guard status == 0, let thread else {
            Unmanaged<WorkerData>.fromOpaque(pointer).release()
            failure = .create(status)
            break
        }
        started.append((thread, data))
        start = end
    }

    // Даже при ошибке запуска нужно дождаться всех уже созданных потоков.
    // ожидание завершения
    for (thread, _) in started {
        let status = pthread_join(thread, nil)
        if status != 0 && failure == nil {
            failure = .join(status)
        }
    }
    if let failure { throw failure }

    // выбор из локальных максимумов
    var best: SplitCandidate?
    for (_, data) in started {
        if let candidate = data.result, candidate.isBetter(than: best) {
            best = candidate
        }
    }
    return best
}

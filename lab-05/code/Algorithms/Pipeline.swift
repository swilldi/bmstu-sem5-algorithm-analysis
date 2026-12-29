import Darwin
import Foundation

public enum Mode: String, CaseIterable, Sendable {
    case single, sequential, pipeline
}

public struct Job: Sendable {
    public let id: Int
    public let input: URL
    public let output: URL
    public fileprivate(set) var marks: [Duration] = []
    fileprivate var documents: [Document] = []
    fileprivate var tree: DecisionTree?
    fileprivate var failure: Error?

    public static func generate(files: [URL], directory: URL) -> [Job] {
        files.enumerated().map { offset, url in
            Job(id: offset + 1, input: url,
                output: directory.appendingPathComponent("tree-\(offset + 1).json"))
        }
    }
}

public struct Run: Sendable {
    public let jobs: [Job]
    public let elapsed: Duration
}

// Один производитель и один потребитель. Всё изменяемое состояние защищает mutex.
private final class Queue: @unchecked Sendable {
    // Адрес мьютекса POSIX должен оставаться постоянным.
    private let mutex: UnsafeMutablePointer<pthread_mutex_t>
    private var storage: [Job?] = []
    private var head = 0
    private var closed = false

    init() throws {
        let mutex = UnsafeMutablePointer<pthread_mutex_t>.allocate(capacity: 1)
        let mutexStatus = pthread_mutex_init(mutex, nil)
        guard mutexStatus == 0 else {
            mutex.deallocate()
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(mutexStatus))
        }
        self.mutex = mutex
    }

    deinit {
        pthread_mutex_destroy(mutex)
        mutex.deallocate()
    }

    func put(_ job: Job) {
        pthread_mutex_lock(mutex)
        storage.append(job)
        pthread_mutex_unlock(mutex)
    }

    func take() -> Job? {
        pthread_mutex_lock(mutex)
        while head == storage.count && !closed {
            pthread_mutex_unlock(mutex)
            sched_yield()
            pthread_mutex_lock(mutex)
        }
        defer { pthread_mutex_unlock(mutex) }
        guard head < storage.count else { return nil }
        let job = storage[head]
        storage[head] = nil
        head += 1
        return job
    }

    func close() {
        pthread_mutex_lock(mutex)
        closed = true
        pthread_mutex_unlock(mutex)
    }
}

private enum Stage: Int, CaseIterable {
    case read, train, write

    func process(_ job: inout Job, workers: Int) throws {
        switch self {
        case .read:
            job.documents = try Dataset.loadCSV(from: job.input)
        case .train:
            job.tree = workers == 0
                ? try trainSequential(job.documents)
                : try trainParallel(job.documents, workers: workers)
            job.documents = []
        case .write:
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            try encoder.encode(job.tree!).write(to: job.output, options: .withoutOverwriting)
            job.tree = nil
        }
    }
}

private final class Device: Sendable {
    let stage: Stage
    let input: Queue
    let output: Queue
    let workers: Int
    let start: ContinuousClock.Instant

    init(_ stage: Stage, _ queues: [Queue], _ workers: Int, _ start: ContinuousClock.Instant) {
        self.stage = stage
        input = queues[stage.rawValue]
        output = queues[stage.rawValue + 1]
        self.workers = workers
        self.start = start
    }

    func run() {
        defer { output.close() }
        while var job = input.take() {
            job.marks.append(start.duration(to: .now))
            if job.failure == nil {
                do {
                    try stage.process(&job, workers: workers)
                } catch {
                    job.failure = error
                }
            }
            job.marks.append(start.duration(to: .now))
            output.put(job)
        }
    }

    func launch() throws -> pthread_t {
        let pointer = Unmanaged.passRetained(self).toOpaque()
        var thread: pthread_t?
        let status = pthread_create(&thread, nil, { pointer in
            Unmanaged<Device>.fromOpaque(pointer).takeRetainedValue().run()
            return nil
        }, pointer)
        guard status == 0, let thread else {
            Unmanaged<Device>.fromOpaque(pointer).release()
            throw NativeThreadError.create(status)
        }
        return thread
    }
}

private func pipeline(_ jobs: [Job], workers: Int) throws -> Run {
    // создание очередей
    let queues = try (0...3).map { _ in try Queue() }
    for job in jobs { queues[0].put(job) }
    queues[0].close()

    // создание потоков
    var threads: [pthread_t] = []
    var failure: Error?
    let start = ContinuousClock.now
    do {
        for stage in Stage.allCases {
            let device = Device(stage, queues, workers, start)
            threads.append(try device.launch())
        }
    } catch {
        // Запущенные ОУ образуют начало конвейера с неограниченными очередями.
        failure = error
    }

    // ожидание завершения потоков
    for thread in threads {
        let status = pthread_join(thread, nil)
        if status != 0 && failure == nil { failure = NativeThreadError.join(status) }
    }

    // получение результатов
    let elapsed = start.duration(to: .now)
    if let failure { throw failure }

    var finished: [Job] = []
    while let job = queues[3].take() {
        if let error = job.failure { throw error }
        finished.append(job)
    }
    return Run(jobs: finished, elapsed: elapsed)
}

private func sequential(_ jobs: [Job], workers: Int) throws -> Run {
    var finished: [Job] = []
    let start = ContinuousClock.now
    for var job in jobs {
        for stage in Stage.allCases {
            job.marks.append(start.duration(to: .now))
            try stage.process(&job, workers: workers)
            job.marks.append(start.duration(to: .now))
        }
        finished.append(job)
    }
    return Run(jobs: finished, elapsed: start.duration(to: .now))
}

public func execute(_ mode: Mode, files: [URL], directory: URL, workers: Int = 3) throws -> Run {
    guard workers > 0 else { throw AlgorithmError.invalidWorkerCount }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let jobs = Job.generate(files: files, directory: directory)
    switch mode {
    case .pipeline: return try pipeline(jobs, workers: workers)
    case .sequential: return try sequential(jobs, workers: workers)
    case .single: return try sequential(jobs, workers: 0)
    }
}

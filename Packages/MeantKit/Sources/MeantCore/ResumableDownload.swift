import CryptoKit
import Foundation

/// Скачивает большой файл порциями на диск и после обрыва продолжает с того же места.
///
/// Модель весит 2,7 ГБ: начинать её заново из-за секундного обрыва нельзя. Недокачанная часть остаётся в `partial`
/// и подхватывается даже после перезапуска приложения.
public final class ResumableDownload: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    // Инвариант для @unchecked Sendable: `state` читается и меняется только в последовательной очереди делегата `queue`.
    private struct State {
        var handle: FileHandle?
        var received: Int64 = 0
        var continuation: CheckedContinuation<Void, any Error>?
        var failure: (any Error)?
        var lastReport = ContinuousClock.now
    }

    private let url: URL
    private let partial: URL
    private let expected: Int64
    private let progress: @Sendable (Double) -> Void
    private let queue: OperationQueue
    private let configuration: URLSessionConfiguration
    private var state = State()

    public init(url: URL, partial: URL, expected: Int64, configuration: URLSessionConfiguration = .default,
                progress: @escaping @Sendable (Double) -> Void = { _ in }) {
        self.url = url
        self.partial = partial
        self.expected = expected
        self.progress = progress
        self.configuration = configuration
        queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1
    }

    /// - Parameter attempts: сколько обрывов подряд без единого нового байта терпеть.
    public func run(attempts: Int = 6, pause: Duration = .seconds(2)) async throws {
        var idle = 0
        while Self.size(of: partial) != expected {
            try Task.checkCancellation()
            if Self.size(of: partial) > expected { try? FileManager.default.removeItem(at: partial) }
            let before = Self.size(of: partial)
            do {
                try await once(from: before)
            } catch {
                try Task.checkCancellation()
                idle = Self.size(of: partial) > before ? 0 : idle + 1
                if idle >= attempts { throw error }
                try await Task.sleep(for: pause)
            }
        }
        progress(1)
    }

    private func once(from offset: Int64) async throws {
        if !FileManager.default.fileExists(atPath: partial.path) { FileManager.default.createFile(atPath: partial.path, contents: nil) }
        let handle = try FileHandle(forWritingTo: partial)
        try handle.seekToEnd()
        var request = URLRequest(url: url, timeoutInterval: 30)
        if offset > 0 { request.setValue("bytes=\(offset)-", forHTTPHeaderField: "Range") }
        let session = URLSession(configuration: configuration, delegate: self, delegateQueue: queue)
        defer { session.finishTasksAndInvalidate() }
        let task = session.dataTask(with: request)
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                queue.addOperation { [self] in
                    state = State(handle: handle, received: offset, continuation: continuation)
                    task.resume()
                }
            }
        } onCancel: {
            task.cancel()
        }
    }

    public func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                           completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        switch (response as? HTTPURLResponse)?.statusCode {
        case 206: break
        case 200:
            // Сервер не умеет продолжать и отдаёт файл сначала.
            try? state.handle?.truncate(atOffset: 0)
            state.received = 0
        default:
            state.failure = URLError(.badServerResponse)
            completionHandler(.cancel)
            return
        }
        completionHandler(.allow)
    }

    public func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        do {
            try state.handle?.write(contentsOf: data)
        } catch {
            // Кончилось место на диске: повторять бесполезно, отдаём причину.
            state.failure = error
            dataTask.cancel()
            return
        }
        state.received += Int64(data.count)
        if ContinuousClock.now - state.lastReport > .milliseconds(200) {
            state.lastReport = .now
            progress(Double(state.received) / Double(max(1, expected)))
        }
    }

    public func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        try? state.handle?.close()
        let continuation = state.continuation
        let failure = state.failure ?? error
        state = State()
        if let failure { continuation?.resume(throwing: failure) } else { continuation?.resume() }
    }

    static func size(of file: URL) -> Int64 {
        ((try? FileManager.default.attributesOfItem(atPath: file.path))?[.size] as? NSNumber)?.int64Value ?? 0
    }

    /// Контрольная сумма большого файла без загрузки его в память.
    @concurrent public static func sha256(of file: URL) async throws -> String {
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 4 << 20), !chunk.isEmpty {
            try Task.checkCancellation()
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}

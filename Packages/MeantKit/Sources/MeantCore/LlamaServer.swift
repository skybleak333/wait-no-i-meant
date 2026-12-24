import Foundation
import Synchronization

/// Локальная модель в отдельном процессе llama-server.
///
/// Отдельный процесс выбран намеренно: whisper.cpp и llama.cpp несут разные версии ggml и в одном
/// процессе конфликтуют; падение модели не роняет приложение; память возвращается системе целиком.
/// Сервер слушает только 127.0.0.1 со случайным ключом и без веб-интерфейса.
public actor LlamaServer {
    public struct Configuration: Sendable {
        public var executable: URL
        public var model: URL
        /// 12 288 токенов хватает на 20 минут речи вместе с инструкцией и ответом.
        public var contextSize: Int = 12_288
        /// Через сколько секунд простоя выгрузить модель из памяти. Процесс остаётся и поднимет её сам.
        public var idleSleepSeconds: Int = 600
        public var logFile: URL?
        public var pidFile: URL?
        /// Ускорение копированием: ответ во многом повторяет речь, n-граммы из запроса угадываются.
        public var speculativeNgrams: Bool = true

        public init(executable: URL, model: URL) {
            self.executable = executable
            self.model = model
        }
    }

    public enum State: Sendable, Equatable { case stopped, starting, ready, failed(String) }

    private let configuration: Configuration
    private var process: Process?
    private var port: Int = 0
    private let apiKey = UUID().uuidString
    private var startTask: Task<Void, any Error>?
    public private(set) var state: State = .stopped

    public init(configuration: Configuration) {
        self.configuration = configuration
    }

    public var baseURL: URL { URL(string: "http://127.0.0.1:\(port)/v1/")! }
    public var key: String { apiKey }

    /// Запускает сервер и ждёт загрузки модели. Повторные вызовы ждут тот же запуск.
    public func start() async throws {
        if case .ready = state, process?.isRunning == true { return }
        if let startTask { return try await startTask.value }
        let task = Task { try await launch() }
        startTask = task
        defer { startTask = nil }
        do {
            try await task.value
            state = .ready
        } catch {
            state = .failed(error.localizedDescription)
            stopProcess()
            throw error
        }
    }

    public func stop() {
        stopProcess()
        state = .stopped
    }

    private func launch() async throws {
        guard FileManager.default.fileExists(atPath: configuration.model.path) else { throw LanguageModelError.modelMissing }
        state = .starting
        Self.killStale(pidFile: configuration.pidFile, executable: configuration.executable)
        port = try Self.freePort()

        let process = Process()
        var arguments = [
            "--model", configuration.model.path,
            "--host", "127.0.0.1", "--port", String(port),
            "--api-key", apiKey,
            "--ctx-size", String(configuration.contextSize),
            "--parallel", "1",
            "--flash-attn", "on",
            // Кэш контекста в 8 битах: 0,9 ГБ вместо 2,4 ГБ при 16 битах на 16 384 токенах.
            "--cache-type-k", "q8_0", "--cache-type-v", "q8_0",
            "--no-webui",
            "--no-chat-input-special",
            "--reasoning", "off",
            "--jinja",
            "--sleep-idle-seconds", String(configuration.idleSleepSeconds),
            "--cache-ram", "512",
            "--threads", String(max(2, ProcessInfo.processInfo.activeProcessorCount / 2)),
            "--log-disable",
        ]
        if configuration.speculativeNgrams {
            arguments += ProcessInfo.processInfo.environment["MEANT_SPEC"].map { $0.split(separator: " ").map(String.init) }
                ?? ["--spec-type", "ngram-simple", "--spec-ngram-simple-size-n", "3", "--spec-ngram-simple-size-m", "12"]
        }
        // Сторож: сервер живёт, только пока жив родитель. Если приложение убили, модель не останется в памяти.
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", Self.watchdog, configuration.executable.path] + arguments
        var environment = ProcessInfo.processInfo.environment
        environment["LLAMA_OFFLINE"] = "1"
        process.environment = environment
        if let logFile = configuration.logFile {
            try? FileManager.default.createDirectory(at: logFile.deletingLastPathComponent(), withIntermediateDirectories: true)
            FileManager.default.createFile(atPath: logFile.path, contents: nil)
            let handle = try FileHandle(forWritingTo: logFile)
            process.standardOutput = handle
            process.standardError = handle
        } else {
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
        }
        process.terminationHandler = { [weak self] _ in
            Task { await self?.processExited() }
        }
        try process.run()
        self.process = process
        if let pidFile = configuration.pidFile {
            try? "\(process.processIdentifier)".write(to: pidFile, atomically: true, encoding: .utf8)
        }
        try await waitUntilHealthy(timeout: .seconds(90))
    }

    private func waitUntilHealthy(timeout: Duration) async throws {
        let deadline = ContinuousClock.now + timeout
        let url = URL(string: "http://127.0.0.1:\(port)/health")!
        var request = URLRequest(url: url, timeoutInterval: 2)
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        while ContinuousClock.now < deadline {
            guard process?.isRunning == true else { throw LanguageModelError.serverFailed(lastLogLine() ?? "process exited") }
            if let (_, response) = try? await URLSession.shared.data(for: request),
               (response as? HTTPURLResponse)?.statusCode == 200 {
                return
            }
            try await Task.sleep(for: .milliseconds(80))
        }
        throw LanguageModelError.serverFailed("timeout")
    }

    private func processExited() {
        if case .ready = state { state = .stopped }
        process = nil
    }

    private func stopProcess() {
        process?.terminationHandler = nil
        process?.terminate()
        process = nil
        if let pidFile = configuration.pidFile { try? FileManager.default.removeItem(at: pidFile) }
    }

    private func lastLogLine() -> String? {
        guard let logFile = configuration.logFile, let text = try? String(contentsOf: logFile, encoding: .utf8) else { return nil }
        return text.split(separator: "\n").last { $0.localizedCaseInsensitiveContains("error") }.map(String.init)
            ?? text.split(separator: "\n").last.map(String.init)
    }

    static let watchdog = """
    trap 'kill $child 2>/dev/null; exit 0' TERM INT HUP
    "$0" "$@" &
    child=$!
    parent=$PPID
    while kill -0 "$parent" 2>/dev/null && kill -0 "$child" 2>/dev/null; do sleep 1; done
    kill "$child" 2>/dev/null
    wait "$child"
    """

    /// После аварийного завершения приложения сервер мог остаться жить. Убиваем его, только если PID
    /// по-прежнему принадлежит нашему исполняемому файлу.
    static func killStale(pidFile: URL?, executable: URL) {
        guard let pidFile, let text = try? String(contentsOf: pidFile, encoding: .utf8),
              let pid = Int32(text.trimmingCharacters(in: .whitespacesAndNewlines)), pid > 1 else { return }
        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        if length > 0, String(cString: buffer) == executable.resolvingSymlinksInPath().path {
            kill(pid, SIGTERM)
        }
        try? FileManager.default.removeItem(at: pidFile)
    }

    static func freePort() throws -> Int {
        let socketFD = socket(AF_INET, SOCK_STREAM, 0)
        guard socketFD >= 0 else { throw LanguageModelError.serverFailed("socket") }
        defer { close(socketFD) }
        var address = sockaddr_in()
        address.sin_family = sa_family_t(AF_INET)
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        address.sin_port = 0
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        let bound = withUnsafeMutablePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(socketFD, $0, length) == 0 && getsockname(socketFD, $0, &length) == 0
            }
        }
        guard bound else { throw LanguageModelError.serverFailed("port") }
        return Int(UInt16(bigEndian: address.sin_port))
    }

    /// Клиент, который сам поднимет сервер перед запросом.
    public nonisolated func client(name: String) -> LocalModelClient { LocalModelClient(server: self, name: name) }
}

/// Клиент к собственному llama-server: адрес и ключ появляются только после запуска.
public struct LocalModelClient: LanguageModel {
    public let server: LlamaServer
    public let name: String

    public func prepare() async throws { try await server.start() }

    public func stream(_ messages: [ChatMessage], options: GenerationOptions) -> AsyncThrowingStream<LanguageModelEvent, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await server.start()
                    let client = OpenAICompatibleClient(name: name, baseURL: await server.baseURL, apiKey: await server.key,
                                                        model: "local", supportsGrammar: true,
                                                        extraBody: ["cache_prompt": true, "n_keep": -1])
                    for try await event in client.stream(messages, options: options) { continuation.yield(event) }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

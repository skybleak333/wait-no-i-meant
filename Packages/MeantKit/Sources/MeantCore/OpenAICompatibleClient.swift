import Foundation

/// Клиент Chat Completions с потоковой выдачей: llama-server, Ollama, LM Studio, OpenAI, Groq, OpenRouter
/// и любой другой сервис с тем же API.
public struct OpenAICompatibleClient: LanguageModel {
    public var name: String
    public var baseURL: URL
    public var apiKey: String?
    public var model: String
    /// Дополнительные поля запроса, например выключение размышлений.
    public var extraBody: [String: any Sendable]
    public var supportsGrammar: Bool
    private let session: URLSession
    private let prepareHook: (@Sendable () async throws -> Void)?

    public init(name: String, baseURL: URL, apiKey: String?, model: String, supportsGrammar: Bool = false,
                extraBody: [String: any Sendable] = [:], prepare: (@Sendable () async throws -> Void)? = nil) {
        self.name = name
        self.baseURL = baseURL
        self.apiKey = apiKey
        self.model = model
        self.supportsGrammar = supportsGrammar
        self.extraBody = extraBody
        self.prepareHook = prepare
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 120
        configuration.urlCache = nil
        session = URLSession(configuration: configuration)
    }

    public func prepare() async throws { try await prepareHook?() }

    public func stream(_ messages: [ChatMessage], options: GenerationOptions) -> AsyncThrowingStream<LanguageModelEvent, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await prepare()
                    var request = URLRequest(url: baseURL.appending(path: "chat/completions"))
                    request.httpMethod = "POST"
                    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                    if let apiKey, !apiKey.isEmpty { request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization") }
                    var body: [String: Any] = [
                        "model": model,
                        "messages": messages.map { ["role": $0.role.rawValue, "content": $0.content] },
                        "stream": true,
                        "stream_options": ["include_usage": true],
                        "temperature": options.temperature,
                        "max_tokens": options.maxTokens,
                    ]
                    if supportsGrammar, let grammar = options.grammar { body["grammar"] = grammar }
                    for (key, value) in extraBody { body[key] = value }
                    request.httpBody = try JSONSerialization.data(withJSONObject: body)

                    let (bytes, response) = try await session.bytes(for: request)
                    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                    guard status == 200 else {
                        var text = ""
                        for try await line in bytes.lines { text += line; if text.count > 500 { break } }
                        throw LanguageModelError.http(status, String(text.prefix(300)))
                    }
                    var stats = GenerationStats()
                    for try await line in bytes.lines {
                        guard line.hasPrefix("data:") else { continue }
                        let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
                        if payload == "[DONE]" { break }
                        guard let data = payload.data(using: .utf8),
                              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { continue }
                        if let choices = json["choices"] as? [[String: Any]],
                           let delta = choices.first?["delta"] as? [String: Any],
                           let content = delta["content"] as? String, !content.isEmpty {
                            continuation.yield(.text(content))
                        }
                        if let usage = json["usage"] as? [String: Any] {
                            stats.promptTokens = usage["prompt_tokens"] as? Int
                            stats.outputTokens = usage["completion_tokens"] as? Int
                            stats.cachedTokens = (usage["prompt_tokens_details"] as? [String: Any])?["cached_tokens"] as? Int
                        }
                        if let timings = json["timings"] as? [String: Any] {
                            if let cached = timings["cache_n"] as? Int { stats.cachedTokens = cached }
                            stats.tokensPerSecond = timings["predicted_per_second"] as? Double
                            stats.promptTokensPerSecond = timings["prompt_per_second"] as? Double
                            stats.draftAccepted = timings["draft_n_accepted"] as? Int
                            stats.draftTotal = timings["draft_n"] as? Int
                        }
                    }
                    continuation.yield(.finished(stats))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

/// Anthropic Messages API.
public struct AnthropicClient: LanguageModel {
    public var name: String { "Anthropic \(model)" }
    public var apiKey: String
    public var model: String
    private let session = URLSession(configuration: .ephemeral)

    public init(apiKey: String, model: String) {
        self.apiKey = apiKey
        self.model = model
    }

    public func prepare() async throws {}

    public func stream(_ messages: [ChatMessage], options: GenerationOptions) -> AsyncThrowingStream<LanguageModelEvent, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    var request = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
                    request.httpMethod = "POST"
                    request.setValue("application/json", forHTTPHeaderField: "content-type")
                    request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
                    request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
                    let system = messages.filter { $0.role == .system }.map(\.content).joined(separator: "\n\n")
                    let body: [String: Any] = [
                        "model": model,
                        "max_tokens": options.maxTokens,
                        "stream": true,
                        "system": [["type": "text", "text": system, "cache_control": ["type": "ephemeral"]]],
                        "messages": messages.filter { $0.role != .system }.map { ["role": $0.role.rawValue, "content": $0.content] },
                    ]
                    request.httpBody = try JSONSerialization.data(withJSONObject: body)
                    let (bytes, response) = try await session.bytes(for: request)
                    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                    guard status == 200 else {
                        var text = ""
                        for try await line in bytes.lines { text += line; if text.count > 500 { break } }
                        throw LanguageModelError.http(status, String(text.prefix(300)))
                    }
                    var stats = GenerationStats()
                    for try await line in bytes.lines {
                        guard line.hasPrefix("data:"), let data = line.dropFirst(5).data(using: .utf8),
                              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { continue }
                        switch json["type"] as? String {
                        case "content_block_delta":
                            if let delta = json["delta"] as? [String: Any], let text = delta["text"] as? String {
                                continuation.yield(.text(text))
                            }
                        case "message_start":
                            let usage = (json["message"] as? [String: Any])?["usage"] as? [String: Any]
                            stats.promptTokens = usage?["input_tokens"] as? Int
                            stats.cachedTokens = usage?["cache_read_input_tokens"] as? Int
                        case "message_delta":
                            stats.outputTokens = (json["usage"] as? [String: Any])?["output_tokens"] as? Int
                        case "error":
                            throw LanguageModelError.http(0, String(describing: json["error"] ?? ""))
                        default: break
                        }
                    }
                    continuation.yield(.finished(stats))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

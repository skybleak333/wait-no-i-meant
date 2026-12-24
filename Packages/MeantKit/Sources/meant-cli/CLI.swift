import Foundation
import MeantCore
import MeantSpeech

@main
struct CLI {
    static func main() async {
        var arguments = Array(CommandLine.arguments.dropFirst())
        guard let command = arguments.first else { return usage() }
        arguments.removeFirst()
        do {
            switch command {
            case "rewrite": try await Commands.rewrite(Options(arguments))
            case "transcribe": try await Commands.transcribe(Options(arguments))
            case "pipeline": try await Commands.pipeline(Options(arguments))
            case "eval": try await Evaluation.run(Options(arguments))
            default: usage()
            }
        } catch {
            FileHandle.standardError.write(Data("error: \(error.localizedDescription)\n".utf8))
            exit(1)
        }
        exit(0)
    }

    static func usage() {
        print("""
        meant-cli rewrite [--mode claudeCode] [--lang en] [--kind text] (--text "…" | --file path)
        meant-cli transcribe <audio> [--lang ru] [--realtime]
        meant-cli pipeline <audio> [--mode …] [--realtime]
        meant-cli eval <cases.json> [--audio-dir dir] [--only id,id] [--out results.json]
        """)
    }
}

struct Options {
    var positional: [String] = []
    var values: [String: String] = [:]
    var flags: Set<String> = []

    init(_ arguments: [String]) {
        var index = 0
        while index < arguments.count {
            let argument = arguments[index]
            if argument.hasPrefix("--") {
                let key = String(argument.dropFirst(2))
                if index + 1 < arguments.count, !arguments[index + 1].hasPrefix("--") {
                    values[key] = arguments[index + 1]
                    index += 2
                } else {
                    flags.insert(key)
                    index += 1
                }
            } else {
                positional.append(argument)
                index += 1
            }
        }
    }

    var mode: TargetMode { values["mode"].flatMap(TargetMode.init(rawValue:)) ?? .universal }
}

enum Environment {
    static let models = URL(fileURLWithPath: ProcessInfo.processInfo.environment["MEANT_MODELS"]
        ?? NSHomeDirectory() + "/Library/Application Support/Meant/Models")
    static let repository = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static let serverExecutable = URL(fileURLWithPath: ProcessInfo.processInfo.environment["MEANT_LLAMA_SERVER"]
        ?? repository.appending(path: "Vendor/llama-server/llama-server").path)
    static let llmModel = models.appending(path: ProcessInfo.processInfo.environment["MEANT_LLM"] ?? "Qwen3.5-4B-Q4_K_M.gguf")
    static let whisperModel = models.appending(path: "ggml-large-v3-turbo-q5_0.bin")
    static let vadModel = models.appending(path: "ggml-silero-v5.1.2.bin")
    static let gigaModel = models.appending(path: "gigaam-v4-e2e-rnnt-Q8_0.gguf")

    /// Как в приложении: русский — GigaAM, остальное — Whisper. `MEANT_ASR=whisper` оставляет один Whisper.
    static func speechEngine() -> any SpeechEngine {
        let whisper = WhisperEngine(modelURL: whisperModel)
        guard ProcessInfo.processInfo.environment["MEANT_ASR"] != "whisper", FileManager.default.fileExists(atPath: gigaModel.path) else { return whisper }
        return RoutedEngine(russian: GigaAMEngine(modelURL: gigaModel), general: whisper)
    }

    static func server() -> LlamaServer {
        var configuration = LlamaServer.Configuration(executable: serverExecutable, model: llmModel)
        configuration.logFile = URL(fileURLWithPath: NSTemporaryDirectory()).appending(path: "meant-llama.log")
        // Qwen3.5 с копированием n-грамм медленнее на 8%: её состояние нельзя дёшево откатить (замер — docs/TESTING.md).
        configuration.speculativeNgrams = ProcessInfo.processInfo.environment["MEANT_NO_SPEC"] == nil && !llmModel.lastPathComponent.hasPrefix("Qwen3.5")
        return LlamaServer(configuration: configuration)
    }
}

enum Commands {
    static func rewrite(_ options: Options) async throws {
        let text: String
        if let inline = options.values["text"] { text = inline }
        else if let file = options.values["file"] { text = try String(contentsOfFile: file, encoding: .utf8) }
        else { text = String(data: FileHandle.standardInput.readDataToEndOfFile(), encoding: .utf8) ?? "" }
        let server = Environment.server()
        let rewriter = Rewriter(model: server.client(name: "local"), unknownWords: RussianDictionary.unknownWords)
        let warm = ContinuousClock.now
        try await rewriter.prepare()
        print("model ready in \(format((ContinuousClock.now - warm).seconds)) s")
        let request = RewriteRequest(source: text, kind: options.values["kind"] == "text" ? .text : .speech,
                                     mode: options.mode, outputLanguage: options.values["lang"])
        let result = try await rewriter.rewrite(request)
        printResult(result)
        if options.flags.contains("twice") {
            let again = try await rewriter.rewrite(request)
            let third = try await rewriter.rewrite(RewriteRequest(source: text + " И ещё одно: README тоже обнови.", mode: options.mode))
            print("--- changed input: first token \(format(third.firstTokenSeconds)) s, total \(format(third.totalSeconds)) s, speed \(third.tokensPerSecond.map(format) ?? "?"), cached \(third.cachedTokens ?? -1)")
            print("--- second run (cache): first token \(format(again.firstTokenSeconds)) s, total \(format(again.totalSeconds)) s, cached \(again.cachedTokens ?? -1)")
        }
        await server.stop()
    }

    static func transcribe(_ options: Options) async throws {
        guard let path = options.positional.first else { return CLI.usage() }
        let samples = try AudioFile.load(URL(fileURLWithPath: path))
        let engine = Environment.speechEngine()
        try await engine.load()
        let transcript = try await feed(samples, engine: engine, language: options.values["lang"],
                                        realtime: options.flags.contains("realtime"), chunk: options.values["chunk"].flatMap(Int.init))
        await engine.unload()
        print(transcript.text)
        transcript.segmentLog.forEach { print("  segment", $0) }
        print("lang=\(transcript.language ?? "?") audio=\(format(transcript.audioSeconds))s segments=\(transcript.segments) "
            + "tail=\(format(transcript.tailSeconds))s compute=\(format(transcript.processingSeconds))s")
    }

    static func pipeline(_ options: Options) async throws {
        guard let path = options.positional.first else { return CLI.usage() }
        let samples = try AudioFile.load(URL(fileURLWithPath: path))
        let engine = Environment.speechEngine()
        let server = Environment.server()
        let rewriter = Rewriter(model: server.client(name: "local"), unknownWords: RussianDictionary.unknownWords)
        async let warmModel: Void = rewriter.prepare()
        try await engine.load()
        try await warmModel
        let transcript = try await feed(samples, engine: engine, language: options.values["lang"],
                                        realtime: options.flags.contains("realtime"))
        print("TRANSCRIPT: \(transcript.text)")
        let result = try await rewriter.rewrite(RewriteRequest(source: transcript.text, mode: options.mode,
                                                               outputLanguage: options.values["lang"],
                                                               sourceLanguage: transcript.language))
        printResult(result)
        print("after stop: speech tail \(format(transcript.tailSeconds)) s + rewrite \(format(result.totalSeconds)) s")
        await server.stop()
        await engine.unload()
    }

    /// Подаёт звук кусками по 100 мс, как микрофон.
    static func feed(_ samples: [Float], engine: any SpeechEngine, language: String?, realtime: Bool,
                     vocabulary: [String] = [], chunk custom: Int? = nil) async throws -> Transcript {
        let detector: any VoiceActivityDetecting = SileroVAD(modelURL: Environment.vadModel) ?? EnergyVAD()
        let session = DictationSession(engine: engine, detector: detector,
                                       options: DictationOptions(language: language, vocabulary: vocabulary, livePreview: realtime,
                                                                previewLanguage: ProcessInfo.processInfo.environment["MEANT_PREVIEW_LANG"]))
        let started = ContinuousClock.now
        let watcher = Task {
            for await text in session.live where realtime {
                let at = (ContinuousClock.now - started).seconds
                print(String(format: "  [%5.1fs] ", at) + text.confirmed.suffix(50) + " ‹" + text.tentative.suffix(60) + "›")
            }
        }
        // Микрофон отдаёт порции по ~341 сэмплу (1024 при 48 кГц); `--chunk 341` повторяет это.
        let chunk = custom ?? SpeechFormat.sampleRate / 10
        var offset = 0
        while offset < samples.count {
            let end = min(samples.count, offset + chunk)
            await session.ingest(Array(samples[offset..<end]))
            offset = end
            if realtime { try await Task.sleep(for: .milliseconds(100)) }
        }
        let transcript = try await session.finish()
        watcher.cancel()
        return transcript
    }

    static func printResult(_ result: RewriteResult) {
        print("----- \(result.characterCount) chars, attempts \(result.attempts), lang \(result.language ?? "?")")
        print(result.text)
        if let question = result.draft.question { print("ASK: \(question)") }
        let report = result.report
        print("----- fidelity: confirmed \(report.confirmed), missing \(report.missing), invented \(report.invented), "
            + "faded \(report.fadedThoughts.count), unsupported \(report.unsupported)")
        print("speed \(result.tokensPerSecond.map(format) ?? "?") tok/s")
        for thought in report.fadedThoughts { print("  faded: \(thought)") }
        print("----- first token \(format(result.firstTokenSeconds)) s, total \(format(result.totalSeconds)) s, "
            + "out \(result.outputTokens) tok, cached \(result.cachedTokens ?? -1), overLimit \(result.overLimit)")
    }
}

func format(_ value: Double) -> String { String(format: "%.2f", value) }

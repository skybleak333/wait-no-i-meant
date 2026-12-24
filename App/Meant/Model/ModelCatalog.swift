import Foundation

struct ModelSpec: Identifiable, Hashable {
    enum Kind { case speech, voiceActivity, language }

    var id: String
    var kind: Kind
    var title: String
    var detail: String
    var fileName: String
    var url: URL
    var bytes: Int64
    var sha256: String?
    /// Проверена ли модель на наборе примеров в этой версии приложения.
    var verified: Bool
}

enum ModelCatalog {
    static let gigaAM = ModelSpec(
        id: "gigaam-v4-e2e-rnnt-q8", kind: .speech, title: "GigaAM-v4",
        detail: "Русская речь: точнее Whisper на живом голосе и в разы быстрее. Работает на этом Mac.",
        fileName: "gigaam-v4-e2e-rnnt-Q8_0.gguf",
        url: URL(string: "https://huggingface.co/handy-computer/gigaam-v4-e2e-rnnt-gguf/resolve/main/gigaam-v4-e2e-rnnt-Q8_0.gguf")!,
        bytes: 255_076_352, sha256: "debd6179b9948beba5c60c0944285e577f732610dd50dee1233884e4b46e3e29", verified: true)

    static let whisperTurbo = ModelSpec(
        id: "whisper-large-v3-turbo-q5_0", kind: .speech, title: "Whisper large-v3 turbo",
        detail: "Остальные 98 языков и определение языка. Работает на этом Mac.",
        fileName: "ggml-large-v3-turbo-q5_0.bin",
        url: URL(string: "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo-q5_0.bin")!,
        bytes: 574_041_195, sha256: "394221709cd5ad1f40c46e6031ca61bce88931e6e088c188294c6d5a55ffa7e2", verified: true)

    static let sileroVAD = ModelSpec(
        id: "silero-vad-5.1.2", kind: .voiceActivity, title: "Silero VAD 5.1.2",
        detail: "Находит паузы, чтобы резать длинную речь без потери слов.",
        fileName: "ggml-silero-v5.1.2.bin",
        url: URL(string: "https://huggingface.co/ggml-org/whisper-vad/resolve/main/ggml-silero-v5.1.2.bin")!,
        bytes: 885_098, sha256: "29940d98d42b91fbd05ce489f3ecf7c72f0a42f027e4875919a28fb4c04ea2cf", verified: true)

    static let qwen35 = ModelSpec(
        id: "qwen3.5-4b-q4km", kind: .language, title: "Qwen3.5 4B",
        detail: "Лучшие формулировки в слепом сравнении трёх моделей. 2,7 ГБ.",
        fileName: "Qwen3.5-4B-Q4_K_M.gguf",
        url: URL(string: "https://huggingface.co/unsloth/Qwen3.5-4B-GGUF/resolve/main/Qwen3.5-4B-Q4_K_M.gguf")!,
        bytes: 2_740_937_888, sha256: "00fe7986ff5f6b463e62455821146049db6f9313603938a70800d1fb69ef11a4", verified: true)

    static let gemmaFast = ModelSpec(
        id: "gemma-4-e2b-qat-q4", kind: .language, title: "Gemma 4 E2B — быстрая",
        detail: "Вдвое быстрее, но чаще искажает смысл: проверяйте задачу перед вставкой. 2,6 ГБ.",
        fileName: "gemma-4-E2B-it-qat-UD-Q4_K_XL.gguf",
        url: URL(string: "https://huggingface.co/unsloth/gemma-4-E2B-it-qat-GGUF/resolve/main/gemma-4-E2B-it-qat-UD-Q4_K_XL.gguf")!,
        bytes: 2_620_370_976, sha256: "e531007218dfab990486a5de7676a6932d6ea8dea233d1f698d7c21cf8a16889", verified: true)

    static let qwen3 = ModelSpec(
        id: "qwen3-4b-2507-q3kxl", kind: .language, title: "Qwen3 4B Instruct 2507",
        detail: "Прежняя модель: факты держит так же, формулирует хуже. 2,1 ГБ — самая компактная.",
        fileName: "Qwen3-4B-Instruct-2507-UD-Q3_K_XL.gguf",
        url: URL(string: "https://huggingface.co/unsloth/Qwen3-4B-Instruct-2507-GGUF/resolve/main/Qwen3-4B-Instruct-2507-UD-Q3_K_XL.gguf")!,
        bytes: 2_128_385_120, sha256: "6aa5c26f5624cf8820f6f0207479445da5a33c4db73a2e097cf6f91f9ce0550e", verified: true)

    static let languageModels = [qwen35, gemmaFast, qwen3]
    static let defaultLanguageModel = qwen35
    static let speech = [gigaAM, whisperTurbo]
    static let required = speech + [sileroVAD]

    static func languageModel(id: String) -> ModelSpec {
        languageModels.first { $0.id == id } ?? defaultLanguageModel
    }
}

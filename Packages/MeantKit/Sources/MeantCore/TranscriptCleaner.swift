import Foundation

/// Убирает артефакты распознавания, не трогая сказанное пользователем.
public enum TranscriptCleaner {
    /// Фразы, которые Whisper выдумывает на тишине и шуме: они пришли из субтитров обучающей выборки.
    private static let hallucinations: Set<String> = [
        "продолжение следует", "субтитры сделал dimatorzok", "субтитры создавал dimatorzok",
        "субтитры подогнал симон", "редактор субтитров а семкин корректор а егорова",
        "спасибо за просмотр", "подписывайтесь на канал", "thank you for watching", "thanks for watching",
        "please subscribe", "you", "subtitles by the amaraorg community", "untertitel der amaraorg community",
        "untertitelung des zdf", "sous titres realises par la communaute damaraorg",
        "subtitulos realizados por la comunidad de amaraorg", "字幕由 amaraorg 社区提供", "ご視聴ありがとうございました",
        "music", "applause", "музыка", "аплодисменты", "смех",
    ]

    public static func clean(_ text: String) -> String {
        var result = text
            .replacing(/\[(?:BLANK_AUDIO|MUSIC|Music|музыка|Музыка|МУЗЫКА)[^\]]*\]/, with: "")
            .replacing(/♪+/, with: "")
            .replacing(/[ \t]+/, with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if isHallucination(result) { result = "" }
        return collapseLoops(result)
    }

    /// Черновик на обрезанном окне любит повторять хвост: «Только за… Только за…». Убираем повтор в конце.
    public static func cleanPreview(_ text: String) -> String {
        var words = clean(text).split(separator: " ").map(String.init)
        var changed = true
        while changed, words.count >= 2 {
            changed = false
            for length in stride(from: min(12, words.count / 2), through: 1, by: -1) {
                let tail = words.suffix(length).map(normalized)
                let before = words.dropLast(length).suffix(length).map(normalized)
                if tail == before, tail.joined().count >= 3 {
                    words.removeLast(length)
                    changed = true
                    break
                }
            }
        }
        var result = words.joined(separator: " ")
        while result.hasSuffix("...") || result.hasSuffix("…") { result = String(result.dropLast(result.hasSuffix("…") ? 1 : 3)) }
        return result.trimmingCharacters(in: .whitespaces)
    }

    private static func normalized(_ word: String) -> String {
        word.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    public static func join(_ parts: [String]) -> String {
        parts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    static func isHallucination(_ text: String) -> Bool {
        let folded = text.lowercased()
            .folding(options: .diacriticInsensitive, locale: Locale(identifier: "en"))
            .replacing(/[^\p{L}\p{N} ]/, with: "")
            .replacing(/\ +/, with: " ")
            .trimmingCharacters(in: .whitespaces)
        return hallucinations.contains(folded)
    }

    /// Whisper иногда зацикливается: одна и та же фраза подряд четыре раза и больше.
    /// Два-три повтора — обычная живая речь, их оставляем.
    static func collapseLoops(_ text: String) -> String {
        let words = text.split(separator: " ").map(String.init)
        guard words.count >= 8 else { return text }
        var output: [String] = []
        var index = 0
        while index < words.count {
            var collapsed = false
            for length in 1...12 where index + length * 4 <= words.count {
                let phrase = words[index..<index + length]
                var repeats = 1
                while index + length * (repeats + 1) <= words.count,
                      words[(index + length * repeats)..<(index + length * (repeats + 1))].elementsEqual(phrase) {
                    repeats += 1
                }
                if repeats >= 4 {
                    output.append(contentsOf: phrase)
                    index += length * repeats
                    collapsed = true
                    break
                }
            }
            if !collapsed {
                output.append(words[index])
                index += 1
            }
        }
        return output.joined(separator: " ")
    }
}

import Foundation

/// Возвращает терминам из словаря пользователя их написание: «эм си пи» и «мсп» → MCP, «сошел деск» → Social Desk.
///
/// Нужен распознавателю, который не принимает подсказок. Сравнивается звучание, поэтому порог строгий:
/// лучше оставить слово как услышано, чем подменить обычное слово термином.
public enum SpokenTerms {
    public static func restore(in text: String, vocabulary: [String]) -> String {
        guard !vocabulary.isEmpty, !text.isEmpty else { return text }
        var result = text
        // Длинные термины первыми: «Social Desk Radar» раньше, чем «Social Desk».
        for term in vocabulary.sorted(by: { $0.count > $1.count }) { result = restore(term, in: result) }
        return result
    }

    private static func restore(_ term: String, in text: String) -> String {
        let spoken = variants(of: term)
        guard !spoken.isEmpty else { return text }
        let words = tokens(in: text)
        let termWords = term.split { $0 == " " || $0 == "-" }.count
        let widest = isAcronym(term) ? term.count : termWords + 1
        var replacements: [Range<String.Index>] = []
        var index = 0
        while index < words.count {
            // Самое точное совпадение, а не самое длинное: иначе «сошел деск и» съедает союз.
            var matched = 0, best = Int.max
            for length in 1...min(widest, words.count - index) {
                let window = words[index..<index + length]
                // Слова термина идут подряд: между ними только пробел или дефис.
                let joinedTight = zip(window, window.dropFirst()).allSatisfy { left, right in
                    text[left.upperBound..<right.lowerBound].allSatisfy { $0 == " " || $0 == "-" }
                }
                guard joinedTight else { continue }
                let heard = window.map { String(text[$0]) }.joined(separator: " ")
                if heard == term { matched = 0; best = Int.max; break }
                if let difference = spoken.compactMap({ difference(heard, $0) }).min(), difference < best {
                    matched = length
                    best = difference
                }
            }
            if matched > 0 {
                replacements.append(words[index].lowerBound..<words[index + matched - 1].upperBound)
                index += matched
            } else {
                index += 1
            }
        }
        var result = text
        for range in replacements.reversed() { result.replaceSubrange(range, with: term) }
        return result
    }

    private static func tokens(in text: String) -> [Range<String.Index>] {
        var ranges: [Range<String.Index>] = []
        var start: String.Index?
        for index in text.indices {
            if text[index].isLetter || text[index].isNumber {
                if start == nil { start = index }
            } else if let begin = start {
                ranges.append(begin..<index)
                start = nil
            }
        }
        if let begin = start { ranges.append(begin..<text.endIndex) }
        return ranges
    }

    static func isAcronym(_ term: String) -> Bool {
        (2...6).contains(term.count) && term.allSatisfy { $0.isUppercase && $0.isASCII }
    }

    /// Как термин может прозвучать, латиницей: сам термин, а для аббревиатуры — ещё и названия букв.
    private static func variants(of term: String) -> [String] {
        guard isAcronym(term) else { return [phonetic(term)] }
        let names = term.compactMap { letters[$0] }
        guard names.count == term.count else { return [phonetic(term)] }
        return [names.joined(), term.lowercased().replacing("c", with: "s"), term.lowercased().replacing("c", with: "k")]
    }

    /// Сколько правок отделяет услышанное от термина; `nil` — это не он.
    private static func difference(_ heard: String, _ target: String) -> Int? {
        let candidate = phonetic(heard)
        if candidate == target { return 0 }
        // Короткие созвучия случайны: «пи-ар» и «пар». Правка разрешена только длинным словам.
        guard target.count >= 6, candidate.count >= 5, candidate.first == target.first else { return nil }
        let allowed = target.count >= 10 ? 3 : target.count >= 8 ? 2 : 1
        let edits = distance(Array(candidate), Array(target))
        return edits <= allowed ? edits : nil
    }

    /// Грубая фонетическая запись латиницей, общая для «докер» и docker.
    static func phonetic(_ text: String) -> String {
        var value = text.lowercased()
        value = value.applyingTransform(.toLatin, reverse: false)?.folding(options: .diacriticInsensitive, locale: nil) ?? value
        for (from, to) in [("ʹ", ""), ("ʺ", ""), ("tion", "shn"), ("cial", "shal"), ("sh", "s"), ("ch", "c"), ("ck", "k"), ("ph", "f"), ("th", "t"),
                           ("ce", "se"), ("ci", "si"), ("cy", "sy"), ("c", "k"), ("q", "k"), ("x", "ks"), ("w", "v"), ("j", "i"), ("y", "i"),
                           ("oo", "u"), ("ee", "i"), ("z", "s")] {
            value = value.replacing(from, with: to)
        }
        var result = ""
        for character in value where character.isLetter || character.isNumber {
            if result.last != character { result.append(character) }
        }
        return result
    }

    static func distance(_ a: [Character], _ b: [Character]) -> Int {
        var row = Array(0...b.count)
        for i in 1...max(1, a.count) where i <= a.count {
            var previous = row[0]
            row[0] = i
            for j in 1...max(1, b.count) where j <= b.count {
                let current = row[j]
                row[j] = min(row[j] + 1, row[j - 1] + 1, previous + (a[i - 1] == b[j - 1] ? 0 : 1))
                previous = current
            }
        }
        return row[b.count]
    }

    /// Русские названия английских букв в той же фонетической записи.
    private static let letters: [Character: String] = [
        "A": "ei", "B": "bi", "C": "si", "D": "di", "E": "i", "F": "ef", "G": "dsi", "H": "eic", "I": "ai", "J": "dsei", "K": "kei", "L": "el",
        "M": "em", "N": "en", "O": "ou", "P": "pi", "Q": "kiu", "R": "ar", "S": "es", "T": "ti", "U": "iu", "V": "vi", "W": "dabliu", "X": "eks",
        "Y": "uai", "Z": "set",
    ]
}

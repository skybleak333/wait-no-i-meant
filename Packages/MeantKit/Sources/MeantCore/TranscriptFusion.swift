import Foundation

/// Сверяет две расшифровки одного звука пословно.
///
/// Основная модель точнее на живой речи, но незнакомый термин может молча пропустить: «не трогай вебхуки и докер» →
/// «не трогай докер». Вторая слышит термины, но хуже держит саму речь. Ошибаются они в разных местах, поэтому
/// основа — первая расшифровка, а из второй берутся пропущенные слова и термины.
public enum TranscriptFusion {
    /// - Parameter isWord: есть ли такое слово в словаре языка. «Випхуки» нет — значит, стоит послушать вторую модель.
    public static func merge(primary: String, secondary: String, isWord: (String) -> Bool) -> String {
        let a = tokens(primary), b = tokens(secondary)
        guard !a.isEmpty else { return secondary }
        guard !b.isEmpty else { return primary }
        // Смешанная речь: «в нашем pipeline the build step fails». Основная модель пишет английские фразы кириллицей
        // («зе билд степ фейл»), сверять их по словам бессмысленно.
        let latin = b.count(where: \.isLatin)
        if latin >= 4, Double(latin) >= 0.25 * Double(b.count), a.count(where: \.isLatin) < latin / 2 { return secondary }
        let pairs = align(a.map(\.key), b.map(\.key))
        let matches = pairs.count { $0.0 != nil && $0.1 != nil && a[$0.0!].key == b[$0.1!].key }
        // Расшифровки о разном: одна из моделей сочинила текст. Смешивать их нельзя.
        guard Double(matches) >= 0.4 * Double(min(a.count, b.count)) else { return primary }

        var output: [String] = []
        var index = 0
        while index < pairs.count {
            if let i = pairs[index].0, let j = pairs[index].1, a[i].key == b[j].key {
                // «Rabbit» и «rabbit»: слово одно, написание с заглавной или латиницей информативнее.
                output.append(a[i].text)
                index += 1
                continue
            }
            var end = index
            while end < pairs.count, !(pairs[end].0 != nil && pairs[end].1 != nil && a[pairs[end].0!].key == b[pairs[end].1!].key) { end += 1 }
            let first = pairs[index..<end].compactMap { $0.0 }.map { a[$0] }
            let second = pairs[index..<end].compactMap { $0.1 }.map { b[$0] }
            // Пропуск засчитываем только между совпавшими словами: на краях вторая модель чаще додумывает.
            let anchored = index > 0 && end < pairs.count
            output += choose(first, second, anchored: anchored, isWord: isWord).map(\.text)
            index = end
        }
        return output.joined(separator: " ")
    }

    /// Слова текста в том виде, в каком их проверяет `isWord`.
    public static func words(in text: String) -> [String] { tokens(text).map(\.key) }

    struct Token: Equatable {
        /// Слово со знаками вокруг, как в тексте.
        var text: String
        /// Слово для сравнения: строчные буквы, «ё» как «е», без знаков.
        var key: String
        var isLatin: Bool { key.contains { $0.isASCII && $0.isLetter } }
    }

    static func tokens(_ text: String) -> [Token] {
        var result: [Token] = []
        for part in text.split(whereSeparator: \.isWhitespace) {
            let key = part.lowercased().replacing("ё", with: "е").filter { $0.isLetter || $0.isNumber }
            if key.isEmpty {
                // Отдельно стоящее тире остаётся при предыдущем слове.
                if !result.isEmpty { result[result.count - 1].text += " " + part }
            } else {
                result.append(Token(text: String(part), key: key))
            }
        }
        return result
    }

    private static func choose(_ first: [Token], _ second: [Token], anchored: Bool, isWord: (String) -> Bool) -> [Token] {
        if second.isEmpty { return first }
        if first.isEmpty {
            let meaningful = second.contains { $0.key.count >= 4 && !fillers.contains($0.key) || negations.contains($0.key) || $0.isLatin }
            return anchored && meaningful && second.count <= 6 ? plain(second) : []
        }
        func strange(_ tokens: [Token]) -> Int { tokens.count { !$0.isLatin && !$0.key.contains(where: \.isNumber) && $0.key.count >= 4 && !isWord($0.key) } }
        let firstLatin = first.count(where: \.isLatin), secondLatin = second.count(where: \.isLatin)
        // Латиницу модель пишет, когда узнала термин.
        if secondLatin > firstLatin, second.count <= first.count + 2 { return keepingEnding(of: first, in: second) }
        if firstLatin > secondLatin { return first }
        if strange(first) > strange(second) { return keepingEnding(of: first, in: second) }
        // Первая расшифровка заметно короче: в ней пропали слова, а не заменились.
        let lost = second.count { $0.key.count >= 4 && !fillers.contains($0.key) } - first.count { $0.key.count >= 4 }
        if anchored, lost >= 1, second.count > first.count, strange(second) == 0 { return keepingEnding(of: first, in: second) }
        return first
    }

    /// Знаки в середине фразы второй расшифровки не переносим: их ставит первая.
    private static func plain(_ tokens: [Token]) -> [Token] {
        tokens.map { token in
            var token = token
            token.text = token.text.trimmingCharacters(in: CharacterSet(charactersIn: ".,!?…;:"))
            return token
        }
    }

    private static func keepingEnding(of first: [Token], in second: [Token]) -> [Token] {
        var result = plain(second)
        if let last = first.last?.text.last, ".,!?…;:".contains(last), !result.isEmpty { result[result.count - 1].text.append(last) }
        return result
    }

    /// Выравнивание по словам: похожие слова встают друг против друга, а не рядом.
    private static func align(_ a: [String], _ b: [String]) -> [(Int?, Int?)] {
        let columns = b.count + 1
        var cost = [Float](repeating: 0, count: (a.count + 1) * columns)
        for i in 0...a.count { cost[i * columns] = Float(i) }
        for j in 0...b.count { cost[j] = Float(j) }
        func replace(_ i: Int, _ j: Int) -> Float { a[i] == b[j] ? 0 : similar(a[i], b[j]) ? 0.6 : 1.4 }
        for i in 1...a.count {
            for j in 1...b.count {
                cost[i * columns + j] = min(cost[(i - 1) * columns + j - 1] + replace(i - 1, j - 1),
                                            cost[(i - 1) * columns + j] + 1, cost[i * columns + j - 1] + 1)
            }
        }
        var pairs: [(Int?, Int?)] = []
        var i = a.count, j = b.count
        while i > 0 || j > 0 {
            let here = cost[i * columns + j]
            if i > 0, j > 0, abs(here - cost[(i - 1) * columns + j - 1] - replace(i - 1, j - 1)) < 0.001 {
                pairs.append((i - 1, j - 1)); i -= 1; j -= 1
            } else if i > 0, abs(here - cost[(i - 1) * columns + j] - 1) < 0.001 {
                pairs.append((i - 1, nil)); i -= 1
            } else {
                pairs.append((nil, j - 1)); j -= 1
            }
        }
        return pairs.reversed()
    }

    private static func similar(_ a: String, _ b: String) -> Bool {
        let x = Array(SpokenTerms.phonetic(a)), y = Array(SpokenTerms.phonetic(b))
        guard !x.isEmpty, !y.isEmpty else { return false }
        return Double(SpokenTerms.distance(x, y)) <= 0.4 * Double(max(x.count, y.count))
    }

    private static let negations: Set<String> = ["не", "нет", "ни", "без", "not", "no"]
    private static let fillers: Set<String> = ["вообще", "просто", "значит", "короче", "типа", "этот", "этого", "какой", "такой", "такая", "такое", "тоже"]
}

import Foundation

/// Числа, сказанные словами: «двадцать пять» → 25.
///
/// Словари разделены по языкам: английское «due» не должно стать итальянской двойкой.
public enum NumberWords {
    public struct Found: Equatable {
        public var value: String
        /// Индекс первого слова и число слов, из которых сложено число.
        public var index: Int
        public var length: Int
    }

    /// Находит числа в словах текста. `language` — двухбуквенный код; `nil` — безопасные словари.
    static func extract(from words: [String], language: String? = nil) -> [Found] {
        let table = tables(for: language)
        var found: [Found] = []
        var index = 0
        while index < words.count {
            if let digits = digitValue(words[index]) {
                found.append(Found(value: digits, index: index, length: 1))
                index += 1
            } else if halves.contains(words[index]), table["пять"] != nil || table["пʼять"] != nil || table["п'ять"] != nil {
                found.append(Found(value: "1.5", index: index, length: 1))
                index += 1
            } else if let run = parseRun(words, from: index, table: table) {
                // «Один» чаще местоимение или артикль, чем число.
                if run.value != 1 || run.end - index > 1 { found.append(Found(value: String(run.value), index: index, length: run.end - index)) }
                index = run.end
            } else {
                index += 1
            }
        }
        return found
    }

    /// Разбирает число из слов, начиная с `start`. `joined` проверяет, что между словами нет знаков.
    static func parseRun(_ words: [String], from start: Int, table: [String: Int],
                         joined: (Int) -> Bool = { _ in true }) -> (value: Int, end: Int)? {
        var total = 0, current = 0, next = start, lastMagnitude = Int.max
        while next < words.count, next == start || joined(next) {
            guard let value = value(of: words[next], table: table) else {
                // «пятьсот третий»: порядковая единица в хвосте составного числа.
                if next > start, lastMagnitude >= 20, current % 10 == 0, let ordinal = ordinal(words[next], table: table) {
                    current += ordinal
                    next += 1
                }
                break
            }
            // «three sixty five» — 365, «pull request four twelve» — 412: в английском «сто» часто не произносят.
            if table["sixty"] != nil, table["шестьдесят"] == nil, next == start + 1, total == 0, (1...9).contains(current), (10...99).contains(value) {
                current = current * 100 + value
                lastMagnitude = value >= 20 && value % 10 == 0 ? 20 : 1
                next += 1
                continue
            }
            if value == 1000 || value == 1_000_000 {
                total += max(1, current) * value
                current = 0
                lastMagnitude = Int.max
            } else if value == 100, current > 0, current < 10 {
                // «two hundred», «deux cent»: сотня умножает стоящую перед ней цифру.
                current *= 100
                lastMagnitude = 100
            } else {
                let magnitude = value >= 100 ? 100 : value >= 20 ? 20 : 1
                guard magnitude < lastMagnitude else { break }
                current += value
                lastMagnitude = magnitude
            }
            next += 1
        }
        return next > start ? (total + current, next) : nil
    }

    private static func ordinal(_ word: String, table: [String: Int]) -> Int? {
        guard table["пять"] != nil else { return nil }
        let endings: Set<String> = ["ый", "ий", "ой", "ого", "его", "ому", "ему", "ым", "им", "ом", "ем", "ая", "яя", "ую", "юю", "ое", "ее",
                                    "ья", "ью", "ье", "ьего", "ьему", "ьим", "ьем", "ьи"]
        let stems = [("перв", 1), ("втор", 2), ("трет", 3), ("четвёрт", 4), ("четверт", 4), ("пят", 5), ("шест", 6),
                     ("седьм", 7), ("восьм", 8), ("девят", 9)]
        for (stem, value) in stems where word.hasPrefix(stem) && endings.contains(String(word.dropFirst(stem.count))) { return value }
        return nil
    }

    /// Собирательные числительные: «двое», «втроём», «четверо».
    static func collective(_ word: String) -> String? {
        for (stem, value) in [("дво", "2"), ("тро", "3"), ("четвер", "4"), ("пятер", "5"), ("шестер", "6"), ("семер", "7")]
        where word.hasPrefix(stem) && collectiveEndings.contains(String(word.dropFirst(stem.count))) { return value }
        return nil
    }

    private static let collectiveEndings: Set<String> = ["е", "их", "им", "ими", "є", "о", "ых", "ым", "ыми"]
    private static let singularUnits: Set<String> = ["second", "minute", "hour", "day", "week", "month", "year", "page", "dollar", "person", "point"]
    private static let approximateUnits: Set<String> = [
        "дня", "дней", "часа", "часов", "минуты", "минут", "секунды", "секунд", "недели", "недель", "месяца", "месяцев", "года", "лет",
        "раза", "раз", "штуки", "штук", "человека", "человек", "процентов", "рублей",
    ]
    private static let inverted: Set<String> = ["тысяч", "тысячи", "миллионов", "миллиона"]
    private static let halves: Set<String> = ["полтора", "полторы", "полутора", "півтора", "півтори"]

    /// Заменяет числа словами на цифры, не трогая остальной текст. Нужна, чтобы модель копировала число,
    /// а не пересказывала его: маленькие модели путают «сто пятьдесят» и «пятьдесят».
    public static func normalize(_ text: String, language: String?) -> String {
        // Без известного языка не трогаем ничего: турецкое «on» = 10 испортило бы английское «fails on macOS».
        guard let language else { return text }
        if ["zh", "ja"].contains(String(language.prefix(2))) { return normalizeHan(text) }
        let table = tables(for: language)
        guard !table.isEmpty else { return text }
        var tokens: [(range: Range<String.Index>, word: String)] = []
        var start: String.Index?
        for index in text.indices {
            let character = text[index]
            let isWordCharacter = character.isLetter || character == "'" || character == "’"
            if isWordCharacter, start == nil { start = index }
            if !isWordCharacter, let begin = start {
                tokens.append((begin..<index, String(text[begin..<index]).lowercased()))
                start = nil
            }
        }
        if let begin = start { tokens.append((begin..<text.endIndex, String(text[begin...]).lowercased())) }

        var result = text
        // С конца, чтобы диапазоны не съезжали.
        var replacements: [(Range<String.Index>, String)] = []
        let words = tokens.map(\.word)
        var index = 0
        while index < tokens.count {
            let run = parseRun(words, from: index, table: table) { next in
                // Число из слов идёт подряд: между словами только пробелы.
                !text[tokens[next - 1].range.upperBound..<tokens[next].range.lowerBound].contains { !$0.isWhitespace }
            }
            // «тысяч двести» — это «примерно 200 тысяч», а не 1200: обратный порядок в русском значит приблизительность.
            if inverted.contains(words[index]), index + 1 < tokens.count,
               text[..<tokens[index].range.lowerBound].last(where: { !$0.isWhitespace })?.isNumber != true,
               !text[tokens[index].range.upperBound..<tokens[index + 1].range.lowerBound].contains(where: { !$0.isWhitespace }),
               let count = parseRun(words, from: index + 1, table: table, joined: { next in
                   !text[tokens[next - 1].range.upperBound..<tokens[next].range.lowerBound].contains { !$0.isWhitespace }
               }), (2..<1000).contains(count.value) {
                let magnitude = words[index].hasPrefix("м") ? 1_000_000 : 1000
                replacements.append((tokens[index].range.lowerBound..<tokens[count.end - 1].range.upperBound, "примерно \(count.value * magnitude)"))
                index = count.end
                continue
            }
            // «дня три», «минут десять»: тоже примерно. Единица перед числом остаётся на месте, добавляется только «примерно».
            // «one fifty» и «two twenty minute calls» можно понять двояко: оставляем словами, модель решит по смыслу.
            if let run, language.hasPrefix("en"), !words[index..<run.end].contains("hundred"),
               (index > 0 && words[index - 1] == "one" && (10...99).contains(run.value))
                || (run.end - index >= 2 && run.value >= 200 && run.end < words.count && singularUnits.contains(words[run.end])) {
                index = run.end
                continue
            }
            if let run, run.value > 1, index > 0, approximateUnits.contains(words[index - 1]),
               index < 2 || value(of: words[index - 2], table: table) == nil,
               text[..<tokens[index - 1].range.lowerBound].last(where: { !$0.isWhitespace })?.isNumber != true,
               !text[tokens[index - 1].range.upperBound..<tokens[index].range.lowerBound].contains(where: { !$0.isWhitespace }) {
                replacements.append((tokens[index].range.lowerBound..<tokens[run.end - 1].range.upperBound, "примерно \(run.value)"))
                index = run.end
            } else if let run, run.value > 1 {
                replacements.append((tokens[index].range.lowerBound..<tokens[run.end - 1].range.upperBound, String(run.value)))
                index = run.end
            } else if halves.contains(words[index]), ["ru", "uk"].contains(String(language.prefix(2))) {
                // «полутора килограмм» → «1,5 килограмм»: модель пишет «1,5», и без замены сверка сочла бы число выдуманным.
                replacements.append((tokens[index].range, "1,5"))
                index += 1
            } else {
                index += 1
            }
        }
        for (range, digits) in replacements.reversed() { result.replaceSubrange(range, with: digits) }
        // «PHP восемь три» — версия 8.3, а не два числа.
        result = result.replacing(/(?i)\b(php|python|node|java|ruby|go|swift|kotlin|ios|macos|android|laravel|symfony|django|vue|react|postgres\w*|mysql|redis|версия|версии|версию|version) (\d{1,2}) (\d{1,2})(?![\p{L}\p{N}])/) { "\($0.1) \($0.2).\($0.3)" }
        result = result.replacing(/(?i)\b(php|python|версия|версии|версию)( остаётся| остается| будет| стоит)? (\d{1,2}) (\d{1,2})(?![\p{L}\p{N}])/) { "\($0.1)\($0.2 ?? "") \($0.3).\($0.4)" }
        // «четыре ка» — разрешение, а модель читает «4 к» как «4 часа» или «DaVinci 4».
        return ["ru", "uk"].contains(String(language.prefix(2)))
            ? result.replacing(/\b([2458])(?: ?ка|[кКkK])(?![\p{L}\p{N}])/) { "\($0.1)K" } : result
    }

    /// 三百 → 300, 二十五 → 25. Одиночное 一 не трогаем: это чаще «один из», «единый», чем число.
    static func normalizeHan(_ text: String) -> String {
        let digits: [Character: Int] = ["零": 0, "〇": 0, "一": 1, "二": 2, "两": 2, "三": 3, "四": 4, "五": 5, "六": 6, "七": 7, "八": 8, "九": 9]
        let units: [Character: Int] = ["十": 10, "百": 100, "千": 1000, "万": 10_000]
        var output = ""
        var run = ""
        func flush() {
            defer { run = "" }
            guard !run.isEmpty else { return }
            let hasUnit = run.contains { units[$0] != nil }
            guard hasUnit || run.count >= 2 else { output += run; return }
            var total = 0, section = 0, number = 0
            for character in run {
                if let digit = digits[character] {
                    number = digit
                } else if let unit = units[character] {
                    if unit == 10_000 {
                        total += (section + number) * unit
                        section = 0
                    } else {
                        section += max(number, 1) * unit
                    }
                    number = 0
                }
            }
            let value = total + section + number
            output += value > 1 ? String(value) : run
        }
        for character in text {
            if digits[character] != nil || units[character] != nil { run.append(character) } else { flush(); output.append(character) }
        }
        flush()
        return output
    }

    private static func digitValue(_ word: String) -> String? {
        guard word.first?.isNumber == true, let match = word.prefixMatch(of: /\d+(?:[.,:]\d+)*/) else { return nil }
        var value = String(match.output)
        if value.wholeMatch(of: /\d{1,3}(?:,\d{3})+/) != nil { value = value.replacing(",", with: "") }
        return value.replacing(",", with: ".")
    }

    private static func value(of word: String, table: [String: Int]) -> Int? {
        if let exact = table[word] { return exact }
        guard table["пять"] != nil || table["пʼять"] != nil || table["п'ять"] != nil else { return nil }
        // Русские и украинские числительные склоняются: «пяти», «десятью», «двадцати».
        for (stem, endings, value) in slavicStems where word.hasPrefix(stem) {
            if endings.contains(String(word.dropFirst(stem.count))) { return value }
        }
        return nil
    }

    /// «Один» на разных языках: «one hour» и «1 hour» — одно и то же, хотя одиночную единицу мы не нормализуем.
    static let ones: Set<String> = ["one", "один", "одна", "одно", "одну", "eins", "ein", "eine", "un", "une", "uno", "una", "um", "uma",
                                    "jeden", "jedna", "bir"]

    static func tables(for language: String?) -> [String: Int] {
        guard let language else { return safe }
        return byLanguage[String(language.prefix(2))] ?? [:]
    }

    /// Для текста неизвестного языка: только словари, слова которых не совпадают с частыми словами других языков.
    private static let safe: [String: Int] = ["ru", "uk", "en"].reduce(into: [:]) { result, code in
        result.merge(byLanguage[code] ?? [:]) { first, _ in first }
    }

    private static let slavicStems: [(String, Set<String>, Int)] = {
        let soft: Set<String> = ["ь", "и", "ью"]
        return [
            ("пят", soft, 5), ("шест", soft, 6), ("сем", soft, 7), ("восем", ["ь", "ью"], 8), ("восьм", ["и", "ью"], 8),
            ("девят", soft, 9), ("десят", soft, 10), ("одиннадцат", soft, 11), ("двенадцат", soft, 12),
            ("тринадцат", soft, 13), ("четырнадцат", soft, 14), ("пятнадцат", soft, 15), ("шестнадцат", soft, 16),
            ("семнадцат", soft, 17), ("восемнадцат", soft, 18), ("девятнадцат", soft, 19),
            ("двадцат", soft, 20), ("тридцат", soft, 30), ("сорок", ["", "а"], 40),
            ("пятьдесят", [""], 50), ("пятидесят", ["и"], 50), ("шестьдесят", [""], 60), ("шестидесят", ["и"], 60),
            ("семьдесят", [""], 70), ("семидесят", ["и"], 70), ("восемьдесят", [""], 80), ("восьмидесят", ["и"], 80),
            ("девяност", ["о", "а"], 90), ("тысяч", ["а", "и", "у", "", "ей", "ам", "ами"], 1000),
            ("миллион", ["", "а", "ов", "у", "ом", "ам"], 1_000_000),
        ]
    }()

    private static let byLanguage: [String: [String: Int]] = [
        "ru": [
            "два": 2, "две": 2, "двух": 2, "двум": 2, "двумя": 2,
            "три": 3, "трёх": 3, "трех": 3, "трём": 3, "трем": 3, "тремя": 3,
            "четыре": 4, "четырёх": 4, "четырех": 4, "четырём": 4, "четырем": 4, "четырьмя": 4,
            "пять": 5, "шесть": 6, "семь": 7, "восемь": 8, "девять": 9, "десять": 10,
            "сто": 100, "ста": 100, "двести": 200, "двухсот": 200, "триста": 300, "трёхсот": 300, "трехсот": 300,
            "четыреста": 400, "четырёхсот": 400, "четырехсот": 400, "пятьсот": 500, "пятисот": 500, "шестьсот": 600,
            "семьсот": 700, "восемьсот": 800, "девятьсот": 900, "тысяча": 1000, "тысячи": 1000, "тысяч": 1000,
        ],
        "uk": [
            "два": 2, "дві": 2, "двох": 2, "три": 3, "трьох": 3, "чотири": 4, "п'ять": 5, "п’ять": 5, "пʼять": 5,
            "шість": 6, "сім": 7, "вісім": 8, "дев'ять": 9, "дев’ять": 9, "десять": 10, "двадцять": 20, "тридцять": 30,
            "сорок": 40, "п'ятдесят": 50, "сто": 100, "тисяча": 1000, "тисячі": 1000, "тисяч": 1000,
            "дев'ятій": 9, "дев’ятій": 9, "десятій": 10,
            "п'яти": 5, "п’яти": 5, "пʼяти": 5, "шести": 6, "семи": 7, "восьми": 8, "девʼять": 9, "дев'яти": 9,
            "дев’яти": 9, "девʼяти": 9, "десяти": 10, "одинадцять": 11, "одинадцяти": 11, "дванадцять": 12,
            "дванадцяти": 12, "тринадцять": 13, "тринадцяти": 13, "чотирнадцять": 14, "чотирнадцяти": 14,
            "п'ятнадцять": 15, "п’ятнадцять": 15, "пʼятнадцять": 15, "п'ятнадцяти": 15, "п’ятнадцяти": 15,
            "пʼятнадцяти": 15, "шістнадцять": 16, "сімнадцять": 17, "вісімнадцять": 18, "дев'ятнадцять": 19,
            "дев’ятнадцять": 19, "девʼятнадцять": 19, "двадцяти": 20, "тридцяти": 30, "сорока": 40, "п’ятдесят": 50,
            "пʼятдесят": 50, "п'ятдесяти": 50, "п’ятдесяти": 50, "пʼятдесяти": 50, "шістдесят": 60, "шістдесяти": 60,
            "сімдесят": 70, "сімдесяти": 70, "вісімдесят": 80, "вісімдесяти": 80, "дев'яносто": 90, "дев’яносто": 90,
            "девʼяносто": 90, "дев'яноста": 90, "дев’яноста": 90, "девʼяноста": 90, "ста": 100, "двісті": 200,
            "двохсот": 200, "триста": 300, "трьохсот": 300, "чотириста": 400, "п'ятсот": 500, "п’ятсот": 500,
            "пʼятсот": 500, "п'ятисот": 500, "п’ятисот": 500, "пʼятисот": 500, "шістсот": 600, "сімсот": 700,
            "вісімсот": 800, "дев'ятсот": 900, "дев’ятсот": 900, "девʼятсот": 900, "чотирьох": 4, "мільйон": 1_000_000,
            "мільйони": 1_000_000, "мільйонів": 1_000_000,
        ],
        "en": [
            "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10,
            "eleven": 11, "twelve": 12, "thirteen": 13, "fourteen": 14, "fifteen": 15, "sixteen": 16, "seventeen": 17,
            "eighteen": 18, "nineteen": 19, "twenty": 20, "thirty": 30, "forty": 40, "fifty": 50, "sixty": 60,
            "seventy": 70, "eighty": 80, "ninety": 90, "hundred": 100, "thousand": 1000, "million": 1_000_000,
        ],
        "de": [
            "zwei": 2, "drei": 3, "vier": 4, "fünf": 5, "sechs": 6, "sieben": 7, "acht": 8, "neun": 9, "zehn": 10,
            "zwölf": 12, "zwanzig": 20, "dreißig": 30, "vierzig": 40, "fünfzig": 50, "sechzig": 60, "hundert": 100, "tausend": 1000,
        ],
        "es": [
            "dos": 2, "tres": 3, "cuatro": 4, "cinco": 5, "seis": 6, "siete": 7, "ocho": 8, "nueve": 9, "diez": 10,
            "veinte": 20, "treinta": 30, "cuarenta": 40, "cincuenta": 50, "cien": 100, "mil": 1000,
        ],
        "fr": [
            "deux": 2, "trois": 3, "quatre": 4, "cinq": 5, "six": 6, "sept": 7, "huit": 8, "neuf": 9, "dix": 10,
            "vingt": 20, "trente": 30, "quarante": 40, "cinquante": 50, "cent": 100, "mille": 1000,
        ],
        "pt": [
            "dois": 2, "duas": 2, "três": 3, "quatro": 4, "cinco": 5, "seis": 6, "sete": 7, "oito": 8, "nove": 9, "dez": 10,
            "vinte": 20, "trinta": 30, "cinquenta": 50, "cem": 100, "mil": 1000,
        ],
        "it": [
            "due": 2, "tre": 3, "quattro": 4, "cinque": 5, "sei": 6, "sette": 7, "otto": 8, "nove": 9, "dieci": 10,
            "venti": 20, "trenta": 30, "cinquanta": 50, "cento": 100, "mille": 1000,
        ],
        "pl": [
            "dwa": 2, "dwie": 2, "trzy": 3, "cztery": 4, "pięć": 5, "sześć": 6, "siedem": 7, "osiem": 8, "dziewięć": 9,
            "dziesięć": 10, "dwadzieścia": 20, "trzydzieści": 30, "pięćdziesiąt": 50, "sto": 100, "tysiąc": 1000,
            "drugiej": 2, "trzeciej": 3,
        ],
        "tr": [
            "iki": 2, "üç": 3, "dört": 4, "beş": 5, "altı": 6, "yedi": 7, "sekiz": 8, "dokuz": 9, "on": 10,
            "yirmi": 20, "otuz": 30, "kırk": 40, "elli": 50, "altmış": 60, "yüz": 100, "bin": 1000,
        ],
    ]
}

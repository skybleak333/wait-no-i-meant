import Foundation

/// Решает, где резать длинную диктовку.
///
/// Whisper работает окнами по 30 секунд и теряет слова на жёсткой границе окна, поэтому
/// режем сами и только в паузах. Чем длиннее накопленный кусок, тем более короткой паузы достаточно.
public struct PauseSegmenter: Sendable {
    public struct Cut: Equatable, Sendable {
        /// Диапазон кадров VAD, вошедших в кусок.
        public var frames: Range<Int>
        public var speechFrames: Int
    }

    public struct Tuning: Sendable {
        /// (длина куска в секундах, достаточная пауза в секундах)
        public var ladder: [(length: Double, pause: Double)] = [(10, 0.7), (16, 0.4), (22, 0.2)]
        public var hardLimit: Double = 27
        public var speechThreshold: Float = 0.5
        public var silenceThreshold: Float = 0.35
        public init() {}
    }

    private let tuning: Tuning
    private var probabilities: [Float] = []
    private var segmentStart = 0
    private var silenceRun = 0
    private var isSpeaking = false
    private var speechFrames = 0

    public init(tuning: Tuning = Tuning()) { self.tuning = tuning }

    public var frameCount: Int { probabilities.count }
    public var pendingStart: Int { segmentStart }
    public var pendingSpeechFrames: Int { speechFrames }

    /// Добавляет вероятности речи и возвращает готовые куски.
    public mutating func append(_ newProbabilities: [Float]) -> [Cut] {
        var cuts: [Cut] = []
        for probability in newProbabilities {
            probabilities.append(probability)
            if probability >= tuning.speechThreshold {
                isSpeaking = true
            } else if probability < tuning.silenceThreshold {
                isSpeaking = false
            }
            if isSpeaking {
                speechFrames += 1
                silenceRun = 0
            } else {
                silenceRun += 1
            }
            if let cut = cutIfNeeded() { cuts.append(cut) }
        }
        return cuts
    }

    /// Остаток после конца записи.
    public mutating func finish() -> Cut? {
        guard speechFrames > 0 else { return nil }
        let cut = Cut(frames: segmentStart..<probabilities.count, speechFrames: speechFrames)
        startSegment(at: probabilities.count)
        return cut
    }

    private mutating func cutIfNeeded() -> Cut? {
        // Тишину до первого слова не копим: сдвигаем начало куска.
        if speechFrames == 0 {
            let lead = Int(0.3 / VoiceActivityFrame.seconds)
            segmentStart = max(segmentStart, probabilities.count - lead)
            return nil
        }
        let length = Double(probabilities.count - segmentStart) * VoiceActivityFrame.seconds
        let silence = Double(silenceRun) * VoiceActivityFrame.seconds
        let pauseIsEnough = tuning.ladder.contains { length >= $0.length && silence >= $0.pause }
        if pauseIsEnough {
            // Режем посередине паузы: края слов остаются целыми.
            return cut(at: probabilities.count - silenceRun / 2)
        }
        if length >= tuning.hardLimit {
            return cut(at: quietestFrame(inLast: 7))
        }
        return nil
    }

    private mutating func cut(at end: Int) -> Cut {
        let tail = probabilities[end...].count { $0 >= tuning.speechThreshold }
        let result = Cut(frames: segmentStart..<end, speechFrames: max(1, speechFrames - tail))
        startSegment(at: end)
        speechFrames = tail
        return result
    }

    private mutating func startSegment(at frame: Int) {
        segmentStart = frame
        speechFrames = 0
        silenceRun = min(silenceRun, probabilities.count - frame)
    }

    /// Самое тихое место в последних секундах, сглаженное по трём кадрам.
    private func quietestFrame(inLast seconds: Double) -> Int {
        let window = Int(seconds / VoiceActivityFrame.seconds)
        let lower = max(segmentStart + 1, probabilities.count - window)
        let upper = probabilities.count - 1
        guard lower < upper else { return probabilities.count }
        var best = upper
        var bestScore = Float.greatestFiniteMagnitude
        for frame in lower..<upper {
            let score = probabilities[frame - 1] + probabilities[frame] + probabilities[frame + 1]
            if score <= bestScore {
                bestScore = score
                best = frame
            }
        }
        return best
    }
}

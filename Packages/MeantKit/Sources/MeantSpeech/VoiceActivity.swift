import Foundation
import whisper

/// Источник вероятности речи: один `Float` на окно в 512 сэмплов (32 мс).
public protocol VoiceActivityDetecting {
    mutating func probabilities(for samples: [Float]) -> [Float]
    mutating func reset()
}

public enum VoiceActivityFrame {
    public static let size = 512
    public static let seconds = Double(size) / Double(SpeechFormat.sampleRate)
}

/// Silero VAD через whisper.cpp. Работает на CPU и занимает доли миллисекунды на окно.
public final class SileroVAD: VoiceActivityDetecting {
    private let context: OpaquePointer

    public init?(modelURL: URL) {
        whisper_log_set({ _, _, _ in }, nil)
        var params = whisper_vad_default_context_params()
        params.use_gpu = false
        params.n_threads = 2
        guard let context = whisper_vad_init_from_file_with_params(modelURL.path, params) else { return nil }
        self.context = context
    }

    deinit { whisper_vad_free(context) }

    public func probabilities(for samples: [Float]) -> [Float] {
        guard samples.count >= VoiceActivityFrame.size else { return [] }
        guard whisper_vad_detect_speech_no_reset(context, samples, Int32(samples.count)) else { return [] }
        let count = Int(whisper_vad_n_probs(context))
        guard count > 0, let pointer = whisper_vad_probs(context) else { return [] }
        return Array(UnsafeBufferPointer(start: pointer, count: count))
    }

    public func reset() { whisper_vad_reset_state(context) }
}

/// Запасной детектор по громкости — на случай, если модель VAD недоступна.
public struct EnergyVAD: VoiceActivityDetecting {
    private var noiseFloor: Float = 0.002
    public init() {}

    public mutating func probabilities(for samples: [Float]) -> [Float] {
        var result: [Float] = []
        var start = 0
        while start + VoiceActivityFrame.size <= samples.count {
            let frame = samples[start..<start + VoiceActivityFrame.size]
            let rms = (frame.reduce(Float(0)) { $0 + $1 * $1 } / Float(VoiceActivityFrame.size)).squareRoot()
            noiseFloor = rms < noiseFloor ? rms * 0.5 + noiseFloor * 0.5 : noiseFloor * 1.0005
            let ratio = rms / max(noiseFloor, 0.0005)
            result.append(min(1, max(0, (ratio - 2) / 4)))
            start += VoiceActivityFrame.size
        }
        return result
    }

    public mutating func reset() { noiseFloor = 0.002 }
}

/// Автоусиление для детектора речи: держит громкость речи около −20 дБ, усиливает не больше чем в 30 раз.
public struct AutomaticGain: Sendable {
    /// Ниже этого уровня (−55 дБ) звук считается настоящей тишиной.
    public static let silenceLevel: Float = 0.0018
    private var peak: Float = 0.02
    public init() {}

    public mutating func apply(_ samples: [Float]) -> [Float] {
        let level = Self.rms(samples[...])
        // Пик быстро растёт и медленно спадает, чтобы усиление не «дышало» между словами.
        peak = level > peak ? level : max(peak * 0.995, 0.003)
        let gain = min(30, max(1, 0.1 / peak))
        return gain == 1 ? samples : samples.map { max(-1, min(1, $0 * gain)) }
    }

    public static func rms(_ samples: ArraySlice<Float>) -> Float {
        guard !samples.isEmpty else { return 0 }
        return (samples.reduce(Float(0)) { $0 + $1 * $1 } / Float(samples.count)).squareRoot()
    }
}

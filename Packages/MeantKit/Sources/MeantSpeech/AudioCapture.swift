import AVFoundation
import CoreAudio
import Synchronization

public struct InputDevice: Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
}

/// Захват микрофона в 16 кГц моно.
///
/// `@unchecked Sendable`: AVAudioEngine и конвертер используются только из `controlQueue`,
/// а данные из звукового потока уходят наружу через `@Sendable`-колбэки.
public final class AudioCapture: @unchecked Sendable {
    public typealias SampleHandler = @Sendable (_ samples: [Float], _ level: Float) -> Void

    private let controlQueue = DispatchQueue(label: "app.meant.capture", qos: .userInteractive)
    private var engine: AVAudioEngine?
    private var observer: (any NSObjectProtocol)?
    private var handler: SampleHandler?
    private var deviceID: String?

    public init() {}

    public static var devices: [InputDevice] {
        AVCaptureDevice.DiscoverySession(deviceTypes: [.microphone, .external], mediaType: .audio, position: .unspecified)
            .devices.map { InputDevice(id: $0.uniqueID, name: $0.localizedName) }
    }

    public static func requestAccess() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: true
        case .notDetermined: await AVCaptureDevice.requestAccess(for: .audio)
        default: false
        }
    }

    public func start(deviceID: String?, handler: @escaping SampleHandler) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            controlQueue.async {
                self.handler = handler
                self.deviceID = deviceID
                do {
                    try self.startEngine()
                    continuation.resume()
                } catch {
                    self.stopEngine()
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    public func stop() async {
        await withCheckedContinuation { continuation in
            controlQueue.async {
                self.stopEngine()
                self.handler = nil
                continuation.resume()
            }
        }
    }

    private func startEngine() throws {
        let engine = AVAudioEngine()
        let input = engine.inputNode
        if let deviceID, let audioDevice = Self.audioDeviceID(uid: deviceID), let unit = input.audioUnit {
            var device = audioDevice
            AudioUnitSetProperty(unit, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0,
                                 &device, UInt32(MemoryLayout<AudioDeviceID>.size))
        }
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw SpeechError.noInputDevice }
        guard let resampler = Resampler(from: format), let handler else {
            throw SpeechError.captureFailed("format")
        }
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            let samples = resampler.convert(buffer)
            guard !samples.isEmpty else { return }
            handler(samples, Self.level(of: samples))
        }
        engine.prepare()
        do { try engine.start() } catch { throw SpeechError.captureFailed(error.localizedDescription) }
        self.engine = engine
        // Наушники подключили или отключили посреди записи — продолжаем с новым устройством.
        observer = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil
        ) { [weak self] _ in
            self?.controlQueue.async {
                guard let self, self.engine != nil else { return }
                self.stopEngine()
                do { try self.startEngine() } catch {
                    self.deviceID = nil
                    try? self.startEngine()
                }
            }
        }
    }

    private func stopEngine() {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
    }

    /// Громкость 0…1 в логарифмической шкале: −55 дБ — тишина, −12 дБ — громкая речь.
    static func level(of samples: [Float]) -> Float {
        let rms = (samples.reduce(Float(0)) { $0 + $1 * $1 } / Float(samples.count)).squareRoot()
        let decibels = 20 * log10(max(rms, 1e-7))
        return min(1, max(0, (decibels + 55) / 43))
    }

    private static func audioDeviceID(uid: String) -> AudioDeviceID? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyTranslateUIDToDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var device = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var cfUID = uid as CFString
        let status = withUnsafeMutablePointer(to: &cfUID) { pointer in
            AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address,
                                       UInt32(MemoryLayout<CFString>.size), pointer, &size, &device)
        }
        return status == noErr && device != kAudioObjectUnknown ? device : nil
    }
}

/// Перевод входного формата в 16 кГц моно. Вызывается только из звукового потока.
final class Resampler: @unchecked Sendable {
    private let converter: AVAudioConverter
    private let output: AVAudioFormat
    private let ratio: Double

    init?(from input: AVAudioFormat) {
        guard let output = AVAudioFormat(commonFormat: .pcmFormatFloat32,
                                         sampleRate: Double(SpeechFormat.sampleRate), channels: 1, interleaved: false),
              let converter = AVAudioConverter(from: input, to: output) else { return nil }
        self.converter = converter
        self.output = output
        ratio = output.sampleRate / input.sampleRate
    }

    func convert(_ buffer: AVAudioPCMBuffer) -> [Float] {
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 64
        guard let target = AVAudioPCMBuffer(pcmFormat: output, frameCapacity: capacity) else { return [] }
        nonisolated(unsafe) var source: AVAudioPCMBuffer? = buffer
        var error: NSError?
        converter.convert(to: target, error: &error) { _, status in
            guard let next = source else {
                status.pointee = .noDataNow
                return nil
            }
            source = nil
            status.pointee = .haveData
            return next
        }
        guard error == nil, let channel = target.floatChannelData else { return [] }
        return Array(UnsafeBufferPointer(start: channel[0], count: Int(target.frameLength)))
    }
}

public enum AudioFile {
    /// Читает любой звуковой файл в 16 кГц моно.
    public static func load(_ url: URL) throws -> [Float] {
        let file = try AVAudioFile(forReading: url)
        guard let resampler = Resampler(from: file.processingFormat) else { throw SpeechError.captureFailed("format") }
        var result: [Float] = []
        while file.framePosition < file.length {
            guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 16_384) else { break }
            try file.read(into: buffer)
            if buffer.frameLength == 0 { break }
            result.append(contentsOf: resampler.convert(buffer))
        }
        return result
    }
}

/// Пишет звук на диск по ходу записи, чтобы диктовка пережила сбой приложения.
/// Формат — сырой PCM 16 бит, 16 кГц, моно: читается даже после обрыва на полуслове.
public final class RecordingJournal: Sendable {
    public let url: URL
    private let handle: Mutex<FileHandle?>

    public init(url: URL) throws {
        self.url = url
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: url.path, contents: nil, attributes: [.posixPermissions: 0o600])
        handle = Mutex(try FileHandle(forWritingTo: url))
    }

    public func append(_ samples: [Float]) {
        let pcm = samples.map { Int16(max(-1, min(1, $0)) * 32_767).littleEndian }
        let data = pcm.withUnsafeBytes { Data($0) }
        handle.withLock { try? $0?.write(contentsOf: data) }
    }

    public func close() {
        handle.withLock {
            try? $0?.close()
            $0 = nil
        }
    }

    public func discard() {
        close()
        try? FileManager.default.removeItem(at: url)
    }

    public static func read(_ url: URL) throws -> [Float] {
        let data = try Data(contentsOf: url)
        return data.withUnsafeBytes { raw in
            raw.bindMemory(to: Int16.self).map { Float(Int16(littleEndian: $0)) / 32_767 }
        }
    }
}

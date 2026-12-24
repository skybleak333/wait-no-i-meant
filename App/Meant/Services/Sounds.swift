import AppKit

enum Sounds {
    static func start() { play("Pop", volume: 0.35) }
    static func stop() { play("Tink", volume: 0.3) }
    static func error() { play("Basso", volume: 0.3) }

    private static func play(_ name: String, volume: Float) {
        guard AppSettings.shared.soundsEnabled, let sound = NSSound(named: name)?.copy() as? NSSound else { return }
        sound.volume = volume
        sound.play()
    }
}

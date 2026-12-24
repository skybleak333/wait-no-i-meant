// Печатает текст юникодными событиями клавиатуры, независимо от раскладки: `typetext "…"`; без аргумента — печатает раскладку.
import Carbon
import CoreGraphics
import Foundation
if CommandLine.arguments.count < 2 {
    let source = TISCopyCurrentKeyboardInputSource().takeRetainedValue()
    let id = Unmanaged<CFString>.fromOpaque(TISGetInputSourceProperty(source, kTISPropertyInputSourceID)).takeUnretainedValue()
    print(id)
    exit(0)
}
for character in CommandLine.arguments[1] {
    let units = Array(String(character).utf16)
    for down in [true, false] {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: down)!
        event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
        event.post(tap: .cghidEventTap)
        usleep(8_000)
    }
}

// Нажимает клавишу системным событием: `keypress <keycode> [option|shift|command|control ...]`.
import CoreGraphics
import Foundation
let code = CGKeyCode(CommandLine.arguments[1])!
var flags = CGEventFlags()
for name in CommandLine.arguments.dropFirst(2) {
    switch name {
    case "option", "option-down": flags.insert(.maskAlternate)
    case "shift": flags.insert(.maskShift)
    case "command": flags.insert(.maskCommand)
    case "control": flags.insert(.maskControl)
    default: break
    }
}
let source = CGEventSource(stateID: .hidSystemState)
// Отдельно нажатие и отпускание модификатора: для проверки «нажми и говори».
if CommandLine.arguments.count > 2, CommandLine.arguments[2].hasSuffix("-down") || CommandLine.arguments[2].hasSuffix("-up") {
    let down = CommandLine.arguments[2].hasSuffix("-down")
    let event = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down)!
    event.type = .flagsChanged
    event.flags = down ? .maskAlternate : []
    event.post(tap: .cghidEventTap)
    // Событие уходит асинхронно: при немедленном выходе процесса оно иногда теряется, и клавиша остаётся «нажатой».
    usleep(60_000)
    exit(0)
}
let down = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: true)!
let up = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: false)!
down.flags = flags
up.flags = flags
down.post(tap: .cghidEventTap)
usleep(40_000)
up.post(tap: .cghidEventTap)
usleep(20_000)
// Событие клавиши с флагом ⌘ оставляет ⌘ «нажатым» для всей системы, пока не придёт смена модификаторов.
let release = CGEvent(source: source)!
release.type = .flagsChanged
release.flags = []
release.post(tap: .cghidEventTap)
usleep(20_000)

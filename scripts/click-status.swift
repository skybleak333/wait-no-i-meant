// Кликает по значку приложения в строке меню: `click-status <pid>`.
import ApplicationServices
import CoreGraphics
import Foundation
let pid = pid_t(CommandLine.arguments[1])!
let app = AXUIElementCreateApplication(pid)
var bar: CFTypeRef?
AXUIElementCopyAttributeValue(app, "AXExtrasMenuBar" as CFString, &bar)
var children: CFTypeRef?
if let bar { AXUIElementCopyAttributeValue(bar as! AXUIElement, kAXChildrenAttribute as CFString, &children) }
guard let item = (children as? [AXUIElement])?.first else { print("no status item"); exit(1) }
var positionValue: CFTypeRef?, sizeValue: CFTypeRef?
AXUIElementCopyAttributeValue(item, kAXPositionAttribute as CFString, &positionValue)
AXUIElementCopyAttributeValue(item, kAXSizeAttribute as CFString, &sizeValue)
var position = CGPoint.zero, size = CGSize.zero
AXValueGetValue(positionValue as! AXValue, .cgPoint, &position)
AXValueGetValue(sizeValue as! AXValue, .cgSize, &size)
let point = CGPoint(x: position.x + size.width / 2, y: position.y + size.height / 2)
for type in [CGEventType.leftMouseDown, .leftMouseUp] {
    CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)?.post(tap: .cghidEventTap)
    usleep(60_000)
}
print("clicked", point)

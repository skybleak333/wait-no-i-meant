// Ищет элемент интерфейса процесса по роли и тексту: `axfind <pid> <role|*> [текст]`. Печатает центр и подписи.
import ApplicationServices
import Foundation
let pid = pid_t(CommandLine.arguments[1])!
let role = CommandLine.arguments[2]
let needle = CommandLine.arguments.count > 3 ? CommandLine.arguments[3].lowercased() : ""
func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
    var value: CFTypeRef?
    return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
}
func walk(_ element: AXUIElement, depth: Int) {
    guard depth < 40 else { return }
    let elementRole = attribute(element, kAXRoleAttribute) as? String ?? ""
    let texts = [kAXTitleAttribute, kAXDescriptionAttribute, kAXHelpAttribute, kAXValueAttribute].compactMap { attribute(element, $0) as? String }
    let joined = texts.joined(separator: " | ")
    if (role == "*" || elementRole == role), needle.isEmpty || joined.lowercased().contains(needle),
       let position = attribute(element, kAXPositionAttribute), let size = attribute(element, kAXSizeAttribute) {
        var point = CGPoint.zero, extent = CGSize.zero
        AXValueGetValue(position as! AXValue, .cgPoint, &point)
        AXValueGetValue(size as! AXValue, .cgSize, &extent)
        print(Int(point.x + extent.width / 2), Int(point.y + extent.height / 2), elementRole, joined.prefix(80).replacingOccurrences(of: "\n", with: " "))
    }
    for child in (attribute(element, kAXChildrenAttribute) as? [AXUIElement]) ?? [] { walk(child, depth: depth + 1) }
}
for window in (attribute(AXUIElementCreateApplication(pid), kAXWindowsAttribute) as? [AXUIElement]) ?? [] { walk(window, depth: 0) }

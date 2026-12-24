// Рисует значок приложения: волна голоса переходит в строки текста. Без внешних инструментов.
import AppKit

let output = CommandLine.arguments[1]
let size: CGFloat = 1024
let image = NSImage(size: NSSize(width: size, height: size))
image.lockFocus()
let context = NSGraphicsContext.current!.cgContext

// Форма значка macOS: скруглённый квадрат 824 из 1024 с тенью.
let inset: CGFloat = 100
let body = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
let shape = CGPath(roundedRect: body, cornerWidth: 186, cornerHeight: 186, transform: nil)
context.saveGState()
context.setShadow(offset: CGSize(width: 0, height: -14), blur: 36, color: NSColor.black.withAlphaComponent(0.32).cgColor)
context.addPath(shape)
context.setFillColor(NSColor.black.cgColor)
context.fillPath()
context.restoreGState()

context.saveGState()
context.addPath(shape)
context.clip()
let colors = [NSColor(srgbRed: 0.45, green: 0.39, blue: 1.0, alpha: 1).cgColor,
              NSColor(srgbRed: 0.27, green: 0.18, blue: 0.78, alpha: 1).cgColor,
              NSColor(srgbRed: 0.13, green: 0.08, blue: 0.42, alpha: 1).cgColor] as CFArray
let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors, locations: [0, 0.55, 1])!
context.drawLinearGradient(gradient, start: CGPoint(x: size / 2, y: body.maxY), end: CGPoint(x: size / 2, y: body.minY), options: [])
// Мягкий блик сверху.
let glow = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                      colors: [NSColor.white.withAlphaComponent(0.22).cgColor, NSColor.white.withAlphaComponent(0).cgColor] as CFArray,
                      locations: [0, 1])!
context.drawRadialGradient(glow, startCenter: CGPoint(x: size * 0.38, y: body.maxY - 40), startRadius: 0,
                           endCenter: CGPoint(x: size * 0.38, y: body.maxY - 40), endRadius: 520, options: [])
context.restoreGState()

// Волна: три столбика.
func capsule(_ rect: CGRect, alpha: CGFloat = 1) {
    context.addPath(CGPath(roundedRect: rect, cornerWidth: rect.width / 2, cornerHeight: rect.width / 2, transform: nil))
    context.setFillColor(NSColor.white.withAlphaComponent(alpha).cgColor)
    context.fillPath()
}
func roundedLine(_ rect: CGRect, alpha: CGFloat = 1) {
    context.addPath(CGPath(roundedRect: rect, cornerWidth: rect.height / 2, cornerHeight: rect.height / 2, transform: nil))
    context.setFillColor(NSColor.white.withAlphaComponent(alpha).cgColor)
    context.fillPath()
}
let barWidth: CGFloat = 62
let centerY = size / 2
let heights: [CGFloat] = [190, 380, 270]
var x: CGFloat = 268
for height in heights {
    capsule(CGRect(x: x, y: centerY - height / 2, width: barWidth, height: height))
    x += barWidth + 34
}
// Строки текста: волна превращается в ровную постановку.
let lineX: CGFloat = x + 26
let lines: [(CGFloat, CGFloat)] = [(232, 1), (176, 0.9), (112, 0.8)]
var lineY = centerY + 96
for (width, alpha) in lines {
    roundedLine(CGRect(x: lineX, y: lineY - barWidth / 2, width: width, height: barWidth), alpha: alpha)
    lineY -= 96
}
image.unlockFocus()

let rep = NSBitmapImageRep(data: image.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: output))

// Печатает id и размеры видимых окон процесса: `swift windows.swift <pid>`.
import CoreGraphics
import Foundation
let pid = Int32(CommandLine.arguments[1])!
let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as! [[String: Any]]
for window in list where (window[kCGWindowOwnerPID as String] as? Int32) == pid {
    let bounds = window[kCGWindowBounds as String] as! [String: CGFloat]
    print(window[kCGWindowNumber as String]!, Int(bounds["Width"]!), Int(bounds["Height"]!), window[kCGWindowLayer as String]!,
          (window[kCGWindowName as String] as? String).map { $0.isEmpty ? "-" : $0.replacingOccurrences(of: " ", with: "_") } ?? "-",
          Int(bounds["X"]!), Int(bounds["Y"]!))
}

import SwiftUI
import UIKit

/// A code as the server sends it: the SVG, when it ends (`X-QR-Expires`) and which code it is (`X-QR-Id`,
/// sent back to the live check so it asks about this code, not any code of the package).
struct QRCodeImage {
    let svg: String
    let expires: Date
    let id: String?
}

/// What the server says about the code on screen.
enum CodeState {
    case live
    /// A wash used it, or it ended: the screen takes the next one.
    case spent
    /// Another phone of this account took a newer code; this one no longer works.
    case replaced
}

/// Draws the QR the backend sends as SVG. Unknown path commands draw a warning sign instead of a broken code.
struct SVGCode: View, Equatable {
    let svg: String

    var body: some View {
        if let shape = QRShape(svg: svg) {
            Canvas { context, size in
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
                context.fill(shape.path(in: size), with: .color(Theme.ink), style: FillStyle(eoFill: true))
            }
            .background(Color.white)
        } else {
            Image(systemName: "exclamationmark.triangle")
                .appFont(size: 40, weight: .regular)
                .foregroundStyle(Theme.danger)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.white)
                .accessibilityHidden(true)
        }
    }
}

/// The QR path in SVG units, parsed once. Understands M, L, H, V and Z, absolute and relative,
/// with repeated coordinates after a command.
struct QRShape {
    private let path: Path
    private let board: CGFloat

    init?(svg: String) {
        guard let data = Self.attribute(svg, "d"), !data.isEmpty,
              let parsed = Self.parse(data, scale: Self.scale(svg), shift: Self.shift(svg)) else { return nil }
        path = parsed
        board = Self.board(svg)
    }

    func path(in size: CGSize) -> Path {
        let fit = min(size.width, size.height) / board
        return path.applying(CGAffineTransform(scaleX: fit, y: fit))
    }

    private static func parse(_ data: String, scale: CGFloat, shift: CGPoint) -> Path? {
        var path = Path()
        var index = data.startIndex
        var command: Character?
        var current = CGPoint.zero
        var start = CGPoint.zero

        func skip() {
            while index < data.endIndex, " \n\t\r,".contains(data[index]) {
                index = data.index(after: index)
            }
        }
        func number() -> CGFloat? {
            skip()
            guard index < data.endIndex else { return nil }
            var raw = ""
            if data[index] == "-" || data[index] == "+" {
                raw.append(data[index])
                index = data.index(after: index)
            }
            var dot = false
            while index < data.endIndex {
                let char = data[index]
                if char.isNumber {
                    raw.append(char)
                } else if char == ".", !dot {
                    raw.append(char)
                    dot = true
                } else {
                    break
                }
                index = data.index(after: index)
            }
            return Double(raw).map { CGFloat($0) }
        }
        func place(_ point: CGPoint) -> CGPoint {
            CGPoint(x: (point.x + shift.x) * scale, y: (point.y + shift.y) * scale)
        }

        while true {
            skip()
            guard index < data.endIndex else { break }
            if data[index].isLetter {
                command = data[index]
                index = data.index(after: index)
            } else if command == nil || command == "Z" || command == "z" {
                return nil
            }
            guard let active = command else { return nil }
            let relative = active.isLowercase
            switch active.uppercased() {
            case "M":
                guard let x = number(), let y = number() else { return nil }
                current = relative ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                start = current
                path.move(to: place(current))
                // Extra pairs after a move are line segments.
                command = relative ? "l" : "L"
            case "L":
                guard let x = number(), let y = number() else { return nil }
                current = relative ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                path.addLine(to: place(current))
            case "H":
                guard let x = number() else { return nil }
                current.x = relative ? current.x + x : x
                path.addLine(to: place(current))
            case "V":
                guard let y = number() else { return nil }
                current.y = relative ? current.y + y : y
                path.addLine(to: place(current))
            case "Z":
                path.closeSubpath()
                current = start
            default:
                return nil
            }
        }
        return path.isEmpty ? nil : path
    }

    private static func attribute(_ svg: String, _ name: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: "\\s\(name)=\"([^\"]+)\"") else { return nil }
        let range = NSRange(svg.startIndex..., in: svg)
        guard let match = regex.firstMatch(in: svg, range: range), let slice = Range(match.range(at: 1), in: svg) else { return nil }
        return String(svg[slice])
    }

    private static func board(_ svg: String) -> CGFloat {
        guard let box = attribute(svg, "viewBox") else { return 300 }
        let parts = box.split { $0 == " " || $0 == "," }.compactMap { Double($0) }
        guard parts.count == 4, parts[2] > 0 else { return 300 }
        return CGFloat(parts[2])
    }

    private static func scale(_ svg: String) -> CGFloat {
        guard let regex = try? NSRegularExpression(pattern: #"scale\(\s*([0-9.]+)\s*\)"#),
              let match = regex.firstMatch(in: svg, range: NSRange(svg.startIndex..., in: svg)),
              let slice = Range(match.range(at: 1), in: svg),
              let value = Double(svg[slice]), value > 0 else { return 1 }
        return CGFloat(value)
    }

    private static func shift(_ svg: String) -> CGPoint {
        guard let regex = try? NSRegularExpression(pattern: #"translate\(\s*(-?[0-9.]+)\s*,\s*(-?[0-9.]+)\s*\)"#),
              let match = regex.firstMatch(in: svg, range: NSRange(svg.startIndex..., in: svg)),
              let xRange = Range(match.range(at: 1), in: svg),
              let yRange = Range(match.range(at: 2), in: svg),
              let x = Double(svg[xRange]),
              let y = Double(svg[yRange]) else { return .zero }
        return CGPoint(x: x, y: y)
    }
}

/// Full brightness while a QR is on screen, so the branch scanner reads it; the user's level comes back after.
@MainActor
enum ScreenBrightness {
    private static var saved: CGFloat?

    static func raise() {
        guard saved == nil else { return }
        saved = UIScreen.main.brightness
        UIScreen.main.brightness = 1
    }

    static func restore() {
        guard let saved else { return }
        UIScreen.main.brightness = saved
        self.saved = nil
    }
}

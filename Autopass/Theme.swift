import SwiftUI

enum Theme {
    static let forest = Color(red: 20 / 255, green: 72 / 255, blue: 47 / 255)
    static let lime = Color(red: 181 / 255, green: 221 / 255, blue: 58 / 255)
    static let ink = Color(red: 14 / 255, green: 23 / 255, blue: 18 / 255)
    static let foam = Color(red: 247 / 255, green: 249 / 255, blue: 244 / 255)
    static let mist = Color(red: 238 / 255, green: 246 / 255, blue: 232 / 255)
    static let muted = Color(red: 94 / 255, green: 106 / 255, blue: 98 / 255)
    static let line = Color(red: 220 / 255, green: 225 / 255, blue: 219 / 255)
    static let inactive = Color(red: 141 / 255, green: 151 / 255, blue: 143 / 255)
    static let danger = Color(red: 214 / 255, green: 69 / 255, blue: 65 / 255)
    static let mint = Color(red: 220 / 255, green: 239 / 255, blue: 208 / 255)
    static let field = Color(red: 243 / 255, green: 245 / 255, blue: 242 / 255)
    static let panelField = Color(red: 26 / 255, green: 37 / 255, blue: 31 / 255)
    static let panelLine = Color(red: 38 / 255, green: 51 / 255, blue: 43 / 255)
    static let panelMuted = Color(red: 167 / 255, green: 177 / 255, blue: 170 / 255)
    static let plateBlue = Color(red: 31 / 255, green: 79 / 255, blue: 176 / 255)
    static let sedan = URL(string: "https://wash.socialsave.cc/v4/car-sedan.webp")!
}

struct MarkView: View {
    var body: some View {
        Canvas { context, size in
            let unit = min(size.width, size.height) / 100
            func tile(_ x: CGFloat, _ y: CGFloat, _ color: Color) {
                let rect = CGRect(x: x * unit, y: y * unit, width: 45 * unit, height: 45 * unit)
                context.fill(Path(roundedRect: rect, cornerRadius: 8 * unit), with: .color(color))
            }
            tile(0, 0, Theme.forest)
            tile(0, 55, Theme.forest)
            tile(55, 0, Theme.lime)
            tile(55, 55, Theme.forest)
            var drop = Path()
            drop.move(to: CGPoint(x: 77.5 * unit, y: 64.5 * unit))
            drop.addQuadCurve(to: CGPoint(x: 86.5 * unit, y: 80 * unit), control: CGPoint(x: 90 * unit, y: 72 * unit))
            drop.addQuadCurve(to: CGPoint(x: 68.5 * unit, y: 80 * unit), control: CGPoint(x: 77.5 * unit, y: 91 * unit))
            drop.addQuadCurve(to: CGPoint(x: 77.5 * unit, y: 64.5 * unit), control: CGPoint(x: 65 * unit, y: 72 * unit))
            context.fill(drop, with: .color(Theme.lime))
        }
        .accessibilityLabel("autopass")
    }
}

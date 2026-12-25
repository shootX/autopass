import SwiftUI

enum Theme {
    static let background = Color("Background")
    static let surface = Color("Surface")
    static let ink = Color("Ink")
    static let ink2 = Color("Ink2")
    static let muted = Color("Muted")
    static let hairline = Color("Hairline")
    static let fieldFill = Color("FieldFill")
    static let fieldStroke = Color("FieldStroke")
    static let navy = Color("Navy")
    static let navyDeep = Color("NavyDeep")
    static let sageTint = Color("SageTint")
    static let mint = Color("BrandMint")
    static let champagne = Color("Champagne")
    static let success = Color("Success")
    static let successTint = Color("SuccessTint")
    static let warning = Color("Warning")
    static let warningTint = Color("WarningTint")
    static let danger = Color("Danger")
    static let dangerTint = Color("DangerTint")
    static let onNavyMuted = Color("OnNavyMuted")
    static let ringTrack = Color("RingTrack")

    /// Hero gradient start (#17457E). Paired with `navyDeep`.
    static let heroStart = Color(red: 23 / 255, green: 69 / 255, blue: 126 / 255)
    static let ghostStroke = Color(red: 213 / 255, green: 219 / 255, blue: 226 / 255)
    static let neutralFill = Color(red: 241 / 255, green: 244 / 255, blue: 247 / 255)
    static let chevron = Color(red: 180 / 255, green: 188 / 255, blue: 196 / 255)
    /// Hint text inside a field: lighter than typed text so an empty field does not read as filled (4.6:1 on FieldFill).
    static let placeholder = Color(red: 107 / 255, green: 116 / 255, blue: 128 / 255)

    /// Dark auth fields stay until phase 3. They are not the old forest/lime palette.
    static let panelField = Color(red: 26 / 255, green: 37 / 255, blue: 31 / 255)
    static let panelLine = Color(red: 38 / 255, green: 51 / 255, blue: 43 / 255)

    static let sedan = Server.sedan

    /// Names still used by screens that phase 2/3 will restyle.
    static let foam = background
    static let field = fieldFill
    static let line = hairline
    static let panelMuted = onNavyMuted

    enum Space {
        static let s4: CGFloat = 4
        static let s6: CGFloat = 6
        static let s8: CGFloat = 8
        static let s10: CGFloat = 10
        static let s12: CGFloat = 12
        static let s14: CGFloat = 14
        static let s16: CGFloat = 16
        static let s18: CGFloat = 18
        static let s22: CGFloat = 22
        static let s28: CGFloat = 28
        static let screen: CGFloat = 20
        static let sectionTop: CGFloat = 30
        static let headerGap: CGFloat = 12
        static let tabClearance: CGFloat = 136
        static let row: CGFloat = 64
        static let button: CGFloat = 56
        static let chip: CGFloat = 40
        static let tag: CGFloat = 28
        static let tabBar: CGFloat = 72
    }

    enum Radius {
        static let card: CGFloat = 20
        static let list: CGFloat = 18
        static let option: CGFloat = 18
        static let field: CGFloat = 14
        static let photo: CGFloat = 18
        static let chip: CGFloat = 20
        static let button: CGFloat = 28
        static let tabBar: CGFloat = 36
        static let activeTab: CGFloat = 30
        static let tag: CGFloat = 14
        static let plate: CGFloat = 6
    }
}

struct HeroBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Theme.heroStart, Theme.navyDeep],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [Theme.mint.opacity(0.30), .clear],
                center: .topLeading,
                startRadius: 0,
                endRadius: 280
            )
        }
    }
}

struct AutopassLogo: View {
    var onNavy = false

    var body: some View {
        Image(onNavy ? "AutopassLockupOnNavy" : "AutopassLockup")
            .resizable()
            .scaledToFit()
            .accessibilityLabel("autopass")
    }
}

extension View {
    func hairline(_ r: CGFloat) -> some View {
        overlay(RoundedRectangle(cornerRadius: r).strokeBorder(Color("Hairline"), lineWidth: 1))
    }

    func sh1() -> some View {
        shadow(color: Color("Ink").opacity(0.05), radius: 1, y: 1)
            .shadow(color: Color("Ink").opacity(0.06), radius: 10, y: 6)
    }

    func sh2() -> some View {
        shadow(color: Color("Ink").opacity(0.06), radius: 2, y: 2)
            .shadow(color: Color("Ink").opacity(0.12), radius: 14, y: 12)
    }

    func card(_ r: CGFloat = 20) -> some View {
        background(RoundedRectangle(cornerRadius: r).fill(Color("Surface")))
            .overlay(RoundedRectangle(cornerRadius: r).strokeBorder(Color("Hairline"), lineWidth: 1))
            .shadow(color: Color("Ink").opacity(0.05), radius: 1, y: 1)
            .shadow(color: Color("Ink").opacity(0.06), radius: 10, y: 6)
    }

    func floating() -> some View {
        shadow(color: Color("Ink").opacity(0.06), radius: 2, y: 2)
            .shadow(color: Color("Ink").opacity(0.12), radius: 14, y: 12)
    }

    func textDisplay() -> some View { modifier(DisplayText()) }
    func textLargeTitle() -> some View { appFont(.largeTitle, weight: .bold).tracking(-0.6) }
    func textHero() -> some View { appFont(.title3, weight: .bold) }
    func textSection() -> some View { appFont(.title3, weight: .bold) }
    func textBodyStrong() -> some View { appFont(.body, weight: .semibold) }
    func textSecondary() -> some View { appFont(.subheadline) }
    func textBadge() -> some View { appFont(.footnote, weight: .semibold) }
    func textPlate() -> some View { modifier(PlateText()) }
}

private struct DisplayText: ViewModifier {
    @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 34

    func body(content: Content) -> some View {
        content
            .appFont(size: size, weight: .bold, relativeTo: .largeTitle)
            .tracking(-0.5)
    }
}

private struct PlateText: ViewModifier {
    @ScaledMetric(relativeTo: .footnote) private var size: CGFloat = 14

    func body(content: Content) -> some View {
        content
            .appFont(size: max(size, 13), weight: .bold, relativeTo: .footnote)
            .tracking(1.5)
    }
}

#Preview("Logo") {
    VStack(spacing: 24) {
        AutopassLogo().frame(width: 180)
        AutopassLogo(onNavy: true)
            .frame(width: 180)
            .padding()
            .background(Theme.navy)
        Image("AutopassSymbol")
            .resizable()
            .scaledToFit()
            .frame(width: 64, height: 64)
    }
    .padding()
    .background(Theme.background)
    .preferredColorScheme(.light)
}

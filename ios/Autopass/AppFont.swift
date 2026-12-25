import SwiftUI
import UIKit

private struct AppLanguageKey: EnvironmentKey {
    static let defaultValue = "ka"
}

extension EnvironmentValues {
    var appLanguage: String {
        get { self[AppLanguageKey.self] }
        set { self[AppLanguageKey.self] = newValue }
    }
}

enum AppFont {
    static func postScriptName(lang: String, weight: Font.Weight) -> String {
        let face: String
        switch weight {
        case .medium:
            face = "Medium"
        case .semibold:
            face = "SemiBold"
        case .bold, .heavy, .black:
            face = "Bold"
        default:
            face = "Regular"
        }
        return lang == "en" ? "Montserrat-\(face)" : "FiraGO-\(face)"
    }

    static func uiFont(lang: String, size: CGFloat, weight: Font.Weight) -> UIFont {
        let name = postScriptName(lang: lang, weight: weight)
        return UIFont(name: name, size: size) ?? .systemFont(ofSize: size, weight: uiWeight(weight))
    }

    private static func uiWeight(_ weight: Font.Weight) -> UIFont.Weight {
        switch weight {
        case .medium: return .medium
        case .semibold: return .semibold
        case .bold, .heavy, .black: return .bold
        default: return .regular
        }
    }
}

extension View {
    func appFont(size: CGFloat, weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .body) -> some View {
        modifier(AppSizeFont(size: size, weight: weight, style: style))
    }

    func appFont(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> some View {
        modifier(AppStyleFont(style: style, weight: weight))
    }
}

private struct AppSizeFont: ViewModifier {
    @Environment(\.appLanguage) private var lang
    var size: CGFloat
    var weight: Font.Weight
    var style: Font.TextStyle

    func body(content: Content) -> some View {
        content.font(.custom(AppFont.postScriptName(lang: lang, weight: weight), size: size, relativeTo: style))
    }
}

private struct AppStyleFont: ViewModifier {
    @Environment(\.appLanguage) private var lang
    var style: Font.TextStyle
    var weight: Font.Weight

    func body(content: Content) -> some View {
        content.font(.custom(AppFont.postScriptName(lang: lang, weight: weight), size: base, relativeTo: style))
    }

    private var base: CGFloat {
        switch style {
        case .largeTitle: return 34
        case .title: return 28
        case .title2: return 22
        case .title3: return 20
        case .headline, .body: return 17
        case .callout: return 16
        case .subheadline: return 15
        case .footnote: return 13
        case .caption: return 12
        default: return 11
        }
    }
}

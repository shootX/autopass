import SwiftUI

struct Login2G: View {
    @Binding var phone: String
    var busy: Bool
    var notice: String
    var error: String
    var onContinue: () -> Void
    @FocusState private var phoneFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                hero
                    .padding(.horizontal, Theme.Space.screen)
                    .padding(.top, Theme.Space.s12)
                    .padding(.bottom, Theme.Space.s22)
            }
            .scrollDismissesKeyboard(.interactively)
            sheet
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            LoginBackdrop()
        }
        .onChange(of: phone) { _, value in
            let next = Self.grouped(value)
            if next != value { phone = next }
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s16) {
            AutopassLogo(onNavy: true)
                .frame(width: 132, alignment: .leading)
                .accessibilityLabel("autopass")
            Text("AUTOPASS · შესვლა")
                .appFont(size: 13, weight: .semibold, relativeTo: .footnote)
                .foregroundStyle(Theme.mint)
                .padding(.top, Theme.Space.s8)
            Text("კეთილი იყოს\nთქვენი\nმობრძანება")
                .appFont(size: 34, weight: .semibold, relativeTo: .largeTitle)
                .foregroundStyle(Theme.surface)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            Capsule()
                .fill(Theme.mint)
                .frame(width: 36, height: 3)
                .accessibilityHidden(true)
            Text("შეიყვანეთ ნომერი, რომ განაგრძოთ.")
                .appFont(.subheadline)
                .foregroundStyle(Theme.onNavyMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var sheet: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s16) {
            Capsule()
                .fill(Theme.hairline)
                .frame(width: 36, height: 4)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            phoneField
            if !notice.isEmpty {
                Text(notice)
                    .appFont(.footnote, weight: .semibold)
                    .foregroundStyle(Theme.navy)
            }
            if !error.isEmpty {
                Text(error)
                    .appFont(.footnote, weight: .semibold)
                    .foregroundStyle(Theme.danger)
            }
            PrimaryButton(title: "გაგრძელება", loading: busy, action: onContinue)
            divider
            socialRow
            terms
        }
        .padding(.horizontal, Theme.Space.screen)
        .padding(.top, Theme.Space.s10)
        .padding(.bottom, Theme.Space.s12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: UnevenRoundedRectangle(
            topLeadingRadius: Theme.Radius.button,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: 0,
            topTrailingRadius: Theme.Radius.button
        ))
        .background(alignment: .bottom) {
            Theme.surface
                .frame(height: 48)
                .ignoresSafeArea(edges: .bottom)
        }
    }

    private var phoneField: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s8) {
            Text("ტელეფონის ნომერი")
                .appFont(.footnote, weight: .semibold)
                .foregroundStyle(Theme.muted)
            HStack(spacing: Theme.Space.s10) {
                Text("🇬🇪")
                    .accessibilityLabel("საქართველო")
                Text("+995")
                    .appFont(.body, weight: .semibold)
                    .foregroundStyle(Theme.ink)
                Rectangle()
                    .fill(Theme.hairline)
                    .frame(width: 1, height: 22)
                    .accessibilityHidden(true)
                TextField("", text: $phone, prompt: Text("599 12 34 56").foregroundStyle(Theme.muted))
                    .keyboardType(.phonePad)
                    .textContentType(.telephoneNumber)
                    .focused($phoneFocused)
                    .foregroundStyle(Theme.ink)
            }
            .fieldStyle(focused: phoneFocused)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("ტელეფონის ნომერი, +995")
        }
    }

    private var divider: some View {
        HStack(spacing: Theme.Space.s12) {
            Rectangle().fill(Theme.hairline).frame(height: 1)
            Text("ან")
                .appFont(.footnote)
                .foregroundStyle(Theme.muted)
            Rectangle().fill(Theme.hairline).frame(height: 1)
        }
        .accessibilityHidden(true)
    }

    private var socialRow: some View {
        // TODO: Apple and Google sign-in have no auth API yet. Buttons stay disabled.
        HStack(spacing: Theme.Space.s12) {
            social(icon: "apple.logo", title: "Apple", label: "Sign in with Apple")
            social(icon: nil, title: "Google", label: "Google")
        }
    }

    private func social(icon: String?, title: String, label: String) -> some View {
        HStack(spacing: Theme.Space.s8) {
            if let icon {
                Image(systemName: icon)
                    .appFont(size: 18, weight: .semibold)
                    .accessibilityHidden(true)
            } else {
                Text("G")
                    .appFont(.body, weight: .bold)
                    .foregroundStyle(Theme.navy)
                    .accessibilityHidden(true)
            }
            Text(title)
                .appFont(.body, weight: .semibold)
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity)
        .frame(minHeight: 48)
        .overlay(Capsule().strokeBorder(Theme.ghostStroke, lineWidth: 1.5))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityHint("დროებით მიუწვდომელია")
    }

    private var terms: some View {
        Text(termsText)
            .appFont(.footnote)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .tint(Theme.navy)
    }

    private var termsText: AttributedString {
        var lead = AttributedString("გაგრძელებით ეთანხმები ")
        lead.foregroundColor = Theme.muted
        var rules = AttributedString("მომსახურების წესებს")
        rules.link = URL(string: "https://wash.socialsave.cc/terms")
        rules.foregroundColor = Theme.navy
        rules.underlineStyle = .single
        var and = AttributedString(" და ")
        and.foregroundColor = Theme.muted
        var privacy = AttributedString("კონფიდენციალურობის პოლიტიკას")
        privacy.link = URL(string: "https://wash.socialsave.cc/privacy")
        privacy.foregroundColor = Theme.navy
        privacy.underlineStyle = .single
        return lead + rules + and + privacy
    }

    private static func grouped(_ raw: String) -> String {
        let digits = raw.filter(\.isNumber).prefix(9)
        var parts: [String] = []
        let groups = [3, 2, 2, 2]
        var index = digits.startIndex
        for size in groups {
            guard index < digits.endIndex else { break }
            let end = digits.index(index, offsetBy: size, limitedBy: digits.endIndex) ?? digits.endIndex
            parts.append(String(digits[index..<end]))
            index = end
        }
        return parts.joined(separator: " ")
    }
}

private struct LoginBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Theme.navy, Theme.navyDeep],
                startPoint: .top,
                endPoint: .bottom
            )
            RadialGradient(
                colors: [Theme.surface.opacity(0.20), .clear],
                center: .bottom,
                startRadius: 8,
                endRadius: 260
            )
            Rectangle()
                .strokeBorder(Theme.surface.opacity(0.16), lineWidth: 28)
                .blur(radius: 16)
        }
        .ignoresSafeArea()
    }
}

#Preview("Login 2g") {
    Login2G(phone: .constant("599 12 34 56"), busy: false, notice: "", error: "", onContinue: {})
        .environment(\.appLanguage, "ka")
        .preferredColorScheme(.light)
}

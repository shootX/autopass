import SwiftUI

struct AuthView: View {
    @Environment(AppModel.self) private var app
    @State private var step: Step
    @State private var phone: String
    @State private var password: String
    @State private var repeatPassword = ""
    @State private var agreed = false
    @State private var resendAt = Date.distantPast
    @State private var code: String
    @State private var tempCode: String
    @State private var setupToken: String
    @State private var notice: String
    @State private var error: String
    @State private var busy: Bool
    @State private var showPassword: Bool
    /// The inviter's code: from a referral link that opened the app, or typed by hand.
    @State private var inviteCode = Referral.code ?? ""
    @FocusState private var focused: Field?

    fileprivate enum Step { case login, registerPhone, registerCode, registerPassword, resetPhone, resetCode, resetPassword }
    private enum Field { case phone, password, repeatPassword, code }

    init() {
        _step = State(initialValue: .login)
        _phone = State(initialValue: "")
        _password = State(initialValue: "")
        _code = State(initialValue: "")
        _tempCode = State(initialValue: "")
        _setupToken = State(initialValue: "")
        _notice = State(initialValue: "")
        _error = State(initialValue: "")
        _busy = State(initialValue: false)
        _showPassword = State(initialValue: false)
    }

    fileprivate init(preview step: Step, phone: String = "599 12 34 56", password: String = "", code: String = "", error: String = "", notice: String = "") {
        _step = State(initialValue: step)
        _phone = State(initialValue: phone)
        _password = State(initialValue: password)
        _code = State(initialValue: code)
        _tempCode = State(initialValue: "")
        _setupToken = State(initialValue: "")
        _notice = State(initialValue: notice)
        _error = State(initialValue: error)
        _busy = State(initialValue: false)
        _showPassword = State(initialValue: false)
    }

    var body: some View {
        // On small screens or with the keyboard up, the form scrolls instead of hiding fields.
        ViewThatFits(in: .vertical) {
            layout
            ScrollView { layout }
                .scrollDismissesKeyboard(.interactively)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { AuthBackdrop() }
        .onChange(of: phone) { _, value in
            let next = groupedPhone(value)
            if next != value { phone = next }
        }
        .onChange(of: code) { _, value in
            let next = String(value.filter(\.isNumber).prefix(6))
            if next != value { code = next }
        }
        // An invite link opened while this screen is up: the field was filled only when the screen was made.
        .onOpenURL { url in
            guard let invite = Referral.parse(url) else { return }
            Referral.remember(url)
            inviteCode = invite
        }
    }

    private var layout: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Spacer(minLength: 8)
                hero
                Spacer(minLength: 32)
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            sheet
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: step == .login ? 28 : Theme.Space.s16) {
            HStack(alignment: .top) {
                AutopassLogo(onNavy: true)
                    .frame(height: 88, alignment: .leading)
                Spacer(minLength: Theme.Space.s8)
                languageMenu
            }
            if step != .login {
                Text(mintLabel)
                    .appFont(size: 13, weight: .semibold, relativeTo: .footnote)
                    .foregroundStyle(Theme.mint)
                    .padding(.top, Theme.Space.s8)
            }
            Text(step == .login ? w.pick("კეთილი იყოს\nთქვენი მობრძანება", "Welcome\nto Autopass", "Добро\nпожаловать") : title)
                .appFont(size: step == .login ? 32 : 34, weight: .semibold, relativeTo: .largeTitle)
                .foregroundStyle(Theme.surface)
                .lineSpacing(step == .login ? 4 : 0)
                .multilineTextAlignment(.leading)
                .lineLimit(step == .login ? 2 : nil)
                .fixedSize(horizontal: false, vertical: true)
            if step == .login {
                Capsule()
                    .fill(Theme.mint)
                    .frame(width: 40, height: 3)
                    .padding(.top, 16)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 8) {
                    loginTag("sparkles", w.pick("სისუფთავე", "A clean car", "Чистота"))
                    loginTag("qrcode", w.pick("QR გადახდა", "Pay with QR", "Оплата по QR"))
                    loginTag("mappin.and.ellipse", w.pick("ფილიალები ყველგან", "Branches all over", "Филиалы повсюду"))
                }
                .padding(.top, 16)
            }
            if step != .login {
                Capsule()
                    .fill(Theme.mint)
                    .frame(width: 36, height: 3)
                    .accessibilityHidden(true)
                if !subline.isEmpty {
                    Text(subline)
                        .appFont(.subheadline)
                        .foregroundStyle(Theme.onNavyMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var w: Words { Words(lang: app.lang) }

    private var languageMenu: some View {
        Menu {
            ForEach([("ka", "ქართული"), ("en", "English"), ("ru", "Русский")], id: \.0) { code, name in
                Button {
                    app.setLang(code)
                } label: {
                    if app.lang == code {
                        Label(name, systemImage: "checkmark")
                    } else {
                        Text(name)
                    }
                }
            }
        } label: {
            HStack(spacing: Theme.Space.s4) {
                Image(systemName: "globe")
                    .accessibilityHidden(true)
                Text(app.lang.uppercased())
                    .appFont(.footnote, weight: .semibold)
            }
            .foregroundStyle(Theme.surface)
            .padding(.horizontal, Theme.Space.s12)
            .frame(minHeight: 44)
            .overlay(Capsule().strokeBorder(Theme.surface.opacity(0.3), lineWidth: 1))
        }
        .accessibilityLabel(app.text(.language))
    }

    private func loginTag(_ icon: String, _ title: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .appFont(size: 12, weight: .regular)
                .frame(width: 16, height: 16)
                .accessibilityHidden(true)
            Text(title)
                .appFont(size: 13, weight: .regular)
        }
        .foregroundStyle(Theme.mint)
        .accessibilityElement(children: .combine)
    }

    private var sheet: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s16) {
            Capsule()
                .fill(Theme.hairline)
                .frame(width: 36, height: 4)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            if !error.isEmpty { banner(error, bad: true) }
            if !notice.isEmpty { banner(notice, bad: false) }
            fields
            PrimaryButton(title: actionTitle, loading: busy, action: submit)
            links
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 28, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: 28)
                .fill(Theme.surface)
                .ignoresSafeArea(edges: .bottom)
        )
    }

    private func banner(_ text: String, bad: Bool) -> some View {
        Text(text)
            .appFont(.footnote, weight: .semibold)
            .foregroundStyle(bad ? Theme.danger : Theme.success)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Theme.Space.s12)
            .background(bad ? Theme.dangerTint : Theme.successTint, in: RoundedRectangle(cornerRadius: Theme.Radius.field))
    }

    @ViewBuilder
    private var fields: some View {
        if step == .login || step == .registerPhone || step == .resetPhone {
            labeled(app.text(.phone)) { phoneField }
        }
        if step == .login || step == .registerPassword || step == .resetPassword {
            labeled(app.text(.password)) { passwordField }
        }
        if step == .registerPassword || step == .resetPassword {
            labeled(w.repeatPassword) { repeatField }
        }
        if step == .registerCode || step == .resetCode {
            labeled(app.text(.smsCode)) { codeField }
            codeActions
        }
        if step == .registerPhone {
            labeled(w.inviteCode) {
                TextField("", text: $inviteCode, prompt: Text(w.inviteCodeHint).foregroundStyle(Theme.placeholder))
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .fieldStyle()
                    .onChange(of: inviteCode) { _, value in
                        let next = String(value.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(5))
                        if next != value { inviteCode = next }
                    }
            }
            consent
        }
    }

    private var repeatField: some View {
        LatinPasswordField(text: $repeatPassword, placeholder: w.repeatPassword, visible: showPassword)
            .focused($focused, equals: .repeatPassword)
            .padding(.horizontal, Theme.Space.s16)
            .frame(minHeight: Theme.Space.button)
            .background(Theme.fieldFill)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.field))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.field)
                    .strokeBorder(repeatBad ? Theme.danger : (focused == .repeatPassword ? Theme.navy : Theme.fieldStroke), lineWidth: repeatBad || focused == .repeatPassword ? 2 : 1)
            )
    }

    private var codeActions: some View {
        HStack {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let left = max(0, Int(resendAt.timeIntervalSince(context.date).rounded(.up)))
                Button(left > 0 ? w.resendIn(left) : w.resend, action: resend)
                    .buttonStyle(.plain)
                    .appFont(.subheadline, weight: .semibold)
                    .foregroundStyle(left > 0 ? Theme.muted : Theme.navy)
                    .monospacedDigit()
                    .frame(minHeight: 44)
                    .disabled(left > 0 || busy)
            }
            Spacer(minLength: Theme.Space.s8)
            Button(w.changeNumber) { go(step == .registerCode ? .registerPhone : .resetPhone) }
                .buttonStyle(.plain)
                .appFont(.subheadline, weight: .semibold)
                .foregroundStyle(Theme.navy)
                .frame(minHeight: 44)
        }
    }

    private var consent: some View {
        HStack(alignment: .center, spacing: Theme.Space.s6) {
            Button { agreed.toggle() } label: {
                Image(systemName: agreed ? "checkmark.square.fill" : "square")
                    .appFont(size: 22, weight: .regular)
                    .foregroundStyle(consentBad ? Theme.danger : (agreed ? Theme.navy : Theme.ink2))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(w.consentSpoken)
            .accessibilityAddTraits(agreed ? .isSelected : [])
            // The link stays outside the button so a tap on it opens the policy.
            Text(consentText)
                .appFont(.subheadline)
                .foregroundStyle(Theme.ink2)
                .tint(Theme.navy)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var consentText: AttributedString {
        (try? AttributedString(markdown: w.consent(Server.privacy.absoluteString))) ?? AttributedString(w.consent(""))
    }

    private func labeled<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.s8) {
            Text(title)
                .appFont(.footnote, weight: .semibold)
                .foregroundStyle(Theme.muted)
            content()
        }
    }

    private var phoneField: some View {
        HStack(spacing: Theme.Space.s10) {
            GeorgiaFlag()
            Text("+995")
                .appFont(.body, weight: .semibold)
                .foregroundStyle(Theme.ink)
            Rectangle()
                .fill(Theme.hairline)
                .frame(width: 1, height: 22)
                .accessibilityHidden(true)
            TextField("", text: $phone, prompt: Text("599 12 34 56").foregroundStyle(Theme.placeholder))
                .keyboardType(.phonePad)
                .textContentType(.telephoneNumber)
                .focused($focused, equals: .phone)
                .foregroundStyle(Theme.ink)
        }
        .padding(.horizontal, Theme.Space.s16)
        .frame(minHeight: Theme.Space.button)
        .background(Theme.fieldFill)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.field))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.field)
                .strokeBorder(phoneBad ? Theme.danger : (focused == .phone ? Theme.navy : Theme.fieldStroke), lineWidth: phoneBad || focused == .phone ? 2 : 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(app.text(.phone)), +995")
    }

    private var passwordField: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s8) {
            HStack(spacing: Theme.Space.s8) {
                LatinPasswordField(text: $password, placeholder: app.text(.password), visible: showPassword)
                    .focused($focused, equals: .password)
                Button { showPassword.toggle() } label: {
                    Image(systemName: showPassword ? "eye.slash" : "eye")
                        .foregroundStyle(Theme.ink2)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(showPassword
                    ? w.pick("პაროლის დამალვა", "Hide password", "Скрыть пароль")
                    : w.pick("პაროლის ჩვენება", "Show password", "Показать пароль"))
            }
            .padding(.leading, Theme.Space.s16)
            .frame(minHeight: Theme.Space.button)
            .background(Theme.fieldFill)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.field))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.field)
                    .strokeBorder(passwordBad ? Theme.danger : (focused == .password ? Theme.navy : Theme.fieldStroke), lineWidth: passwordBad || focused == .password ? 2 : 1)
            )
            if step != .login {
                Text(w.pick("მინიმუმ 6 სიმბოლო", "At least 6 characters", "Не меньше 6 символов"))
                    .appFont(.footnote)
                    .foregroundStyle(passwordBad ? Theme.danger : Theme.muted)
            }
        }
    }

    private var codeField: some View {
        TextField("000000", text: $code)
            .keyboardType(.numberPad)
            .textContentType(.oneTimeCode)
            .focused($focused, equals: .code)
            .foregroundStyle(Theme.ink)
            .appFont(size: 22, weight: .bold, relativeTo: .title2)
            .multilineTextAlignment(.center)
            .padding(.horizontal, Theme.Space.s16)
            .frame(minHeight: Theme.Space.button)
            .background(Theme.fieldFill)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.field))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.field)
                    .strokeBorder(codeBad ? Theme.danger : (focused == .code ? Theme.navy : Theme.fieldStroke), lineWidth: codeBad || focused == .code ? 2 : 1)
            )
            .accessibilityLabel(app.text(.smsCode))
    }

    @ViewBuilder
    private var links: some View {
        if step == .login {
            VStack(spacing: Theme.Space.s12) {
                Button(app.text(.forgot)) { go(.resetPhone) }
                    .buttonStyle(.plain)
                    .appFont(.subheadline, weight: .semibold)
                    .foregroundStyle(Theme.navy)
                    .frame(minHeight: 44)
                HStack(spacing: Theme.Space.s6) {
                    Text(app.text(.noAccount))
                        .foregroundStyle(Theme.muted)
                    Button(app.text(.register)) { go(.registerPhone) }
                        .buttonStyle(.plain)
                        .appFont(.subheadline, weight: .semibold)
                        .foregroundStyle(Theme.navy)
                }
                .appFont(.subheadline)
                .frame(minHeight: 44)
            }
            .frame(maxWidth: .infinity)
        } else {
            Button(app.text(.login)) { go(.login) }
                .buttonStyle(.plain)
                .appFont(.subheadline, weight: .semibold)
                .foregroundStyle(Theme.navy)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
    }

    private var mintLabel: String {
        switch step {
        case .login:
            return "AUTOPASS · \(app.text(.login))"
        case .registerPhone:
            return "\(app.text(.register)) · 1/3"
        case .registerCode:
            return "\(app.text(.register)) · 2/3"
        case .registerPassword:
            return "\(app.text(.register)) · 3/3"
        case .resetPhone, .resetCode, .resetPassword:
            return "AUTOPASS · \(w.pick("აღდგენა", "Reset", "Восстановление"))"
        }
    }

    private var title: String {
        switch step {
        case .login: return app.text(.welcome)
        case .registerPhone, .registerCode, .registerPassword: return app.text(.register)
        case .resetPhone, .resetCode, .resetPassword: return app.text(.forgot)
        }
    }

    private var subline: String {
        switch step {
        case .login: return app.text(.welcomeSub)
        case .registerCode, .resetCode: return app.text(.smsHint)
        default: return ""
        }
    }

    private var actionTitle: String {
        switch step {
        case .login: return app.text(.login)
        case .registerPassword: return app.text(.save)
        case .resetPassword: return app.text(.save)
        default: return app.text(.next)
        }
    }

    private var phoneBad: Bool { error == app.text(.invalidPhone) }
    private var passwordBad: Bool { error == app.text(.shortPassword) }
    private var codeBad: Bool { error == app.text(.smsCode) }
    private var repeatBad: Bool { error == w.passwordsDiffer }
    private var consentBad: Bool { error == w.consentNeeded }

    private func go(_ next: Step) {
        step = next
        error = ""
        notice = ""
        code = ""
        password = ""
        repeatPassword = ""
    }

    private func submit() {
        error = ""
        Task { await run() }
    }

    private func run() async {
        busy = true
        defer { busy = false }
        do {
            switch step {
            case .login:
                guard let formatted = PhoneInput.api(phone) else { error = app.text(.invalidPhone); return }
                guard password.count >= 6 else { error = app.text(.shortPassword); return }
                try await app.login(phone: formatted, password: password)
            case .registerPhone:
                guard agreed else { error = w.consentNeeded; return }
                try await sendCode(path: "register", next: .registerCode)
            case .registerCode:
                try await verify(path: "register/verify", next: .registerPassword)
            case .registerPassword:
                guard password.count >= 6 else { error = app.text(.shortPassword); return }
                guard password == repeatPassword else { error = w.passwordsDiffer; return }
                try await app.finishRegistration(setupToken: setupToken, password: password)
                Referral.clear()
            case .resetPhone:
                try await sendCode(path: "change_password", next: .resetCode)
            case .resetCode:
                try await verify(path: "change_password/verify", next: .resetPassword)
            case .resetPassword:
                guard password.count >= 6 else { error = app.text(.shortPassword); return }
                guard password == repeatPassword else { error = w.passwordsDiffer; return }
                _ = try await APIClient.shared.send(
                    "change_password/verify_submit",
                    method: "POST",
                    body: ["setup_token": setupToken, "password": password],
                    authorized: false
                )
                go(.login)
                notice = app.text(.passwordChanged)
            }
        } catch let thrown as APIError {
            if case .resetRequired = thrown { step = .resetPhone }
            error = shown(thrown)
        } catch let thrown {
            error = shown(thrown)
        }
    }

    private func shown(_ thrown: Error) -> String {
        if case APIError.network = thrown { return app.text(.network) }
        if case APIError.resetRequired = thrown { return app.text(.resetRequired) }
        guard step == .login else { return app.describe(thrown) }
        // 401 is the server's answer to a wrong phone or password; its own text comes in Russian only.
        if case APIError.rejected = thrown { return app.text(.badLogin) }
        // Anything else (too many tries, a blocked account, a server error) says what it is, not "wrong password".
        let text = app.describe(thrown)
        let raw = text.lowercased()
        if raw.contains("6"), raw.contains("парол") || raw.contains("password") || raw.contains("პაროლ") {
            return app.text(.shortPassword)
        }
        return text
    }

    private func sendCode(path: String, next: Step) async throws {
        guard let formatted = PhoneInput.api(phone) else { error = app.text(.invalidPhone); return }
        var body: [String: Any] = ["phone": formatted]
        if path == "register", inviteCode.count == 5 { body["code"] = inviteCode }
        let json = try await APIClient.shared.send(path, method: "POST", body: body, authorized: false)
        tempCode = json.string("temp_code") ?? ""
        guard !tempCode.isEmpty else { throw APIError.server(json.failureText ?? app.text(.errorGeneric)) }
        notice = json.string("delivery") == "simulated" ? app.text(.testSms) : app.text(.smsHint)
        resendAt = Date().addingTimeInterval(60)
        step = next
        error = ""
    }

    private func resend() {
        error = ""
        Task {
            busy = true
            defer { busy = false }
            do {
                try await sendCode(path: step == .registerCode ? "register" : "change_password", next: step)
            } catch {
                self.error = shown(error)
            }
        }
    }

    private func verify(path: String, next: Step) async throws {
        guard code.count == 6, code.allSatisfy(\.isNumber) else { error = app.text(.smsCode); return }
        let json = try await APIClient.shared.send(
            path,
            method: "POST",
            body: ["temp_code": tempCode, "code": code],
            authorized: false
        )
        setupToken = json.string("setup_token") ?? ""
        guard setupToken.count >= 20 else { throw APIError.server(json.failureText ?? app.text(.errorGeneric)) }
        step = next
        notice = ""
        error = ""
    }

    private func groupedPhone(_ raw: String) -> String {
        // Autofill and paste bring "+995 5xx…"; keep only the 9 local digits.
        var all = raw.filter(\.isNumber)
        if all.count > 9, all.hasPrefix("995") { all.removeFirst(3) }
        let digits = all.prefix(9)
        var parts: [String] = []
        var index = digits.startIndex
        for size in [3, 2, 2, 2] {
            guard index < digits.endIndex else { break }
            let end = digits.index(index, offsetBy: size, limitedBy: digits.endIndex) ?? digits.endIndex
            parts.append(String(digits[index..<end]))
            index = end
        }
        return parts.joined(separator: " ")
    }
}

private struct GeorgiaFlag: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        Canvas { context, size in
            let red = Color(red: 1, green: 0, blue: 0)
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
            let bar = size.height * 0.16
            context.fill(Path(CGRect(x: (size.width - bar) / 2, y: 0, width: bar, height: size.height)), with: .color(red))
            context.fill(Path(CGRect(x: 0, y: (size.height - bar) / 2, width: size.width, height: bar)), with: .color(red))
            let arm = size.height * 0.11
            let thick = size.height * 0.04
            let spots = [
                CGPoint(x: size.width * 0.22, y: size.height * 0.25),
                CGPoint(x: size.width * 0.78, y: size.height * 0.25),
                CGPoint(x: size.width * 0.22, y: size.height * 0.75),
                CGPoint(x: size.width * 0.78, y: size.height * 0.75),
            ]
            for spot in spots {
                context.fill(Path(CGRect(x: spot.x - thick / 2, y: spot.y - arm, width: thick, height: arm * 2)), with: .color(red))
                context.fill(Path(CGRect(x: spot.x - arm, y: spot.y - thick / 2, width: arm * 2, height: thick)), with: .color(red))
            }
        }
        .frame(width: 28, height: 20)
        .clipShape(RoundedRectangle(cornerRadius: 3))
        .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Theme.hairline, lineWidth: 1))
        .accessibilityLabel(Words(lang: lang).pick("საქართველო", "Georgia", "Грузия"))
    }
}

private struct AuthBackdrop: View {
    var body: some View {
        LinearGradient(colors: [Theme.navy, Theme.navyDeep], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
    }
}

#Preview("Login") {
    AuthView(preview: .login).environment(AppModel()).environment(\.appLanguage, "ka")
}

#Preview("Login error") {
    AuthView(preview: .login, error: Copy.text("ka", .badLogin)).environment(AppModel()).environment(\.appLanguage, "ka")
}

#Preview("Login invalid phone") {
    AuthView(preview: .login, phone: "123", error: Copy.text("ka", .invalidPhone)).environment(AppModel()).environment(\.appLanguage, "ka")
}

#Preview("Login notice") {
    AuthView(preview: .login, notice: Copy.text("ka", .passwordChanged)).environment(AppModel()).environment(\.appLanguage, "ka")
}

#Preview("Register 1") {
    AuthView(preview: .registerPhone).environment(AppModel()).environment(\.appLanguage, "ka")
}

#Preview("Register 1 error") {
    AuthView(preview: .registerPhone, phone: "123", error: Copy.text("ka", .invalidPhone)).environment(AppModel()).environment(\.appLanguage, "ka")
}

#Preview("Register 2") {
    AuthView(preview: .registerCode, notice: Copy.text("ka", .smsHint)).environment(AppModel()).environment(\.appLanguage, "ka")
}

#Preview("Register 2 error") {
    AuthView(preview: .registerCode, code: "12", error: Copy.text("ka", .smsCode)).environment(AppModel()).environment(\.appLanguage, "ka")
}

#Preview("Register 3") {
    AuthView(preview: .registerPassword).environment(AppModel()).environment(\.appLanguage, "ka")
}

#Preview("Register 3 error") {
    AuthView(preview: .registerPassword, password: "123", error: Copy.text("ka", .shortPassword)).environment(AppModel()).environment(\.appLanguage, "ka")
}

#Preview("Reset 1") {
    AuthView(preview: .resetPhone).environment(AppModel()).environment(\.appLanguage, "ka")
}

#Preview("Reset 1 error") {
    AuthView(preview: .resetPhone, phone: "123", error: Copy.text("ka", .invalidPhone)).environment(AppModel()).environment(\.appLanguage, "ka")
}

#Preview("Reset 2") {
    AuthView(preview: .resetCode, notice: Copy.text("ka", .smsHint)).environment(AppModel()).environment(\.appLanguage, "ka")
}

#Preview("Reset 2 error") {
    AuthView(preview: .resetCode, code: "12", error: Copy.text("ka", .smsCode)).environment(AppModel()).environment(\.appLanguage, "ka")
}

#Preview("Reset 3") {
    AuthView(preview: .resetPassword).environment(AppModel()).environment(\.appLanguage, "ka")
}

#Preview("Reset 3 error") {
    AuthView(preview: .resetPassword, password: "123", error: Copy.text("ka", .shortPassword)).environment(AppModel()).environment(\.appLanguage, "ka")
}

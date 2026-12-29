import SwiftUI

struct AuthView: View {
    @Environment(AppModel.self) private var app
    @State private var step: Step
    @State private var phone: String
    @State private var agreed = false
    @State private var resendAt = Date.distantPast
    @State private var code: String
    @State private var tempCode = ""
    @State private var notice: String
    @State private var error: String
    @State private var busy = false
    @State private var password = ""
    @State private var showPassword = false
    @FocusState private var focused: Field?
    @State private var phoneFocused = false
    @State private var passwordFocused = false
    private static let sheetBottom = "auth-sheet-bottom"

    /// The phone number, then a one-time SMS code (2026-12-18). A password is optional (2026-12-26): drivers who
    /// set one in their profile, or got one from an admin, may sign in with it instead.
    fileprivate enum Step { case phone, code, password }
    private enum Field { case phone, code, password }

    init() {
        _step = State(initialValue: .phone)
        _phone = State(initialValue: "")
        _code = State(initialValue: "")
        _notice = State(initialValue: "")
        _error = State(initialValue: "")
    }

    fileprivate init(preview step: Step, phone: String = "599 12 34 56", code: String = "", error: String = "", notice: String = "") {
        _step = State(initialValue: step)
        _phone = State(initialValue: phone)
        _code = State(initialValue: code)
        _notice = State(initialValue: notice)
        _error = State(initialValue: error)
    }

    var body: some View {
        // One scroll view at all times, filling the screen when the form fits. (A ViewThatFits here swapped to a
        // second copy of the form when the keyboard opened, which threw away the focused phone field: the
        // keyboard closed again and the caret jumped.) With the keyboard up the form scrolls to its fields.
        GeometryReader { geometry in
            ScrollViewReader { proxy in
                ScrollView {
                    // idealHeight turns the scroll view's open height into the screen's, so the spacers push the
                    // sheet to the bottom; a taller form simply grows and scrolls.
                    layout
                        .frame(minHeight: geometry.size.height, idealHeight: geometry.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollDismissesKeyboard(.interactively)
                // The keyboard is still rising when a field reports focus: scroll now and once more when it is up,
                // so the button below the field ends up above the keyboard (2026-12-29 test: on iPhone SE the
                // phone keyboard covered "Get a code").
                .onChange(of: keyboardUp) { _, on in
                    guard on else { return }
                    withAnimation { proxy.scrollTo(Self.sheetBottom, anchor: .bottom) }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        withAnimation { proxy.scrollTo(Self.sheetBottom, anchor: .bottom) }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // The white sheet sits inside the scroll view, which stops at the home indicator: this strip behind it
        // carries the white down to the screen's edge.
        .background(alignment: .bottom) {
            Theme.surface.frame(height: 120).ignoresSafeArea(.container, edges: .bottom)
        }
        .background { AuthBackdrop() }
        // With the keyboard up the form scrolls the logo upwards: the status bar keeps its own navy strip,
        // so the logo and the language button never run under the clock and battery.
        // The backdrop starts at Theme.navy, so the strip matches it.
        .overlay(alignment: .top) {
            Color.clear
                .frame(height: 0)
                .background(Theme.navy, ignoresSafeAreaEdges: .top)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .onChange(of: phone) { _, value in
            let next = PhoneTextField.grouped(value)
            if next != value { phone = next }
        }
        .onChange(of: code) { _, value in
            let next = String(value.filter(\.isNumber).prefix(6))
            if next != value { code = next }
            // The code filled in from the SMS: sign in without another tap.
            if next.count == 6, step == .code, !busy { submit() }
        }
        // An invite link that could not sign in (spent, expired) says why here.
        .onChange(of: app.linkError, initial: true) { _, value in
            if !value.isEmpty { error = value }
        }
    }

    /// A field is being typed in.
    private var keyboardUp: Bool { phoneFocused || passwordFocused || focused != nil }

    private var layout: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Spacer(minLength: 8)
                hero
                Spacer(minLength: keyboardUp ? 16 : 32)
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // A tap on the navy part closes the keyboard (the number pad has no key for it).
            .contentShape(Rectangle())
            .onTapGesture { closeKeyboard() }
            sheet
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: welcome ? 28 : Theme.Space.s16) {
            HStack(alignment: .top) {
                AutopassLogo(onNavy: true)
                    .frame(height: 88, alignment: .leading)
                Spacer(minLength: Theme.Space.s8)
                languageMenu
            }
            if !welcome {
                Text(mintLabel)
                    .appFont(size: 13, weight: .semibold, relativeTo: .footnote)
                    .foregroundStyle(Theme.mint)
                    .padding(.top, Theme.Space.s8)
            }
            Text(welcome ? w.pick("კეთილი იყოს\nთქვენი მობრძანება", "Welcome\nto Autopass", "Добро\nпожаловать") : title)
                .appFont(size: welcome ? 32 : 34, weight: .semibold, relativeTo: .largeTitle)
                .foregroundStyle(Theme.surface)
                .lineSpacing(welcome ? 4 : 0)
                .multilineTextAlignment(.leading)
                .lineLimit(welcome ? 2 : nil)
                .fixedSize(horizontal: false, vertical: true)
                // The line break is only for the eye: VoiceOver read "იყოსთქვენი" as one word.
                .accessibilityLabel((welcome ? w.pick("კეთილი იყოს\nთქვენი მობრძანება", "Welcome\nto Autopass", "Добро\nпожаловать") : title).replacingOccurrences(of: "\n", with: " "))
            // With the keyboard up the three tags make room for the form (on iPhone SE it did not fit).
            if welcome, !keyboardUp {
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
            if !welcome {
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
            // One card at a time: an error replaces the hint, and a hint the header already says is not repeated.
            if !error.isEmpty {
                banner(error, bad: true)
            } else if !notice.isEmpty, notice != subline {
                banner(notice, bad: false)
            }
            fields
            PrimaryButton(title: actionTitle, loading: busy, action: submit)
            if step != .code { switchMethod }
            if step == .phone { hint }
            Color.clear.frame(height: 1).id(Self.sheetBottom)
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
        Note(text: text, bad: bad)
    }

    @ViewBuilder
    private var fields: some View {
        if step == .phone {
            labeled(app.text(.phone)) { phoneField }
            consent
        } else if step == .password {
            labeled(app.text(.phone)) { phoneField }
            labeled(app.text(.password)) { passwordField }
            consent
        } else {
            labeled(app.text(.smsCode)) { codeField }
            codeActions
        }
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
            Button(w.changeNumber) { go(.phone) }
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
            // A tap on the flag or +995 focuses the number too. Kept off the text field itself, so its own
            // taps keep placing the caret.
            HStack(spacing: Theme.Space.s10) {
                GeorgiaFlag()
                Text("+995")
                    .appFont(.body, weight: .semibold)
                    .foregroundStyle(Theme.ink)
                Rectangle()
                    .fill(Theme.hairline)
                    .frame(width: 1, height: 22)
                    .accessibilityHidden(true)
            }
            .frame(height: Theme.Space.button)
            .contentShape(Rectangle())
            .onTapGesture { phoneFocused = true }
            .accessibilityHidden(true)
            // The field takes the box's full height: a tap above or below the digits used to miss it.
            PhoneTextField(text: $phone, focused: $phoneFocused, accessibilityLabel: "\(app.text(.phone)), +995")
                .frame(height: Theme.Space.button)
        }
        .padding(.horizontal, Theme.Space.s16)
        .frame(minHeight: Theme.Space.button)
        .background(Theme.fieldFill)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.field))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.field)
                .strokeBorder(phoneBad ? Theme.danger : (phoneFocused ? Theme.navy : Theme.fieldStroke), lineWidth: phoneBad || phoneFocused ? 2 : 1)
        )
    }

    private var codeField: some View {
        // The placeholder in the muted grey: the system's default one was hardly visible on the field.
        TextField("", text: $code, prompt: Text("000000").foregroundStyle(Theme.muted))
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

    private var hint: some View {
        Text(w.pick(
            "შესვლა შეუძლია მძღოლს, რომლის ნომერიც კომპანიამ ავტოპარკში დაამატა.",
            "Drivers whose number a company added to its fleet can sign in.",
            "Войти может водитель, чей номер компания добавила в автопарк."
        ))
        .appFont(.footnote)
        .foregroundStyle(Theme.muted)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, minHeight: 44)
    }

    private var mintLabel: String {
        "AUTOPASS · \(app.text(.login))"
    }

    private var title: String {
        app.text(.welcome)
    }

    private var subline: String {
        step == .code ? app.text(.smsHint) : app.text(.welcomeSub)
    }

    private var actionTitle: String {
        step == .phone ? w.pick("კოდის მიღება", "Get a code", "Получить код") : app.text(.login)
    }

    /// The hero with the welcome text: the phone and password steps, not the code step.
    private var welcome: Bool { step != .code }

    /// SMS code or password, whichever the driver prefers.
    private var switchMethod: some View {
        Button(step == .phone
            ? w.pick("პაროლით შესვლა", "Sign in with a password", "Войти по паролю")
            : w.pick("SMS კოდით შესვლა", "Sign in with an SMS code", "Войти по SMS-коду")
        ) {
            password = ""
            go(step == .phone ? .password : .phone)
        }
        .buttonStyle(.plain)
        .appFont(.subheadline, weight: .semibold)
        .foregroundStyle(Theme.navy)
        .frame(maxWidth: .infinity, minHeight: 44)
    }

    private var passwordField: some View {
        HStack(spacing: Theme.Space.s8) {
            LatinPasswordField(
                text: $password,
                placeholder: app.text(.password),
                visible: showPassword,
                onFocus: { passwordFocused = $0 },
                onReturn: { if !busy { submit() } }
            )
                .frame(height: Theme.Space.button)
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
                .strokeBorder(passwordBad ? Theme.danger : (passwordFocused ? Theme.navy : Theme.fieldStroke), lineWidth: passwordBad || passwordFocused ? 2 : 1)
        )
    }

    private var passwordBad: Bool {
        step == .password && (error == app.text(.badLogin) || error == enterPassword)
    }

    private var enterPassword: String {
        w.pick("შეიყვანეთ პაროლი", "Enter your password", "Введите пароль")
    }

    private var phoneBad: Bool { error == app.text(.invalidPhone) }
    private var codeBad: Bool { error == w.enterFullCode }
    private var consentBad: Bool { error == w.consentNeeded }

    private func go(_ next: Step) {
        step = next
        error = ""
        notice = ""
        code = ""
    }

    private func closeKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    private func submit() {
        error = ""
        app.linkError = ""
        Task { await run() }
    }

    private func run() async {
        busy = true
        defer { busy = false }
        do {
            switch step {
            case .phone:
                guard agreed else { error = w.consentNeeded; return }
                try await sendCode()
            case .code:
                guard code.count == 6, code.allSatisfy(\.isNumber) else { error = w.enterFullCode; return }
                try await app.signIn(tempCode: tempCode, code: code)
            case .password:
                guard let formatted = PhoneInput.api(phone) else { error = app.text(.invalidPhone); return }
                guard !password.isEmpty else { error = enterPassword; return }
                guard agreed else { error = w.consentNeeded; return }
                try await app.signIn(phone: formatted, password: password)
            }
        } catch APIError.rejected where step == .password {
            // 401: wrong number or password; the server's own text is Russian.
            error = app.text(.badLogin)
        } catch {
            self.error = app.describe(error)
            if step == .code { code = "" }
        }
    }

    private func sendCode() async throws {
        guard let formatted = PhoneInput.api(phone) else { error = app.text(.invalidPhone); return }
        let json = try await APIClient.shared.send("auth/code", method: "POST", body: ["phone": formatted], authorized: false)
        tempCode = json.string("temp_code") ?? ""
        guard !tempCode.isEmpty else { throw APIError.server(json.failureText ?? app.text(.errorGeneric)) }
        notice = json.string("delivery") == "simulated" ? app.text(.testSms) : app.text(.smsHint)
        resendAt = Date().addingTimeInterval(60)
        step = .code
        code = ""
        error = ""
        focused = .code
    }

    private func resend() {
        error = ""
        Task {
            busy = true
            defer { busy = false }
            do {
                try await sendCode()
            } catch {
                self.error = app.describe(error)
            }
        }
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

#Preview("Phone") {
    AuthView(preview: .phone).environment(AppModel()).environment(\.appLanguage, "ka")
}

#Preview("Phone error") {
    AuthView(preview: .phone, phone: "123", error: Copy.text("ka", .invalidPhone)).environment(AppModel()).environment(\.appLanguage, "ka")
}

#Preview("Code") {
    AuthView(preview: .code, notice: Copy.text("ka", .smsHint)).environment(AppModel()).environment(\.appLanguage, "ka")
}

#Preview("Code error") {
    AuthView(preview: .code, code: "12", error: Words(lang: "ka").enterFullCode).environment(AppModel()).environment(\.appLanguage, "ka")
}

#Preview("Password") {
    AuthView(preview: .password).environment(AppModel()).environment(\.appLanguage, "ka")
}

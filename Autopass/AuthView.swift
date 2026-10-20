import SwiftUI

struct AuthView: View {
    @Environment(AppModel.self) private var app
    @State private var step: Step = .login
    @State private var phone = ""
    @State private var password = ""
    @State private var code = ""
    @State private var tempCode = ""
    @State private var setupToken = ""
    @State private var notice = ""
    @State private var error = ""
    @State private var busy = false
    @State private var showPassword = false

    private enum Step { case login, registerPhone, registerCode, registerPassword, resetPhone, resetCode, resetPassword }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                panel
                    .padding(.top, -28)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.ink)
    }

    private var header: some View {
        ZStack(alignment: .topLeading) {
            Theme.foam
            RadialGradient(
                colors: [Theme.lime.opacity(0.45), Theme.lime.opacity(0)],
                center: UnitPoint(x: 0.72, y: 0.55),
                startRadius: 10,
                endRadius: 220
            )
            HStack(spacing: 8) {
                MarkView().frame(width: 28, height: 28)
                Text("autopass")
                    .font(.system(size: 22, weight: .heavy))
                    .foregroundStyle(Theme.ink)
            }
            .padding(.leading, 24)
            .padding(.top, 28)
            AsyncImage(url: Theme.sedan) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFit()
                }
            }
            .frame(width: 280, height: 170)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            .padding(.trailing, 8)
            .padding(.bottom, 18)
        }
        .frame(height: 300)
        .clipped()
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.system(size: 28, weight: .heavy))
                .foregroundStyle(.white)
            if step == .login {
                Text(app.text(.welcomeSub))
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.panelMuted)
                    .padding(.top, 6)
            }
            if !notice.isEmpty {
                Text(notice)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.lime)
                    .padding(.top, 16)
            }
            if !error.isEmpty {
                Text(error)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.danger)
                    .padding(.top, 16)
            }
            fields
                .padding(.top, 24)
            if step == .login {
                Button(app.text(.forgot)) { go(.resetPhone) }
                    .buttonStyle(.plain)
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(Theme.lime)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 18)
            }
            PrimaryButton(title: actionTitle, loading: busy, action: submit)
                .padding(.top, 18)
            links
                .padding(.top, 18)
        }
        .padding(.horizontal, 24)
        .padding(.top, 32)
        .padding(.bottom, 36)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.ink)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 32, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: 32))
    }

    @ViewBuilder
    private var fields: some View {
        if step == .login || step == .registerPhone || step == .resetPhone {
            darkLabel(app.text(.phone))
            phoneField
        }
        if step == .login || step == .registerPassword || step == .resetPassword {
            darkLabel(app.text(.password))
                .padding(.top, 16)
            passwordField
        }
        if step == .registerCode || step == .resetCode {
            darkLabel(app.text(.smsCode))
            darkField(text: $code, placeholder: "000000")
        }
    }

    private var phoneField: some View {
        HStack(spacing: 12) {
            Text("+995")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.panelMuted)
            Rectangle().fill(Theme.panelLine).frame(width: 1, height: 22)
            TextField("599 12 34 56", text: $phone)
                .keyboardType(.phonePad)
                .textContentType(.telephoneNumber)
                .foregroundStyle(.white)
                .font(.system(size: 16, weight: .semibold))
        }
        .padding(.horizontal, 16)
        .frame(height: 56)
        .background(Theme.panelField)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.panelLine, lineWidth: 1.5))
    }

    private var passwordField: some View {
        HStack(spacing: 8) {
            LatinPasswordField(text: $password, placeholder: app.text(.password), visible: showPassword)
            Button { showPassword.toggle() } label: {
                Image(systemName: showPassword ? "eye.slash" : "eye")
                    .foregroundStyle(Theme.panelMuted)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
        }
        .padding(.leading, 16)
        .frame(height: 56)
        .background(Theme.panelField)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.panelLine, lineWidth: 1.5))
    }

    private func darkField(text: Binding<String>, placeholder: String) -> some View {
        TextField(placeholder, text: text)
            .keyboardType(.numberPad)
            .textContentType(.oneTimeCode)
            .foregroundStyle(.white)
            .font(.system(size: 16, weight: .semibold))
            .padding(.horizontal, 16)
            .frame(height: 56)
            .background(Theme.panelField)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.panelLine, lineWidth: 1.5))
    }

    private func darkLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.panelMuted)
            .padding(.bottom, 8)
    }

    @ViewBuilder
    private var links: some View {
        if step == .login {
            HStack(spacing: 6) {
                Text(app.text(.noAccount))
                    .foregroundStyle(Theme.panelMuted)
                Button(app.text(.register)) { go(.registerPhone) }
                    .buttonStyle(.plain)
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(.white)
            }
            .font(.system(size: 15, weight: .medium))
            .frame(maxWidth: .infinity)
        } else {
            Button(app.text(.login)) { go(.login) }
                .buttonStyle(.plain)
                .font(.system(size: 15, weight: .heavy))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
        }
    }

    private var title: String {
        switch step {
        case .login: return app.text(.welcome)
        case .registerPhone, .registerCode, .registerPassword: return app.text(.register)
        case .resetPhone, .resetCode, .resetPassword: return app.text(.forgot)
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

    private func go(_ next: Step) {
        step = next
        error = ""
        notice = ""
        code = ""
        password = ""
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
                try await sendCode(path: "register", next: .registerCode)
            case .registerCode:
                try await verify(path: "register/verify", next: .registerPassword)
            case .registerPassword:
                guard password.count >= 6 else { error = app.text(.shortPassword); return }
                try await app.finishRegistration(setupToken: setupToken, password: password)
            case .resetPhone:
                try await sendCode(path: "change_password", next: .resetCode)
            case .resetCode:
                try await verify(path: "change_password/verify", next: .resetPassword)
            case .resetPassword:
                guard password.count >= 6 else { error = app.text(.shortPassword); return }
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
        let raw = app.describe(thrown).lowercased()
        if raw.contains("6"), raw.contains("парол") || raw.contains("password") || raw.contains("პაროლ") {
            return app.text(.shortPassword)
        }
        return app.text(.badLogin)
    }

    private func sendCode(path: String, next: Step) async throws {
        guard let formatted = PhoneInput.api(phone) else { error = app.text(.invalidPhone); return }
        let json = try await APIClient.shared.send(path, method: "POST", body: ["phone": formatted], authorized: false)
        tempCode = json.string("temp_code") ?? ""
        guard !tempCode.isEmpty else { throw APIError.server(json.failureText ?? app.text(.errorGeneric)) }
        notice = json.string("delivery") == "simulated" ? app.text(.testSms) : app.text(.smsHint)
        step = next
        error = ""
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
}

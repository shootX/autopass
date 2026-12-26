import SwiftUI

/// Profile > Set a password / Change password (2026-12-26). The password is optional: the SMS code always works.
/// A code to the account's own number confirms it; the other devices are signed out, this one stays signed in.
struct PasswordView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.appLanguage) private var lang
    @Environment(\.dismiss) private var dismiss
    @State private var tempCode = ""
    @State private var code = ""
    @State private var password = ""
    @State private var repeatPassword = ""
    @State private var notice = ""
    @State private var error = ""
    @State private var busy = false

    static let minLength = 8

    static func title(_ hasPassword: Bool, _ w: Words) -> String {
        hasPassword ? w.changePassword : w.pick("პაროლის დაყენება", "Set a password", "Задать пароль")
    }

    private var w: Words { Words(lang: lang) }

    var body: some View {
        Screen {
            if tempCode.isEmpty {
                Text(w.pick(
                    "პაროლით შესვლა სურვილისამებრია: SMS კოდით შესვლა ისევ იმუშავებს. დასადასტურებლად კოდს გამოგიგზავნით ნომერზე \(spokenPhone(app.user?.phone ?? "")).",
                    "A password is optional: signing in with an SMS code keeps working. To confirm, we'll text a code to \(spokenPhone(app.user?.phone ?? "")).",
                    "Пароль необязателен: вход по SMS-коду продолжит работать. Для подтверждения отправим код на \(spokenPhone(app.user?.phone ?? ""))."
                ))
                .textSecondary()
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
                if !error.isEmpty { Note(text: error, bad: true) }
                PrimaryButton(title: w.sendCode, loading: busy, action: send)
            } else {
                Entry(title: app.text(.smsCode), text: $code, kind: .code)
                Entry(title: w.newPassword, text: $password, secure: true, kind: .password)
                Entry(title: w.repeatPassword, text: $repeatPassword, secure: true, kind: .password)
                Text(w.pick("მინიმუმ \(Self.minLength) სიმბოლო", "At least \(Self.minLength) characters", "Не меньше \(Self.minLength) символов"))
                    .appFont(.footnote)
                    .foregroundStyle(Theme.muted)
                if !notice.isEmpty, error.isEmpty { Note(text: notice) }
                if !error.isEmpty { Note(text: error, bad: true) }
                PrimaryButton(title: app.text(.save), loading: busy, action: submit)
                Button(w.resend, action: send)
                    .buttonStyle(.plain)
                    .appFont(.subheadline, weight: .semibold)
                    .foregroundStyle(Theme.navy)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .disabled(busy)
            }
        }
        .navigationTitle(Self.title(app.user?.hasPassword == true, w))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }

    private func send() {
        run {
            let json = try await APIClient.shared.send("password/code", method: "POST")
            guard let temp = json.string("temp_code"), !temp.isEmpty else {
                throw APIError.server(json.failureText ?? app.text(.errorGeneric))
            }
            tempCode = temp
            code = ""
            notice = json.string("delivery") == "simulated" ? app.text(.testSms) : app.text(.smsHint)
        }
    }

    private func submit() {
        guard code.count == 6, code.allSatisfy(\.isNumber) else {
            error = w.enterFullCode
            return
        }
        guard password.count >= Self.minLength else {
            error = app.text(.shortPassword)
            return
        }
        guard password == repeatPassword else {
            error = w.passwordsDiffer
            return
        }
        run {
            let json = try await APIClient.shared.send(
                "password",
                method: "POST",
                body: ["temp_code": tempCode, "code": code, "password": password]
            )
            app.passwordSet(json)
            dismiss()
        }
    }

    private func run(_ work: @escaping () async throws -> Void) {
        busy = true
        Task {
            defer { busy = false }
            do {
                try await work()
                error = ""
            } catch {
                self.error = app.describe(error)
            }
        }
    }
}

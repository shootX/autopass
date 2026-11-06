import SwiftUI
import UIKit

/// The three push switches the server keeps, plus the system permission they depend on.
struct NotificationSettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.appLanguage) private var lang
    @Environment(\.openURL) private var openURL
    @State private var booking = true
    @State private var renewal = true
    @State private var promo = true
    @State private var allowed = true
    @State private var loaded = false
    @State private var error = ""
    /// What the server has: the switches go back to it when a save fails.
    @State private var saved: [Bool] = []
    @State private var saving = false

    private var w: Words { Words(lang: lang) }

    var body: some View {
        Screen {
            if !allowed {
                Note(text: w.pushBlocked, bad: true)
                GhostButton(title: w.openSettings) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            }
            VStack(spacing: 0) {
                toggle(w.pushBooking, w.pushBookingHint, $booking, divider: true)
                toggle(w.pushRenewal, w.pushRenewalHint, $renewal, divider: true)
                toggle(w.pushPromo, w.pushPromoHint, $promo, divider: false)
            }
            // One save at a time, so two quick taps can't race and leave the server on the older answer.
            .disabled(saving)
            .card(Theme.Radius.list)
            if !error.isEmpty { Note(text: error, bad: true) }
        }
        .navigationTitle(w.notifications)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .task {
            booking = app.user?.pushBooking ?? true
            renewal = app.user?.pushRenewal ?? true
            promo = app.user?.pushPromo ?? true
            saved = [booking, renewal, promo]
            allowed = await PushRegistration.systemAllowed()
            loaded = true
        }
        .onChange(of: [booking, renewal, promo]) { _, values in
            guard loaded, !saving, values != saved else { return }
            save(values)
        }
    }

    private func toggle(_ title: String, _ hint: String, _ value: Binding<Bool>, divider: Bool) -> some View {
        Toggle(isOn: value) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .textBodyStrong()
                    .foregroundStyle(Theme.ink)
                Text(hint)
                    .textSecondary()
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(Theme.navy)
        .padding(.horizontal, Theme.Space.s16)
        .padding(.vertical, Theme.Space.s12)
        .frame(minHeight: Theme.Space.row)
        .overlay(alignment: .bottom) {
            if divider {
                Rectangle()
                    .fill(Theme.hairline)
                    .frame(height: 1)
                    .padding(.leading, Theme.Space.s16)
            }
        }
    }

    private func save(_ values: [Bool]) {
        saving = true
        Task {
            defer { saving = false }
            do {
                try await app.savePushSettings(booking: values[0], renewal: values[1], promo: values[2])
                saved = values
                error = ""
            } catch {
                self.error = app.describe(error)
                // Show what the server kept, not the tap that failed.
                booking = saved[0]
                renewal = saved[1]
                promo = saved[2]
            }
        }
    }
}

/// New phone number: SMS to the new number, then the 6-digit code.
struct ChangePhoneView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.appLanguage) private var lang
    @Environment(\.dismiss) private var dismiss
    @State private var phone = ""
    @State private var code = ""
    @State private var tempCode = ""
    @State private var sentTo = ""
    @State private var notice = ""
    @State private var error = ""
    @State private var busy = false

    private var w: Words { Words(lang: lang) }

    var body: some View {
        Screen {
            if let current = app.user?.phone, !current.isEmpty {
                Text(w.currentPhone(spokenPhone(current)))
                    .textSecondary()
                    .foregroundStyle(Theme.muted)
            }
            if tempCode.isEmpty {
                Entry(title: w.newPhone, text: $phone, kind: .phone)
                if !error.isEmpty { Note(text: error, bad: true) }
                PrimaryButton(title: app.text(.next), loading: busy, action: send)
            } else {
                Entry(title: app.text(.smsCode), text: $code, kind: .code)
                if !notice.isEmpty { Note(text: notice) }
                if !error.isEmpty { Note(text: error, bad: true) }
                PrimaryButton(title: app.text(.save), loading: busy, action: confirm)
                TextButton(title: w.otherNumber) {
                    tempCode = ""
                    code = ""
                    error = ""
                }
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle(w.changePhone)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }

    private func send() {
        guard let formatted = PhoneInput.api(phone) else {
            error = app.text(.invalidPhone)
            return
        }
        busy = true
        Task {
            defer { busy = false }
            do {
                let sent = try await app.requestPhoneChange(formatted)
                tempCode = sent.tempCode
                sentTo = formatted
                notice = sent.simulated ? app.text(.testSms) : app.text(.smsHint)
                error = ""
            } catch {
                self.error = app.describe(error)
            }
        }
    }

    private func confirm() {
        guard code.count == 6, code.allSatisfy(\.isNumber) else {
            error = app.text(.smsCode)
            return
        }
        busy = true
        Task {
            defer { busy = false }
            do {
                try await app.confirmPhoneChange(phone: sentTo, tempCode: tempCode, code: code)
                dismiss()
            } catch {
                self.error = app.describe(error)
            }
        }
    }
}

/// E-mail with a code sent to it; a verified address shows a tag.
struct EmailView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.appLanguage) private var lang
    @State private var email = ""
    @State private var code = ""
    @State private var sent = false
    @State private var notice = ""
    @State private var error = ""
    @State private var busy = false

    private var w: Words { Words(lang: lang) }

    var body: some View {
        Screen {
            if let current = app.user?.email, !current.isEmpty {
                HStack(spacing: Theme.Space.s8) {
                    Text(current)
                        .textBodyStrong()
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: Theme.Space.s8)
                    Tag(text: app.user?.emailVerified == true ? w.verified : w.notVerified, kind: app.user?.emailVerified == true ? .ok : .warn)
                }
                .accessibilityElement(children: .combine)
            }
            if sent {
                Entry(title: w.emailCode, text: $code, kind: .code)
                if !notice.isEmpty { Note(text: notice) }
                if !error.isEmpty { Note(text: error, bad: true) }
                PrimaryButton(title: w.confirm, loading: busy, action: confirm)
                TextButton(title: w.resend) { send() }
                    .disabled(busy)
                    .frame(maxWidth: .infinity)
            } else {
                Entry(title: w.email, text: $email, kind: .email)
                if !notice.isEmpty { Note(text: notice) }
                if !error.isEmpty { Note(text: error, bad: true) }
                PrimaryButton(title: w.sendCode, loading: busy, action: send)
            }
        }
        .navigationTitle(w.email)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .onAppear {
            if email.isEmpty { email = app.user?.email ?? "" }
        }
    }

    private func send() {
        let value = email.trimmed
        guard value.contains("@"), value.contains(".") else {
            error = w.badEmail
            return
        }
        busy = true
        Task {
            defer { busy = false }
            do {
                try await app.requestEmail(value)
                sent = true
                notice = w.emailSent(value)
                error = ""
            } catch {
                self.error = app.describe(error)
            }
        }
    }

    private func confirm() {
        guard !code.trimmed.isEmpty else {
            error = w.emailCode
            return
        }
        busy = true
        Task {
            defer { busy = false }
            do {
                try await app.confirmEmail(code.trimmed)
                sent = false
                code = ""
                notice = w.emailVerified
                error = ""
            } catch {
                self.error = app.describe(error)
            }
        }
    }
}

/// New password through the same SMS check as "forgot password", sent to the signed-in number.
struct ChangePasswordView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.appLanguage) private var lang
    @Environment(\.dismiss) private var dismiss
    @State private var tempCode = ""
    @State private var setupToken = ""
    @State private var code = ""
    @State private var password = ""
    @State private var repeatPassword = ""
    @State private var notice = ""
    @State private var error = ""
    @State private var busy = false

    private var w: Words { Words(lang: lang) }

    var body: some View {
        Screen {
            if tempCode.isEmpty {
                Text(w.passwordSmsHint(spokenPhone(app.user?.phone ?? "")))
                    .textSecondary()
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                if !error.isEmpty { Note(text: error, bad: true) }
                PrimaryButton(title: w.sendCode, loading: busy, action: send)
            } else if setupToken.isEmpty {
                Entry(title: app.text(.smsCode), text: $code, kind: .code)
                if !notice.isEmpty { Note(text: notice) }
                if !error.isEmpty { Note(text: error, bad: true) }
                PrimaryButton(title: app.text(.next), loading: busy, action: verify)
            } else {
                Entry(title: w.newPassword, text: $password, secure: true, kind: .password)
                Entry(title: w.repeatPassword, text: $repeatPassword, secure: true, kind: .password)
                if !error.isEmpty { Note(text: error, bad: true) }
                PrimaryButton(title: app.text(.save), loading: busy, action: submit)
            }
        }
        .navigationTitle(w.changePassword)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }

    private func send() {
        guard let phone = PhoneInput.api(app.user?.phone ?? "") else {
            error = app.text(.invalidPhone)
            return
        }
        run {
            let json = try await APIClient.shared.send("change_password", method: "POST", body: ["phone": phone], authorized: false)
            guard let temp = json.string("temp_code"), !temp.isEmpty else {
                throw APIError.server(json.failureText ?? app.text(.errorGeneric))
            }
            tempCode = temp
            notice = json.string("delivery") == "simulated" ? app.text(.testSms) : app.text(.smsHint)
        }
    }

    private func verify() {
        guard code.count == 6, code.allSatisfy(\.isNumber) else {
            error = app.text(.smsCode)
            return
        }
        run {
            let json = try await APIClient.shared.send("change_password/verify", method: "POST", body: ["temp_code": tempCode, "code": code], authorized: false)
            let token = json.string("setup_token") ?? ""
            guard token.count >= 20 else { throw APIError.server(json.failureText ?? app.text(.errorGeneric)) }
            setupToken = token
        }
    }

    private func submit() {
        guard password.count >= 6 else {
            error = app.text(.shortPassword)
            return
        }
        guard password == repeatPassword else {
            error = w.passwordsDiffer
            return
        }
        run {
            _ = try await APIClient.shared.send("change_password/verify_submit", method: "POST", body: ["setup_token": setupToken, "password": password], authorized: false)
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

/// Questions and contacts the admin edits under Site → App content.
struct HelpView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.appLanguage) private var lang
    @Environment(\.openURL) private var openURL
    @State private var faq: [FaqItem] = []
    @State private var contacts: ContactInfo?
    @State private var open: Int?
    @State private var loading = true
    @State private var error = ""

    private var w: Words { Words(lang: lang) }

    var body: some View {
        Screen {
            if let contacts { contactList(contacts) }
            if !faq.isEmpty {
                SectionHeader(title: w.faq)
                    .padding(.top, Theme.Space.s8)
                VStack(spacing: 0) {
                    ForEach(Array(faq.enumerated()), id: \.element.id) { index, item in
                        question(item, divider: index < faq.count - 1)
                    }
                }
                .card(Theme.Radius.list)
            }
            if loading, faq.isEmpty, contacts == nil {
                ProgressView().frame(maxWidth: .infinity).padding(.top, Theme.Space.s28)
            }
            if !error.isEmpty { Note(text: error, bad: true) }
        }
        .navigationTitle(w.help)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .task { await load() }
    }

    private func contactList(_ info: ContactInfo) -> some View {
        let rows: [(icon: String, title: String, value: String, url: URL?)] = [
            ("phone", app.text(.call), info.phone, URL(string: "tel:\(info.phone.filter { $0.isNumber || $0 == "+" })")),
            ("envelope", w.email, info.email, URL(string: "mailto:\(info.email)")),
            ("globe", w.website, info.website, URL(string: info.website.hasPrefix("http") ? info.website : "https://\(info.website)")),
            ("mappin", w.address, info.address, nil),
            ("clock", w.hours, info.hours, nil),
        ].filter { !$0.value.isEmpty }
        return ListGroup {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                ListRow(icon: row.icon, title: row.title, subtitle: row.value, showsChevron: row.url != nil, showsDivider: index < rows.count - 1) {
                    if let url = row.url { openURL(url) }
                }
            }
        }
    }

    private func question(_ item: FaqItem, divider: Bool) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.s8) {
            Button {
                withAnimation(.easeOut(duration: 0.2)) { open = open == item.id ? nil : item.id }
            } label: {
                HStack(alignment: .top, spacing: Theme.Space.s12) {
                    Text(item.question)
                        .textBodyStrong()
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: Theme.Space.s8)
                    Image(systemName: open == item.id ? "chevron.up" : "chevron.down")
                        .foregroundStyle(Theme.muted)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if open == item.id {
                Text(item.answer)
                    .textSecondary()
                    .foregroundStyle(Theme.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, Theme.Space.s16)
        .padding(.vertical, Theme.Space.s8)
        .overlay(alignment: .bottom) {
            if divider {
                Rectangle()
                    .fill(Theme.hairline)
                    .frame(height: 1)
                    .padding(.leading, Theme.Space.s16)
            }
        }
    }

    private func load() async {
        defer { loading = false }
        // Apart: the support contacts matter most exactly when something else (like the FAQ) fails.
        async let faqLoad = app.loadFaq()
        async let contactsLoad = app.loadContacts()
        var failure: Error?
        do { faq = try await faqLoad } catch { failure = error }
        do { contacts = try await contactsLoad } catch { failure = failure ?? error }
        error = failure.map { app.describe($0) } ?? ""
    }
}

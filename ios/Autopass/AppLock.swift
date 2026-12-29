import CryptoKit
import LocalAuthentication
import Security
import SwiftUI

/// Quick unlock (2026-12-18). After signing in with an SMS code the driver may set a 4-digit PIN and turn on
/// Face ID / Touch ID. It all stays on this phone: the PIN never goes to the server. The app locks when it
/// starts and when it comes back after 5 minutes or more in the background. Five wrong PINs sign out, and
/// signing out forgets the PIN.
@MainActor
@Observable
final class AppLock {
    static let pinLength = 4
    static let maxTries = 5
    static let backgroundLimit: TimeInterval = 5 * 60

    private(set) var locked = false
    private(set) var hasPin = PinStore.read() != nil
    private(set) var biometricsOn = UserDefaults.standard.bool(forKey: Keys.biometrics)
    /// Kept on the phone, so closing and reopening the app does not give five new tries.
    private(set) var failures = UserDefaults.standard.integer(forKey: Keys.failures) {
        didSet { UserDefaults.standard.set(failures, forKey: Keys.failures) }
    }
    private var backgroundedAt: Date?

    private enum Keys {
        static let biometrics = "autopass.lock.biometrics"
        static let domain = "autopass.lock.domain"
        static let offered = "autopass.lock.offered"
        static let failures = "autopass.lock.failures"
    }

    /// The offer to set a PIN was shown once (taken or not).
    var offered: Bool { UserDefaults.standard.bool(forKey: Keys.offered) }

    var exhausted: Bool { failures >= Self.maxTries }

    func markOffered() {
        UserDefaults.standard.set(true, forKey: Keys.offered)
    }

    /// At launch, with a saved session.
    func lockIfSet() {
        guard hasPin else { return }
        locked = true
    }

    func enteredBackground() {
        backgroundedAt = Date()
    }

    func becameActive() {
        guard let since = backgroundedAt else { return }
        backgroundedAt = nil
        if hasPin, Date().timeIntervalSince(since) >= Self.backgroundLimit {
            locked = true
        }
    }

    func setPin(_ pin: String) {
        PinStore.save(pin)
        hasPin = true
        markOffered()
    }

    /// true when the PIN is right; a wrong one counts towards the five tries.
    func check(_ pin: String) -> Bool {
        guard verify(pin) else { return false }
        locked = false
        return true
    }

    /// The current PIN, asked before it is changed or turned off; wrong ones count towards the same five tries.
    func verify(_ pin: String) -> Bool {
        if PinStore.matches(pin) {
            failures = 0
            return true
        }
        failures += 1
        return false
    }

    static var biometricsAvailable: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
    }

    static var biometryIcon: String {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        return context.biometryType == .touchID ? "touchid" : "faceid"
    }

    /// Face ID (not Touch ID): the copy says "face", not "face or finger".
    static var usesFace: Bool {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        return context.biometryType != .touchID
    }

    static var biometryName: String {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        return context.biometryType == .touchID ? "Touch ID" : "Face ID"
    }

    func enableBiometrics(reason: String) async -> Bool {
        let context = LAContext()
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) else { return false }
        guard (try? await context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason)) == true else {
            return false
        }
        UserDefaults.standard.set(context.evaluatedPolicyDomainState, forKey: Keys.domain)
        UserDefaults.standard.set(true, forKey: Keys.biometrics)
        biometricsOn = true
        return true
    }

    func disableBiometrics() {
        UserDefaults.standard.removeObject(forKey: Keys.domain)
        UserDefaults.standard.set(false, forKey: Keys.biometrics)
        biometricsOn = false
    }

    /// A face or finger added to the phone since Face ID / Touch ID was turned on here switches it off:
    /// then only the PIN opens the app.
    func unlockWithBiometrics(reason: String) async {
        guard biometricsOn, locked else { return }
        let context = LAContext()
        context.localizedFallbackTitle = ""
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) else { return }
        if let saved = UserDefaults.standard.data(forKey: Keys.domain), saved != context.evaluatedPolicyDomainState {
            disableBiometrics()
            return
        }
        if (try? await context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason)) == true {
            locked = false
            failures = 0
        }
    }

    /// The driver turned quick unlock off in the profile.
    func turnOff() {
        PinStore.clear()
        hasPin = false
        locked = false
        failures = 0
        disableBiometrics()
    }

    /// Signing out: the PIN belongs to the session, and the next sign-in offers it again.
    func reset() {
        turnOff()
        UserDefaults.standard.removeObject(forKey: Keys.offered)
    }
}

/// The PIN as a salted SHA-256 in the Keychain, readable only on this phone while it is unlocked.
enum PinStore {
    private static let service = "cc.socialsave.autopass"
    private static let account = "app_pin"

    static func save(_ pin: String) {
        var salt = Data(count: 16)
        let status = salt.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, 16, $0.baseAddress!) }
        guard status == errSecSuccess else { return }
        let value = salt.base64EncodedString() + ":" + digest(pin, salt: salt)
        clear()
        var insert = base()
        insert[kSecValueData as String] = Data(value.utf8)
        insert[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        SecItemAdd(insert as CFDictionary, nil)
    }

    static func read() -> String? {
        var query = base()
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data,
              let value = String(data: data, encoding: .utf8),
              !value.isEmpty else { return nil }
        return value
    }

    static func matches(_ pin: String) -> Bool {
        guard let stored = read() else { return false }
        let parts = stored.split(separator: ":", maxSplits: 1).map(String.init)
        guard parts.count == 2, let salt = Data(base64Encoded: parts[0]) else { return false }
        return digest(pin, salt: salt) == parts[1]
    }

    static func clear() {
        SecItemDelete(base() as CFDictionary)
    }

    private static func digest(_ pin: String, salt: Data) -> String {
        var data = salt
        data.append(Data(pin.utf8))
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private static func base() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }
}

// MARK: - Views

struct PinDots: View {
    let count: Int
    var tint: Color = Theme.mint

    var body: some View {
        HStack(spacing: 18) {
            ForEach(0..<AppLock.pinLength, id: \.self) { index in
                Circle()
                    .fill(index < count ? tint : Color.white.opacity(0.25))
                    .frame(width: 14, height: 14)
            }
        }
        .accessibilityHidden(true)
    }
}

struct PinPad: View {
    @Environment(\.appLanguage) private var lang
    @Binding var pin: String
    var biometryIcon: String? = nil
    var onBiometry: () -> Void = {}
    let onFilled: (String) -> Void

    private let rows: [[String]] = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["bio", "0", "del"]]

    var body: some View {
        VStack(spacing: 14) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 24) {
                    ForEach(row, id: \.self) { key in
                        keyView(key)
                    }
                }
            }
        }
        .foregroundStyle(Theme.surface)
    }

    @ViewBuilder
    private func keyView(_ key: String) -> some View {
        switch key {
        case "bio":
            if let biometryIcon {
                Button(action: onBiometry) {
                    Image(systemName: biometryIcon)
                        .font(.system(size: 28))
                        .frame(width: 76, height: 76)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(AppLock.biometryName)
            } else {
                Color.clear.frame(width: 76, height: 76)
            }
        case "del":
            Button {
                if !pin.isEmpty { pin.removeLast() }
            } label: {
                Image(systemName: "delete.left")
                    .font(.system(size: 24))
                    .frame(width: 76, height: 76)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Words(lang: lang).pick("წაშლა", "Delete", "Удалить"))
        default:
            Button {
                press(key)
            } label: {
                Text(key)
                    .font(.system(size: 30, weight: .medium))
                    .frame(width: 76, height: 76)
                    .background(Circle().fill(Color.white.opacity(0.12)))
            }
            .buttonStyle(.plain)
        }
    }

    private func press(_ digit: String) {
        guard pin.count < AppLock.pinLength else { return }
        pin.append(digit)
        if pin.count == AppLock.pinLength {
            onFilled(pin)
        }
    }
}

/// Covers the app until the PIN or Face ID / Touch ID opens it.
struct LockView: View {
    @Environment(AppModel.self) private var app
    @State private var pin = ""
    @State private var error = ""

    private var w: Words { Words(lang: app.lang) }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.navy, Theme.navyDeep], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 22) {
                Spacer(minLength: 12)
                AutopassLogo(onNavy: true)
                    .frame(height: 56)
                Text(w.pick("შეიყვანეთ PIN", "Enter your PIN", "Введите PIN"))
                    .appFont(size: 22, weight: .semibold, relativeTo: .title2)
                    .foregroundStyle(Theme.surface)
                PinDots(count: pin.count)
                Text(error)
                    .appFont(.footnote, weight: .semibold)
                    .foregroundStyle(Theme.mint)
                    .multilineTextAlignment(.center)
                    .frame(minHeight: 20)
                PinPad(
                    pin: $pin,
                    biometryIcon: app.lock.biometricsOn ? AppLock.biometryIcon : nil,
                    onBiometry: { Task { await biometrics() } },
                    onFilled: check
                )
                Button(w.pick("დაგავიწყდათ PIN? შედით თავიდან", "Forgot your PIN? Sign in again", "Забыли PIN? Войдите заново")) {
                    Task { await app.forceSignOut() }
                }
                .buttonStyle(.plain)
                .appFont(.subheadline, weight: .semibold)
                .foregroundStyle(Theme.onNavyMuted)
                .frame(minHeight: 44)
                Spacer(minLength: 12)
            }
            .padding(.horizontal, 24)
        }
        .task { await biometrics() }
    }

    private func biometrics() async {
        // The app was closed right after the fifth wrong PIN: sign out now.
        if app.lock.exhausted {
            await app.signOutAfterWrongPins()
            return
        }
        await app.lock.unlockWithBiometrics(reason: w.pick("Autopass-ის გახსნა", "Open Autopass", "Открыть Autopass"))
    }

    private func check(_ value: String) {
        pin = ""
        if app.lock.check(value) {
            error = ""
            return
        }
        if app.lock.exhausted {
            Task { await app.signOutAfterWrongPins() }
            return
        }
        let left = AppLock.maxTries - app.lock.failures
        error = w.pick("PIN არასწორია. დარჩა \(left) ცდა.", "Wrong PIN. \(left) tries left.", "Неверный PIN. Осталось попыток: \(left).")
    }
}

/// What the PIN screen is for. Changing or turning off asks the current PIN first (2026-12-29 test: anyone
/// holding the unlocked phone could replace or remove it).
enum QuickUnlockPurpose: String, Identifiable {
    case set, change, turnOff
    var id: String { rawValue }
}

/// Setting (or changing) the PIN, then the offer to turn on Face ID / Touch ID.
struct QuickUnlockSetupView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let purpose: QuickUnlockPurpose
    @State private var stage: Stage
    @State private var first = ""
    @State private var pin = ""
    @State private var error = ""
    @State private var busy = false

    private enum Stage { case current, first, again, biometrics }

    init(purpose: QuickUnlockPurpose = .set) {
        self.purpose = purpose
        _stage = State(initialValue: purpose == .set ? .first : .current)
    }

    private var w: Words { Words(lang: app.lang) }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.navy, Theme.navyDeep], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 22) {
                HStack {
                    Spacer()
                    Button(purpose == .set ? w.pick("ახლა არა", "Not now", "Не сейчас") : w.pick("გაუქმება", "Cancel", "Отмена")) {
                        if purpose == .set { app.lock.markOffered() }
                        dismiss()
                    }
                    .buttonStyle(.plain)
                    .appFont(.subheadline, weight: .semibold)
                    .foregroundStyle(Theme.onNavyMuted)
                    .frame(minHeight: 44)
                }
                Spacer(minLength: 8)
                if stage == .biometrics {
                    biometricsOffer
                } else {
                    Text(prompt)
                        .appFont(size: 22, weight: .semibold, relativeTo: .title2)
                        .foregroundStyle(Theme.surface)
                        .multilineTextAlignment(.center)
                    PinDots(count: pin.count)
                    Text(error)
                        .appFont(.footnote, weight: .semibold)
                        .foregroundStyle(Theme.mint)
                        .frame(minHeight: 20)
                    PinPad(pin: $pin, onFilled: filled)
                }
                Spacer(minLength: 12)
            }
            .padding(.horizontal, 24)
        }
        .preferredColorScheme(.dark)
    }

    private var prompt: String {
        switch stage {
        case .current:
            return w.pick("შეიყვანეთ ახლანდელი PIN", "Enter your current PIN", "Введите текущий PIN")
        case .first:
            // No "4-ნიშნა": the line broke at its hyphen.
            return w.pick("სწრაფი შესვლა: დააყენეთ ოთხციფრიანი PIN", "Quick unlock: choose a 4-digit PIN", "Быстрый вход: задайте PIN из 4 цифр")
        case .again, .biometrics:
            return w.pick("გაიმეორეთ PIN", "Enter the PIN again", "Повторите PIN")
        }
    }

    private var biometricsOffer: some View {
        VStack(spacing: 20) {
            Image(systemName: AppLock.biometryIcon)
                .font(.system(size: 64))
                .foregroundStyle(Theme.mint)
                .accessibilityHidden(true)
            Text(w.pick("ჩავრთოთ \(AppLock.biometryName)?", "Turn on \(AppLock.biometryName)?", "Включить \(AppLock.biometryName)?"))
                .appFont(size: 22, weight: .semibold, relativeTo: .title2)
                .foregroundStyle(Theme.surface)
            Text(AppLock.usesFace
                ? w.pick("აპი PIN-ის ნაცვლად სახით გაიხსნება.", "The app will open with your face instead of the PIN.", "Приложение будет открываться по лицу вместо PIN.")
                : w.pick("აპი PIN-ის ნაცვლად თითის ანაბეჭდით გაიხსნება.", "The app will open with your fingerprint instead of the PIN.", "Приложение будет открываться по отпечатку пальца вместо PIN."))
                .appFont(.subheadline)
                .foregroundStyle(Theme.onNavyMuted)
                .multilineTextAlignment(.center)
            PrimaryButton(title: w.pick("ჩართვა", "Turn on", "Включить"), loading: busy) {
                Task {
                    busy = true
                    _ = await app.lock.enableBiometrics(reason: w.pick("Autopass-ის გახსნა", "Open Autopass", "Открыть Autopass"))
                    busy = false
                    dismiss()
                }
            }
        }
    }

    private func filled(_ value: String) {
        pin = ""
        switch stage {
        case .current:
            guard app.lock.verify(value) else {
                if app.lock.exhausted {
                    dismiss()
                    Task { await app.signOutAfterWrongPins() }
                    return
                }
                let left = AppLock.maxTries - app.lock.failures
                error = w.pick("PIN არასწორია. დარჩა \(left) ცდა.", "Wrong PIN. \(left) tries left.", "Неверный PIN. Осталось попыток: \(left).")
                return
            }
            error = ""
            if purpose == .turnOff {
                app.lock.turnOff()
                dismiss()
            } else {
                stage = .first
            }
        case .first:
            first = value
            error = ""
            stage = .again
        case .again:
            guard value == first else {
                first = ""
                error = w.pick("PIN-ები არ ემთხვევა. სცადეთ თავიდან.", "The PINs don't match. Try again.", "PIN не совпадают. Попробуйте ещё раз.")
                stage = .first
                return
            }
            app.lock.setPin(value)
            if AppLock.biometricsAvailable, !app.lock.biometricsOn {
                stage = .biometrics
            } else {
                dismiss()
            }
        case .biometrics:
            break
        }
    }
}

/// Profile > Quick unlock.
struct QuickUnlockSettingsView: View {
    @Environment(AppModel.self) private var app
    @State private var pinScreen: QuickUnlockPurpose?
    @State private var busy = false

    private var w: Words { Words(lang: app.lang) }

    var body: some View {
        Screen {
            Text(w.pick(
                "PIN ან \(AppLock.biometryName) აპს ამ ტელეფონზე ხსნის. აპი იკეტება გახსნისას და როცა 5 წუთზე მეტი იყო ფონზე. PIN მხოლოდ ამ ტელეფონზე ინახება.",
                "A PIN or \(AppLock.biometryName) opens the app on this phone. The app locks when it starts and after 5 minutes in the background. The PIN stays on this phone.",
                "PIN или \(AppLock.biometryName) открывает приложение на этом телефоне. Оно блокируется при запуске и после 5 минут в фоне. PIN хранится только на этом телефоне."
            ))
            .textSecondary()
            .foregroundStyle(Theme.muted)
            .fixedSize(horizontal: false, vertical: true)
            ListGroup {
                ListRow(
                    icon: "circle.grid.3x3",
                    title: app.lock.hasPin ? w.pick("PIN-ის შეცვლა", "Change PIN", "Сменить PIN") : w.pick("PIN-ის დაყენება", "Set a PIN", "Задать PIN"),
                    showsDivider: app.lock.hasPin && AppLock.biometricsAvailable
                ) {
                    pinScreen = app.lock.hasPin ? .change : .set
                }
                if app.lock.hasPin, AppLock.biometricsAvailable {
                    Toggle(isOn: Binding(
                        get: { app.lock.biometricsOn },
                        set: { on in
                            if on {
                                Task {
                                    busy = true
                                    _ = await app.lock.enableBiometrics(reason: w.pick("Autopass-ის გახსნა", "Open Autopass", "Открыть Autopass"))
                                    busy = false
                                }
                            } else {
                                app.lock.disableBiometrics()
                            }
                        }
                    )) {
                        Text(AppLock.biometryName)
                            .textBodyStrong()
                            .foregroundStyle(Theme.ink)
                    }
                    .tint(Theme.navy)
                    .disabled(busy)
                    .padding(.horizontal, Theme.Space.s16)
                    .frame(minHeight: Theme.Space.row)
                }
            }
            if app.lock.hasPin {
                ListGroup {
                    ListRow(icon: "lock.open", title: w.pick("სწრაფი შესვლის გამორთვა", "Turn off quick unlock", "Выключить быстрый вход"), showsChevron: false, destructive: true) {
                        pinScreen = .turnOff
                    }
                }
            }
        }
        .navigationTitle(w.pick("სწრაფი შესვლა", "Quick unlock", "Быстрый вход"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .fullScreenCover(item: $pinScreen) { purpose in
            QuickUnlockSetupView(purpose: purpose)
                .environment(app)
        }
    }
}

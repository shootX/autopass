import SwiftUI
import UIKit
import WebKit

struct Screen<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                content()
            }
            .padding(.horizontal, 22)
            .padding(.top, 8)
            .padding(.bottom, 120)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Theme.foam)
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 26))
    }
}

struct PlateBadge: View {
    let plate: String

    var body: some View {
        HStack(spacing: 0) {
            Text("GE")
                .font(.system(size: 7, weight: .heavy))
                .foregroundStyle(.white)
                .frame(maxHeight: .infinity)
                .padding(.horizontal, 4)
                .background(Theme.plateBlue)
            Text(plate)
                .font(.system(size: 12, weight: .heavy))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 7)
        }
        .frame(height: 24)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.ink, lineWidth: 1.5))
    }
}

func personInitials(_ name: String, _ surname: String, _ phone: String) -> String {
    let letters = [name, surname].compactMap(\.first).map { String($0).uppercased() }
    if !letters.isEmpty { return letters.joined() }
    let digits = phone.filter(\.isNumber)
    return digits.isEmpty ? "•" : String(digits.suffix(2))
}

func daysUntil(_ raw: String) -> Int? {
    let day = String(raw.prefix(10))
    let formatter = DateFormatter()
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = .current
    formatter.dateFormat = "yyyy-MM-dd"
    guard let date = formatter.date(from: day) else { return nil }
    let start = Calendar.current.startOfDay(for: Date())
    let value = Calendar.current.dateComponents([.day], from: start, to: date).day
    return value.map { max(0, $0) }
}

func washMarks(total: Int, left: Int) -> [Bool] {
    guard total > 0 else { return [] }
    let count = min(total, 10)
    let on = Int((Double(max(0, left)) / Double(total) * Double(count)).rounded())
    return (0..<count).map { $0 < on }
}

struct PrimaryButton: View {
    let title: String
    var loading = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                if loading {
                    ProgressView().tint(Theme.ink)
                } else {
                    Text(title).font(.system(size: 17, weight: .bold))
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 60)
            .foregroundStyle(Theme.ink)
            .background(Theme.lime)
            .clipShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .disabled(loading)
    }
}

struct Entry: View {
    let title: String
    @Binding var text: String
    var secure = false
    var kind: Kind = .text

    enum Kind { case text, phone, password, number, code }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.muted)
            Group {
                if secure {
                    SecureField("", text: $text)
                } else {
                    TextField("", text: $text)
                }
            }
            .textInputAutocapitalization(kind == .text ? .words : .never)
            .autocorrectionDisabled()
            .keyboardType(keyboard)
            .textContentType(contentType)
            .padding(.horizontal, 16)
            .frame(height: 56)
            .background(Theme.field)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    private var keyboard: UIKeyboardType {
        switch kind {
        case .phone: return .phonePad
        case .number, .code: return .numberPad
        default: return .default
        }
    }

    private var contentType: UITextContentType? {
        switch kind {
        case .phone: return .telephoneNumber
        case .password: return .password
        case .code: return .oneTimeCode
        default: return nil
        }
    }
}

struct LatinPasswordField: UIViewRepresentable {
    @Binding var text: String
    var placeholder: String
    var visible: Bool

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> LatinTextField {
        let field = LatinTextField()
        field.delegate = context.coordinator
        field.keyboardType = .asciiCapable
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.autocapitalizationType = .none
        field.smartDashesType = .no
        field.smartQuotesType = .no
        field.smartInsertDeleteType = .no
        field.textContentType = .password
        field.isSecureTextEntry = !visible
        field.text = text
        field.textColor = .white
        field.tintColor = UIColor(red: 181 / 255, green: 221 / 255, blue: 58 / 255, alpha: 1)
        field.font = .systemFont(ofSize: 16, weight: .semibold)
        field.backgroundColor = .clear
        field.borderStyle = .none
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .editingChanged)
        context.coordinator.apply(placeholder, to: field)
        return field
    }

    func updateUIView(_ field: LatinTextField, context: Context) {
        context.coordinator.parent = self
        if field.text != text { field.text = text }
        if field.isSecureTextEntry == visible {
            let selected = field.selectedTextRange
            field.isSecureTextEntry = !visible
            field.selectedTextRange = selected
        }
        context.coordinator.apply(placeholder, to: field)
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: LatinPasswordField

        init(_ parent: LatinPasswordField) { self.parent = parent }

        func apply(_ placeholder: String, to field: UITextField) {
            field.attributedPlaceholder = NSAttributedString(
                string: placeholder,
                attributes: [.foregroundColor: UIColor(white: 1, alpha: 0.35)]
            )
        }

        @objc func changed(_ field: UITextField) {
            parent.text = field.text ?? ""
        }
    }
}

final class LatinTextField: UITextField {
    override var textInputMode: UITextInputMode? {
        UITextInputMode.activeInputModes.first { $0.primaryLanguage?.hasPrefix("en") == true } ?? super.textInputMode
    }
}

struct Note: View {
    let text: String
    var bad = false

    var body: some View {
        Text(text)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(bad ? Theme.danger : Theme.forest)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct Dock: View {
    let items: [(icon: String, title: String)]
    let selection: Int
    let select: (Int) -> Void

    var body: some View {
        HStack(spacing: 4) {
            ForEach(items.indices, id: \.self) { index in
                let active = selection == index
                Button { select(index) } label: {
                    HStack(spacing: 6) {
                        Image(systemName: items[index].icon)
                            .font(.system(size: 18, weight: .bold))
                        if active {
                            Text(items[index].title)
                                .font(.system(size: 13, weight: .heavy))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                    }
                    .foregroundStyle(active ? Theme.ink : Theme.inactive)
                    .padding(.horizontal, active ? 12 : 8)
                    .frame(maxWidth: active ? .infinity : 44)
                    .frame(height: 48)
                    .background(active ? Theme.lime : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(items[index].title)
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 66)
        .background(Theme.ink)
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .shadow(color: Theme.ink.opacity(0.28), radius: 16, y: 8)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }
}

struct CheckoutPage: Identifiable {
    let id = UUID()
    let url: URL
}

struct InAppCheckout: UIViewControllerRepresentable {
    let url: URL
    let onFinish: () -> Void

    func makeUIViewController(context: Context) -> CheckoutController {
        CheckoutController(url: url, onFinish: onFinish)
    }

    func updateUIViewController(_ controller: CheckoutController, context: Context) {
        controller.onFinish = onFinish
    }
}

final class CheckoutController: UIViewController, WKNavigationDelegate, WKUIDelegate {
    var onFinish: () -> Void
    private let start: URL
    private var webView: WKWebView!
    private var closed = false

    init(url: URL, onFinish: @escaping () -> Void) {
        start = url
        self.onFinish = onFinish
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 247 / 255, green: 249 / 255, blue: 244 / 255, alpha: 1)

        let config = WKWebViewConfiguration()
        config.preferences.javaScriptCanOpenWindowsAutomatically = true
        webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(webView)

        let close = UIButton(type: .system)
        close.setImage(UIImage(systemName: "xmark"), for: .normal)
        close.tintColor = UIColor(red: 20 / 255, green: 72 / 255, blue: 47 / 255, alpha: 1)
        close.translatesAutoresizingMaskIntoConstraints = false
        close.addAction(UIAction { [weak self] _ in self?.finish() }, for: .touchUpInside)
        view.addSubview(close)

        let guide = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            close.leadingAnchor.constraint(equalTo: guide.leadingAnchor, constant: 8),
            close.topAnchor.constraint(equalTo: guide.topAnchor, constant: 4),
            close.widthAnchor.constraint(equalToConstant: 44),
            close.heightAnchor.constraint(equalToConstant: 44),
            webView.topAnchor.constraint(equalTo: close.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        webView.load(URLRequest(url: start))
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }
        if leavesApp(url) {
            decisionHandler(.cancel)
            finish()
            return
        }
        let scheme = url.scheme?.lowercased() ?? ""
        if scheme == "http" || scheme == "https" || scheme == "about" {
            decisionHandler(.allow)
            return
        }
        decisionHandler(.cancel)
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        guard let url = navigationAction.request.url else { return nil }
        if leavesApp(url) {
            finish()
            return nil
        }
        webView.load(URLRequest(url: url))
        return nil
    }

    private func leavesApp(_ url: URL) -> Bool {
        if url == start { return false }
        let host = url.host?.lowercased() ?? ""
        if host == "geocar.ge" || host.hasSuffix(".geocar.ge") { return true }
        return url.path.contains("/payment/return")
    }

    private func finish() {
        guard !closed else { return }
        closed = true
        onFinish()
    }
}

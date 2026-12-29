import SwiftUI
import UIKit
import WebKit

struct Screen<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.s14) {
                content()
            }
            .padding(.horizontal, Theme.Space.screen)
            .padding(.top, Theme.Space.s8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Theme.background)
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s8) {
            content()
        }
        .padding(Theme.Space.s18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

struct FieldStyle: ViewModifier {
    var focused = false

    func body(content: Content) -> some View {
        content
            .appFont(.body, weight: .semibold)
            .padding(.horizontal, Theme.Space.s16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(minHeight: Theme.Space.button)
            .background(Theme.fieldFill)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.field))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.field)
                    .strokeBorder(focused ? Theme.navy : Theme.fieldStroke, lineWidth: focused ? 2 : 1)
            )
    }
}

extension View {
    func fieldStyle(focused: Bool = false) -> some View {
        modifier(FieldStyle(focused: focused))
    }
}

struct PrimaryButton: View {
    let title: String
    var icon: String? = nil
    var loading = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Space.s10) {
                if loading {
                    ProgressView().tint(.white)
                } else {
                    if let icon {
                        Image(systemName: icon)
                            .appFont(size: 22, weight: .semibold)
                            .accessibilityHidden(true)
                    }
                    Text(title)
                        .appFont(.body, weight: .bold)
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(minHeight: Theme.Space.button)
            .background(Theme.navy, in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(loading)
        .floating()
    }
}

struct QRButton: View {
    @Environment(\.appLanguage) private var lang
    var title: String? = nil
    let action: () -> Void

    var body: some View {
        PrimaryButton(title: title ?? Words(lang: lang).showQR, icon: "qrcode", action: action)
    }
}

struct GhostButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .appFont(.body, weight: .semibold)
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity)
                .frame(minHeight: Theme.Space.button)
                .overlay(Capsule().strokeBorder(Theme.ghostStroke, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
    }
}

struct TextButton: View {
    let title: String
    var destructive = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .appFont(.body, weight: .semibold)
                .foregroundStyle(destructive ? Theme.danger : Theme.navy)
                .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
    }
}

struct Chip: View {
    let title: String
    var selected = false
    /// A status dot before the title (open now); mint on the selected navy fill.
    var dot: Color? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Space.s8) {
                if let dot {
                    Circle().fill(selected ? Theme.mint : dot).frame(width: 8, height: 8)
                }
                Text(title)
                    .appFont(.subheadline, weight: .semibold)
            }
                .foregroundStyle(selected ? Color.white : Theme.ink)
                .padding(.horizontal, Theme.Space.s16)
                .frame(height: Theme.Space.chip)
                .background {
                    if selected {
                        Capsule().fill(Theme.navy)
                    } else {
                        Capsule().fill(Theme.surface)
                    }
                }
                .overlay {
                    if !selected {
                        Capsule().strokeBorder(Theme.hairline, lineWidth: 1)
                    }
                }
                .sh1()
                .frame(minHeight: 44)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct Tag: View {
    enum Kind { case neutral, ok, warn, bad, accent }

    let text: String
    var kind: Kind = .neutral

    var body: some View {
        Text(text)
            .textBadge()
            .foregroundStyle(foreground)
            .padding(.horizontal, Theme.Space.s10)
            .frame(height: Theme.Space.tag)
            .background(background, in: Capsule())
    }

    private var foreground: Color {
        switch kind {
        case .neutral: Theme.ink2
        case .ok: Theme.success
        case .warn: Theme.warning
        case .bad: Theme.danger
        case .accent: Theme.navyDeep
        }
    }

    private var background: Color {
        switch kind {
        case .neutral: Theme.neutralFill
        case .ok: Theme.successTint
        case .warn: Theme.warningTint
        case .bad: Theme.dangerTint
        case .accent: Theme.sageTint
        }
    }
}

struct PlateView: View {
    let plate: String
    var large = false

    var body: some View {
        HStack(spacing: 0) {
            Text("GE")
                .textBadge()
                .foregroundStyle(.white)
                .frame(maxHeight: .infinity)
                .padding(.horizontal, large ? Theme.Space.s10 : Theme.Space.s6)
                .background(Theme.navy)
                .accessibilityHidden(true)
            Group {
                if large {
                    Text(plate)
                        .appFont(.title, weight: .bold)
                        .tracking(1.5)
                } else {
                    Text(plate)
                        .textPlate()
                }
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, large ? Theme.Space.s16 : Theme.Space.s8)
        }
        .frame(height: large ? 52 : 32)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.plate))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.plate).strokeBorder(Theme.ink, lineWidth: 1.5))
        .accessibilityLabel(plate)
    }
}

/// Lays chips out left to right and wraps them onto new lines.
struct WrapLayout: Layout {
    var spacing: CGFloat = Theme.Space.s8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in row.items {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var items: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let next = row.items.isEmpty ? size.width : row.width + spacing + size.width
            if next > width, !row.items.isEmpty {
                rows.append(row)
                row = Row()
            }
            row.width = row.items.isEmpty ? size.width : row.width + spacing + size.width
            row.items.append(index)
            row.height = max(row.height, size.height)
        }
        if !row.items.isEmpty { rows.append(row) }
        return rows
    }
}

struct SectionHeader: View {
    let title: String

    var body: some View {
        HStack(spacing: Theme.Space.headerGap) {
            Text(title)
                .textSection()
                .foregroundStyle(Theme.ink)
            Rectangle()
                .fill(Theme.hairline)
                .frame(height: 1)
        }
        .accessibilityElement(children: .combine)
    }
}

struct ListGroup<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(Theme.Radius.list)
    }
}

struct ListRow: View {
    let icon: String
    let title: String
    var subtitle: String? = nil
    var trailing: String? = nil
    var showsChevron = true
    var destructive = false
    var showsDivider = false
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Space.s12) {
                Image(systemName: icon)
                    .appFont(size: 24, weight: .regular)
                    .foregroundStyle(Theme.ink2)
                    .frame(width: 24, height: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .textBodyStrong()
                        .foregroundStyle(destructive ? Theme.danger : Theme.ink)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .textSecondary()
                            .foregroundStyle(Theme.muted)
                    }
                }
                Spacer(minLength: Theme.Space.s8)
                if let trailing, !trailing.isEmpty {
                    Text(trailing)
                        .textSecondary()
                        .foregroundStyle(Theme.muted)
                }
                if showsChevron {
                    ChevronMark()
                }
            }
            .padding(.horizontal, Theme.Space.s16)
            .padding(.vertical, Theme.Space.s12)
            .frame(minHeight: Theme.Space.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottom) {
            if showsDivider {
                Rectangle()
                    .fill(Theme.hairline)
                    .frame(height: 1)
                    .padding(.leading, Theme.Space.s16 + 24 + Theme.Space.s12)
            }
        }
    }
}

struct ChevronMark: View {
    var body: some View {
        Path { path in
            path.move(to: CGPoint(x: 1, y: 1))
            path.addLine(to: CGPoint(x: 7, y: 7))
            path.addLine(to: CGPoint(x: 1, y: 13))
        }
        .stroke(Theme.chevron, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        .frame(width: 8, height: 14)
        .accessibilityHidden(true)
    }
}

struct SegmentedRing: View {
    let left: Int
    let total: Int
    var size: CGFloat = 124
    var lineWidth: CGFloat = 12
    var gap: CGFloat = 6
    var remainingColor: Color = .white
    var usedColor: Color = .white.opacity(0.16)
    var labelColor: Color = .white
    var captionColor: Color = Theme.onNavyMuted
    var showsLabel = true
    @Environment(\.appLanguage) private var lang

    private var remaining: Int { min(max(left, 0), max(total, 0)) }

    var body: some View {
        ZStack {
            Canvas { context, canvasSize in
                let side = min(canvasSize.width, canvasSize.height)
                let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
                let radius = (side - lineWidth) / 2
                guard radius > 0 else { return }
                let count = total
                guard count > 0 else {
                    stroke(context, center: center, radius: radius, start: 0, sweep: 360, color: usedColor)
                    return
                }
                let circumference = 2 * CGFloat.pi * radius
                let slot = circumference / CGFloat(count)
                // Round caps stick out by half the stroke; add that so the opening stays `gap` pt.
                let pathGap = min(gap + lineWidth, slot * 0.7)
                let gapDegrees = (pathGap / circumference) * 360
                let sweep = (360 / CGFloat(count)) - gapDegrees
                for index in 0..<count {
                    let start = -90 + gapDegrees / 2 + CGFloat(index) * (360 / CGFloat(count))
                    let color = index < remaining ? remainingColor : usedColor
                    stroke(context, center: center, radius: radius, start: start, sweep: sweep, color: color)
                }
            }
            if showsLabel {
                VStack(spacing: 0) {
                    Text("\(remaining)")
                        .modifier(RingNumber(diameter: size))
                        .foregroundStyle(labelColor)
                    Text(Words(lang: lang).ofTotal(max(total, 0)))
                        .textBadge()
                        .foregroundStyle(captionColor)
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Words(lang: lang).washesLeftOf(remaining, max(total, 0)))
    }

    private func stroke(
        _ context: GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        start: CGFloat,
        sweep: CGFloat,
        color: Color
    ) {
        var path = Path()
        path.addArc(
            center: center,
            radius: radius,
            startAngle: .degrees(start),
            endAngle: .degrees(start + sweep),
            clockwise: false
        )
        context.stroke(
            path,
            with: .color(color),
            style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
        )
    }
}

private struct RingNumber: ViewModifier {
    var diameter: CGFloat
    @ScaledMetric(relativeTo: .largeTitle) private var base: CGFloat = 40

    func body(content: Content) -> some View {
        content
            .appFont(size: max(13, base * diameter / 124), weight: .bold)
            .monospacedDigit()
            .tracking(-0.5)
    }
}

struct EmptyState: View {
    let icon: String
    let title: String
    var message: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: Theme.Space.s12) {
            Image(systemName: icon)
                .appFont(size: 40, weight: .regular)
                .foregroundStyle(Theme.navy)
                .frame(width: 88, height: 88)
                .background(Theme.sageTint, in: Circle())
                .accessibilityHidden(true)
            Text(title)
                .textHero()
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
            if let message, !message.isEmpty {
                Text(message)
                    .appFont(.callout)
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
            }
            if let actionTitle, let action {
                PrimaryButton(title: actionTitle, action: action)
                    .padding(.top, Theme.Space.s8)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Theme.Space.screen)
    }
}

/// Bottom tab bar in the system layout: full width, a hairline on top, the surface running under the
/// home indicator. The selected tab is tinted and uses the filled symbol, as in UITabBar.
struct AppTabBar: View {
    let items: [(icon: String, title: String)]
    let selection: Int
    let select: (Int) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                let active = selection == index
                Button { select(index) } label: {
                    VStack(spacing: 3) {
                        // One icon style for every tab; the active one is told apart by colour and weight.
                        Image(systemName: items[index].icon)
                            .appFont(size: 22, weight: active ? .semibold : .regular)
                            .frame(height: 26)
                            .accessibilityHidden(true)
                        Text(items[index].title)
                            .appFont(size: 11, weight: active ? .bold : .medium, relativeTo: .caption2)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .foregroundStyle(active ? Theme.navy : Theme.muted)
                    .padding(.top, Theme.Space.s6)
                    .frame(maxWidth: .infinity, minHeight: 49, alignment: .top)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(items[index].title)
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity)
        .background {
            Theme.surface
                .overlay(alignment: .top) {
                    Rectangle().fill(Theme.hairline).frame(height: 0.5)
                }
                .ignoresSafeArea(edges: .bottom)
        }
        .accessibilityElement(children: .contain)
    }
}

func personInitials(_ name: String, _ surname: String, _ phone: String) -> String {
    let letters = [name, surname].compactMap(\.first).map { String($0).uppercased() }
    if !letters.isEmpty { return letters.joined() }
    let digits = phone.filter(\.isNumber)
    return digits.isEmpty ? "•" : String(digits.suffix(2))
}

func daysUntil(_ raw: String) -> Int? {
    guard let date = ServiceDay.date(raw) else { return nil }
    let value = ServiceDay.calendar.dateComponents([.day], from: ServiceDay.today, to: date).day
    return value.map { max(0, $0) }
}

func washMarks(total: Int, left: Int) -> [Bool] {
    guard total > 0 else { return [] }
    let count = min(total, 10)
    let on = Int((Double(max(0, left)) / Double(total) * Double(count)).rounded())
    return (0..<count).map { $0 < on }
}

struct Entry: View {
    let title: String
    @Binding var text: String
    var secure = false
    var kind: Kind = .text
    @FocusState private var focused: Bool

    enum Kind { case text, phone, password, number, code, email, promo }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s6) {
            Text(title)
                .textBadge()
                .foregroundStyle(Theme.muted)
            Group {
                if secure {
                    SecureField("", text: $text)
                } else {
                    TextField("", text: $text)
                }
            }
            .textInputAutocapitalization(kind == .text ? .words : kind == .promo ? .characters : .never)
            .autocorrectionDisabled()
            .keyboardType(keyboard)
            .textContentType(contentType)
            .focused($focused)
            .fieldStyle(focused: focused)
        }
    }

    private var keyboard: UIKeyboardType {
        switch kind {
        case .phone: return .phonePad
        case .number, .code: return .numberPad
        case .email: return .emailAddress
        case .promo: return .asciiCapable
        default: return .default
        }
    }

    private var contentType: UITextContentType? {
        switch kind {
        case .phone: return .telephoneNumber
        case .password: return .password
        case .code: return .oneTimeCode
        case .email: return .emailAddress
        default: return nil
        }
    }
}

struct LatinPasswordField: UIViewRepresentable {
    @Environment(\.appLanguage) private var lang
    @Binding var text: String
    var placeholder: String
    var visible: Bool
    /// SwiftUI's .focused does not see a UIKit field: the field reports focus itself, so the form can scroll it
    /// above the keyboard (2026-12-29).
    var onFocus: (Bool) -> Void = { _ in }
    /// The keyboard's Go key; nil leaves the default Return.
    var onReturn: (() -> Void)?

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> LatinTextField {
        let field = LatinTextField()
        field.delegate = context.coordinator
        field.returnKeyType = onReturn == nil ? .default : .go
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
        field.textColor = UIColor(Theme.ink)
        field.tintColor = UIColor(Theme.navy)
        field.font = AppFont.uiFont(lang: lang, size: 16, weight: .semibold)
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
        field.textColor = UIColor(Theme.ink)
        field.tintColor = UIColor(Theme.navy)
        field.font = AppFont.uiFont(lang: lang, size: 16, weight: .semibold)
        context.coordinator.apply(placeholder, to: field)
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: LatinPasswordField

        init(_ parent: LatinPasswordField) { self.parent = parent }

        func apply(_ placeholder: String, to field: UITextField) {
            field.attributedPlaceholder = NSAttributedString(
                string: placeholder,
                attributes: [.foregroundColor: UIColor(Theme.placeholder)]
            )
        }

        @objc func changed(_ field: UITextField) {
            parent.text = field.text ?? ""
        }

        func textFieldDidBeginEditing(_ field: UITextField) { parent.onFocus(true) }

        func textFieldDidEndEditing(_ field: UITextField) { parent.onFocus(false) }

        func textFieldShouldReturn(_ field: UITextField) -> Bool {
            guard let onReturn = parent.onReturn else { return true }
            onReturn()
            return false
        }
    }
}

final class LatinTextField: UITextField {
    override var textInputMode: UITextInputMode? {
        UITextInputMode.activeInputModes.first { $0.primaryLanguage?.hasPrefix("en") == true } ?? super.textInputMode
    }
}

enum NoteTone {
    case danger, warning, success, info

    fileprivate var icon: String {
        switch self {
        case .danger: "exclamationmark"
        case .warning: "clock"
        case .success: "checkmark"
        case .info: "info"
        }
    }

    fileprivate var accent: Color {
        switch self {
        case .danger: Theme.danger
        case .warning: Theme.warning
        case .success: Theme.success
        case .info: Theme.navy
        }
    }

    fileprivate var fill: Color {
        switch self {
        case .danger: Theme.dangerTint
        case .warning: Theme.warningTint
        case .success: Theme.successTint
        case .info: Theme.sageTint
        }
    }

    fileprivate var stroke: Color {
        switch self {
        case .danger: Color(red: 240 / 255, green: 210 / 255, blue: 204 / 255)
        case .warning: Color(red: 238 / 255, green: 221 / 255, blue: 182 / 255)
        case .success: Color(red: 207 / 255, green: 230 / 255, blue: 220 / 255)
        case .info: Color(red: 198 / 255, green: 222 / 255, blue: 211 / 255)
        }
    }

    /// Title ink: a darker shade of the accent so it reads well on the tint.
    fileprivate var titleInk: Color {
        switch self {
        case .danger: Color(red: 122 / 255, green: 34 / 255, blue: 29 / 255)
        case .warning: Color(red: 94 / 255, green: 58 / 255, blue: 0)
        case .success: Color(red: 31 / 255, green: 85 / 255, blue: 71 / 255)
        case .info: Theme.navy
        }
    }

    fileprivate var bodyInk: Color {
        switch self {
        case .danger: Color(red: 106 / 255, green: 42 / 255, blue: 37 / 255)
        case .warning: Color(red: 107 / 255, green: 70 / 255, blue: 0)
        case .success: Color(red: 40 / 255, green: 92 / 255, blue: 78 / 255)
        case .info: Theme.ink2
        }
    }
}

/// An in-app message: a tinted card with an icon disc, an optional title and an optional action.
/// `bad` keeps the old call sites working: true is an error, false a confirmation.
struct Note: View {
    let text: String
    var bad = false
    var tone: NoteTone? = nil
    var title: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    private var style: NoteTone { tone ?? (bad ? .danger : .success) }

    var body: some View {
        HStack(alignment: title == nil && actionTitle == nil ? .center : .top, spacing: Theme.Space.s12) {
            Image(systemName: style.icon)
                .font(.system(size: 15, weight: .heavy))
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(style.accent, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                if let title {
                    Text(title)
                        .appFont(.subheadline, weight: .semibold)
                        .foregroundStyle(style.titleInk)
                    Text(text)
                        .appFont(.footnote)
                        .foregroundStyle(style.bodyInk)
                } else {
                    Text(text)
                        .appFont(.subheadline, weight: .semibold)
                        .foregroundStyle(style.titleInk)
                }
                if let actionTitle, let action {
                    Button(action: action) {
                        Text(actionTitle)
                            .appFont(.subheadline, weight: .bold)
                            .foregroundStyle(style.accent)
                            .frame(minHeight: 36, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, Theme.Space.s16)
        .padding(.vertical, Theme.Space.s14)
        .background(style.fill, in: RoundedRectangle(cornerRadius: Theme.Radius.list))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.list).strokeBorder(style.stroke, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

/// A short confirmation that slides in from the top, then leaves by itself after three seconds.
/// Tap or swipe up closes it early. Clearing the text hides it.
private struct ToastModifier: ViewModifier {
    @Binding var text: String

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if !text.isEmpty {
                    HStack(spacing: Theme.Space.s12) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 15, weight: .heavy))
                            .foregroundStyle(Theme.navyDeep)
                            .frame(width: 32, height: 32)
                            .background(Theme.mint, in: Circle())
                            .accessibilityHidden(true)
                        Text(text)
                            .appFont(.subheadline, weight: .semibold)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, Theme.Space.s16)
                    .padding(.vertical, Theme.Space.s14)
                    .background(Theme.navyDeep, in: RoundedRectangle(cornerRadius: Theme.Radius.list))
                    .floating()
                    .padding(.horizontal, Theme.Space.s12)
                    .padding(.top, Theme.Space.s8)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .onTapGesture { text = "" }
                    .gesture(DragGesture(minimumDistance: 10).onEnded { if $0.translation.height < 0 { text = "" } })
                    .task(id: text) {
                        UIAccessibility.post(notification: .announcement, argument: text)
                        try? await Task.sleep(for: .seconds(3))
                        if !Task.isCancelled { text = "" }
                    }
                }
            }
            .animation(.spring(duration: 0.35), value: text.isEmpty)
    }
}

extension View {
    func toast(_ text: Binding<String>) -> some View { modifier(ToastModifier(text: text)) }
}

/// Replaces the system alert after a deleted account comes back: the app's own sheet with a success mark.
struct RestoredSheet: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let w = Words(lang: lang)
        VStack(spacing: Theme.Space.s12) {
            Image(systemName: "checkmark")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(Theme.success)
                .frame(width: 64, height: 64)
                .background(Theme.successTint, in: Circle())
                .accessibilityHidden(true)
            Text(w.accountRestoredTitle)
                .textHero()
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
            Text(w.accountRestoredBody)
                .appFont(.callout)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            PrimaryButton(title: w.gotIt) { dismiss() }
                .padding(.top, Theme.Space.s12)
        }
        .padding(.horizontal, Theme.Space.screen)
        .padding(.top, Theme.Space.s28)
        .padding(.bottom, Theme.Space.s16)
        .presentationDetents([.height(340)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(28)
    }
}

struct CheckoutPage: Identifiable {
    let id = UUID()
    let url: URL
}

struct InAppCheckout: UIViewControllerRepresentable {
    let url: URL
    /// `true` when the result page reported success, `false` when it reported failure,
    /// `nil` when the page was closed before an outcome was known.
    let onFinish: (Bool?) -> Void

    func makeUIViewController(context: Context) -> CheckoutController {
        CheckoutController(url: url, onFinish: onFinish)
    }

    func updateUIViewController(_ controller: CheckoutController, context: Context) {
        controller.onFinish = onFinish
    }
}

final class CheckoutController: UIViewController, WKNavigationDelegate, WKUIDelegate {
    var onFinish: (Bool?) -> Void
    private let start: URL
    private var webView: WKWebView!
    private var closed = false

    init(url: URL, onFinish: @escaping (Bool?) -> Void) {
        start = url
        self.onFinish = onFinish
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .white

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
        close.tintColor = UIColor(Theme.navy)
        close.accessibilityLabel = Copy.text(UserDefaults.standard.string(forKey: "autopass.lang") ?? "ka", .cancel)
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
            finish(url)
            return
        }
        let scheme = url.scheme?.lowercased() ?? ""
        if scheme == "http" || scheme == "https" || scheme == "about" {
            decisionHandler(.allow)
            return
        }
        // Bank apps, 3-D Secure and tel: links use their own schemes; hand them to iOS instead of dropping them.
        decisionHandler(.cancel)
        if !scheme.isEmpty, scheme != "javascript", scheme != "file", scheme != "data" {
            UIApplication.shared.open(url)
        }
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        guard let url = navigationAction.request.url else { return nil }
        if leavesApp(url) {
            finish(url)
            return nil
        }
        webView.load(URLRequest(url: url))
        return nil
    }

    // A server redirect (the return page sending the bank's answer on to the result page) is checked here too.
    func webView(_ webView: WKWebView, didReceiveServerRedirectForProvisionalNavigation navigation: WKNavigation!) {
        if let url = webView.url, leavesApp(url) {
            webView.stopLoading()
            finish(url)
        }
    }

    /// The server's /payment/return page must load: it asks the bank and grants what was paid. Only the result
    /// page it redirects to (/payment-success, paid or not) ends the checkout.
    private func leavesApp(_ url: URL) -> Bool {
        if url == start { return false }
        let host = url.host?.lowercased() ?? ""
        if host == "geocar.ge" || host.hasSuffix(".geocar.ge") { return true }
        return url.path.hasSuffix("/payment-success")
    }

    private func finish(_ resultURL: URL? = nil) {
        guard !closed else { return }
        closed = true
        onFinish(Self.paid(resultURL))
    }

    /// Reads the `status` the result page carries (`?status=success|failed`).
    /// `nil` when there is no result URL (closed by hand) or it names no status.
    static func paid(_ url: URL?) -> Bool? {
        guard let url,
              let status = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                  .queryItems?.first(where: { $0.name == "status" })?.value
        else { return nil }
        return status == "success"
    }
}

private struct EntryPreview: View {
    @State private var text = ""

    var body: some View {
        Entry(title: "ტელეფონი", text: $text, kind: .phone)
    }
}

#Preview("Base components") {
    ScrollView {
        VStack(alignment: .leading, spacing: 16) {
            AutopassLogo().frame(width: 160)
            Text("18").textDisplay().foregroundStyle(Theme.ink)
            QRButton {}
            PrimaryButton(title: "ყიდვა") {}
            GhostButton(title: "გაუქმება") {}
            TextButton(title: "დეტალები") {}
            HStack {
                Chip(title: "4 რეცხვა", selected: true) {}
                Chip(title: "8 რეცხვა") {}
            }
            HStack {
                Tag(text: "ავტოგანახლება", kind: .accent)
                Tag(text: "ღია", kind: .ok)
                Tag(text: "მოლოდინი", kind: .warn)
                Tag(text: "ვადაგასული", kind: .bad)
            }
            PlateView(plate: "TB-458-AA")
            SectionHeader(title: "ფილიალები")
            ListGroup {
                ListRow(icon: "mappin", title: "ვაკე", subtitle: "ჭავჭავაძის 37", trailing: "1.2 კმ", showsDivider: true)
                ListRow(icon: "trash", title: "წაშლა", showsChevron: false, destructive: true)
            }
            SegmentedRing(left: 6, total: 8)
                .padding(22)
                .frame(maxWidth: .infinity)
                .background {
                    HeroBackground()
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card))
                }
                .floating()
            EntryPreview()
            EmptyState(
                icon: "car",
                title: "მანქანა არ არის",
                message: "დაამატე მანქანა, რომ გააგრძელო",
                actionTitle: "დამატება"
            ) {}
        }
        .padding(20)
    }
    .background(Theme.background)
    .preferredColorScheme(.light)
}

#Preview("Tab bar") {
    VStack {
        Spacer()
        AppTabBar(
            items: [
                ("house", "მთავარი"),
                ("map", "რუკა"),
                ("qrcode", "QR"),
                ("bag", "მაღაზია"),
                ("person", "პროფილი"),
            ],
            selection: 0
        ) { _ in }
    }
    .background(Theme.background)
    .preferredColorScheme(.light)
}

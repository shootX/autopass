import SwiftUI

/// A common car colour. `id` is the English name and is what the server stores, so the admin and every app language
/// read the same value; the app shows the name in its own language.
struct CarColor: Identifiable, Equatable {
    let id: String
    let ka: String
    let ru: String
    let rgb: UInt32

    func name(_ lang: String) -> String { Copy.pick(lang, ka, id, ru) }

    var swatch: Color {
        Color(red: Double((rgb >> 16) & 0xFF) / 255, green: Double((rgb >> 8) & 0xFF) / 255, blue: Double(rgb & 0xFF) / 255)
    }
}

enum CarColors {
    /// The owner's list (2026-11-03), in this order.
    static let all: [CarColor] = [
        CarColor(id: "White", ka: "თეთრი", ru: "Белый", rgb: 0xFFFFFF),
        CarColor(id: "Black", ka: "შავი", ru: "Чёрный", rgb: 0x111111),
        CarColor(id: "Gray", ka: "ნაცრისფერი", ru: "Серый", rgb: 0x808080),
        CarColor(id: "Silver", ka: "ვერცხლისფერი", ru: "Серебристый", rgb: 0xC0C0C0),
        CarColor(id: "Blue", ka: "ლურჯი", ru: "Синий", rgb: 0x1E5BC6),
        CarColor(id: "Dark blue", ka: "მუქი ლურჯი", ru: "Тёмно-синий", rgb: 0x0F2A5C),
        CarColor(id: "Light blue", ka: "ცისფერი", ru: "Голубой", rgb: 0x7EC8F0),
        CarColor(id: "Green", ka: "მწვანე", ru: "Зелёный", rgb: 0x2E9E4F),
        CarColor(id: "Dark green", ka: "მუქი მწვანე", ru: "Тёмно-зелёный", rgb: 0x1B4D2E),
        CarColor(id: "Yellow", ka: "ყვითელი", ru: "Жёлтый", rgb: 0xF5C518),
        CarColor(id: "Red", ka: "წითელი", ru: "Красный", rgb: 0xD62828),
        CarColor(id: "Burgundy", ka: "შინდისფერი", ru: "Бордовый", rgb: 0x7A1F2B),
        CarColor(id: "Orange", ka: "ნარინჯისფერი", ru: "Оранжевый", rgb: 0xF2811D),
        CarColor(id: "Brown", ka: "ყავისფერი", ru: "Коричневый", rgb: 0x6B4226),
        CarColor(id: "Cream", ka: "კრემისფერი", ru: "Кремовый", rgb: 0xF3E5C0),
        CarColor(id: "Beige", ka: "ჩალისფერი", ru: "Бежевый", rgb: 0xD8C59A),
        CarColor(id: "Gold", ka: "ოქროსფერი", ru: "Золотистый", rgb: 0xC9A227),
        CarColor(id: "Bronze", ka: "ბრინჯაოსფერი", ru: "Бронзовый", rgb: 0x8C6A3F),
        CarColor(id: "Purple", ka: "იასამნისფერი", ru: "Сиреневый", rgb: 0x9B6FC6),
        CarColor(id: "Pink", ka: "ვარდისფერი", ru: "Розовый", rgb: 0xF29BB8),
        CarColor(id: "Turquoise", ka: "ფირუზისფერი", ru: "Бирюзовый", rgb: 0x2BB5B0),
    ]

    /// The listed colour a stored or typed value names, in any language ("Grey" counts as Gray).
    static func named(_ raw: String) -> CarColor? {
        let key = fold(raw)
        guard !key.isEmpty else { return nil }
        if key == "grey" { return all.first { $0.id == "Gray" } }
        return all.first { [$0.id, $0.ka, $0.ru].map(fold).contains(key) }
    }

    /// What the field shows for a stored value: the colour in the app's language, or the driver's own text.
    static func display(_ stored: String, lang: String) -> String {
        named(stored)?.name(lang) ?? stored
    }

    /// Suggestions once three letters are typed: a word of the colour's name (in the app's language, or English)
    /// starts with what was typed.
    static func suggestions(_ typed: String, lang: String) -> [CarColor] {
        let query = fold(typed)
        guard query.count >= 3, named(typed) == nil else { return [] }
        return all.filter { color in
            [color.name(lang), color.id].contains { name in
                fold(name).hasPrefix(query) || fold(name).split(separator: " ").contains { $0.hasPrefix(query) }
            }
        }
    }

    private static func fold(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().replacingOccurrences(of: "ё", with: "е")
    }
}

extension Words {
    var colorPrompt: String { pick("აკრიფე ან აირჩიე სიიდან", "Type or pick from the list", "Введите или выберите из списка") }
    var otherColor: String { pick("სხვა", "Other", "Другой") }
    var otherColorHint: String { pick("ჩაწერე ფერი ხელით", "Type the colour yourself", "Введите цвет вручную") }
    var colorList: String { pick("ფერების სია", "Colour list", "Список цветов") }
}

/// The car colour: type it (three letters bring suggestions) or pick it from the list; "Other" lets the driver type
/// any colour. A listed colour is stored by its English name.
struct ColorField: View {
    let title: String
    @Binding var value: String
    @Environment(\.appLanguage) private var lang
    @State private var text = ""
    @State private var listing = false
    @State private var typeOther = false
    @FocusState private var focused: Bool

    private var w: Words { Words(lang: lang) }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s6) {
            Text(title).textBadge().foregroundStyle(Theme.muted)
            HStack(spacing: Theme.Space.s10) {
                if let color = CarColors.named(text) {
                    Swatch(color: color)
                }
                TextField("", text: $text, prompt: Text(w.colorPrompt).foregroundStyle(Theme.placeholder))
                    .focused($focused)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                Button { focused = false; listing = true } label: {
                    Image(systemName: "list.bullet")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Theme.navy)
                        .frame(width: 32, height: 32)
                }
                .accessibilityLabel(w.colorList)
            }
            .fieldStyle(focused: focused)
            let found = CarColors.suggestions(text, lang: lang)
            if focused, !found.isEmpty {
                VStack(spacing: 0) {
                    ForEach(found) { color in
                        Button { choose(color) } label: {
                            HStack(spacing: Theme.Space.s10) {
                                Swatch(color: color)
                                Text(color.name(lang)).foregroundStyle(Theme.ink)
                                Spacer()
                            }
                            .padding(.horizontal, Theme.Space.s14)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if color != found.last { Divider() }
                    }
                }
                .background(RoundedRectangle(cornerRadius: 12).fill(Theme.surface))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.ghostStroke))
            }
        }
        .onAppear { text = CarColors.display(value, lang: lang) }
        .onChange(of: value) { _, stored in
            // Filled from outside (the saved car): show it unless the field already says the same.
            let current = CarColors.named(text)?.id ?? text.trimmingCharacters(in: .whitespaces)
            if current != stored { text = CarColors.display(stored, lang: lang) }
        }
        .onChange(of: text) { _, typed in
            value = CarColors.named(typed)?.id ?? typed.trimmingCharacters(in: .whitespaces)
        }
        .sheet(isPresented: $listing, onDismiss: { if typeOther { typeOther = false; focused = true } }) {
            ColorListSheet(selected: CarColors.named(text), lang: lang) { color in
                if let color {
                    choose(color)
                } else {
                    text = ""
                    typeOther = true
                }
                listing = false
            }
        }
    }

    private func choose(_ color: CarColor) {
        text = color.name(lang)
        focused = false
    }
}

private struct Swatch: View {
    let color: CarColor

    var body: some View {
        Circle()
            .fill(color.swatch)
            .frame(width: 22, height: 22)
            .overlay(Circle().strokeBorder(Theme.ghostStroke, lineWidth: 1))
            .accessibilityHidden(true)
    }
}

/// Every listed colour, then "Other" (nil), which lets the driver type one.
private struct ColorListSheet: View {
    let selected: CarColor?
    let lang: String
    let pick: (CarColor?) -> Void

    var body: some View {
        let w = Words(lang: lang)
        NavigationStack {
            List {
                ForEach(CarColors.all) { color in
                    Button { pick(color) } label: {
                        HStack(spacing: Theme.Space.s10) {
                            Swatch(color: color)
                            Text(color.name(lang)).foregroundStyle(Theme.ink)
                            Spacer()
                            if color == selected {
                                Image(systemName: "checkmark").foregroundStyle(Theme.navy)
                            }
                        }
                    }
                }
                Button { pick(nil) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(w.otherColor).foregroundStyle(Theme.ink)
                        Text(w.otherColorHint).appFont(.footnote).foregroundStyle(Theme.muted)
                    }
                }
            }
            .navigationTitle(w.carColor)
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
    }
}

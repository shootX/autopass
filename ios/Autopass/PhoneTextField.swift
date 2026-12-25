import SwiftUI
import UIKit

/// The sign-in phone field, "599 12 34 56". SwiftUI's TextField jumps the caret to the end whenever the
/// grouping spaces are put back, so typing or deleting in the middle of the number went wrong. This field
/// regroups on every keystroke and puts the caret back after the same digit it was after.
struct PhoneTextField: UIViewRepresentable {
    @Environment(\.appLanguage) private var lang
    @Binding var text: String
    @Binding var focused: Bool
    var placeholder = "599 12 34 56"
    var accessibilityLabel = ""

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.delegate = context.coordinator
        field.keyboardType = .phonePad
        field.textContentType = .telephoneNumber
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.smartInsertDeleteType = .no
        field.textColor = UIColor(Theme.ink)
        field.tintColor = UIColor(Theme.navy)
        field.font = AppFont.uiFont(lang: lang, size: 17, weight: .regular)
        context.coordinator.lang = lang
        field.backgroundColor = .clear
        field.borderStyle = .none
        field.attributedPlaceholder = NSAttributedString(string: placeholder, attributes: [.foregroundColor: UIColor(Theme.placeholder)])
        field.accessibilityLabel = accessibilityLabel
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.setContentHuggingPriority(.defaultLow, for: .vertical)
        field.contentVerticalAlignment = .center
        field.text = text
        return field
    }

    /// Only pushes SwiftUI state into the field when it really differs: touching the text or the font of a field
    /// that is being edited moves its caret, and resigning it from here raced with the tap that focused it.
    func updateUIView(_ field: UITextField, context: Context) {
        context.coordinator.parent = self
        if field.text != text { field.text = text }
        if context.coordinator.lang != lang {
            context.coordinator.lang = lang
            field.font = AppFont.uiFont(lang: lang, size: 17, weight: .regular)
        }
        field.accessibilityLabel = accessibilityLabel
        // A tap on the flag or +995 asks for focus; leaving the field is left to UIKit.
        if focused, !field.isFirstResponder {
            DispatchQueue.main.async { if !field.isFirstResponder { field.becomeFirstResponder() } }
        }
    }

    /// "+995 599123456", "599123456" or "59912" → "599 12 34 56" / "599 12": the 9 local digits in groups 3-2-2-2.
    static func grouped(_ raw: String) -> String {
        var all = raw.filter(\.isNumber)
        if all.count > 9, all.hasPrefix("995") { all.removeFirst(3) }
        let digits = Array(all.prefix(9))
        var out = ""
        for (index, digit) in digits.enumerated() {
            if index == 3 || index == 5 || index == 7 { out.append(" ") }
            out.append(digit)
        }
        return out
    }

    /// Where the caret goes in grouped text so that `digits` digits stand before it.
    static func caret(afterDigits digits: Int, in grouped: String) -> Int {
        guard digits > 0 else { return 0 }
        var seen = 0
        for (offset, char) in grouped.enumerated() where char.isNumber {
            seen += 1
            if seen == digits { return offset + 1 }
        }
        return grouped.count
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: PhoneTextField
        var lang = ""

        init(_ parent: PhoneTextField) { self.parent = parent }

        func textField(_ field: UITextField, shouldChangeCharactersIn range: NSRange, replacementString string: String) -> Bool {
            let current = field.text ?? ""
            guard let swiftRange = Range(range, in: current) else { return false }
            var start = range.location
            var raw = current.replacingCharacters(in: swiftRange, with: string)
            // Backspace on a space deletes the digit in front of it.
            if string.isEmpty, range.length == 1, current[swiftRange] == " ", range.location > 0,
               let previous = Range(NSRange(location: range.location - 1, length: 2), in: current) {
                raw = current.replacingCharacters(in: previous, with: "")
                start -= 1
            }
            let typed = string.isEmpty ? 0 : (string as NSString).length
            let before = (raw as NSString).substring(to: min(start + typed, (raw as NSString).length))
            let next = PhoneTextField.grouped(raw)
            // A pasted or autofilled "+995…" number loses its country code: the caret then goes to the end.
            let pastedCountry = raw.filter(\.isNumber).count > 9 && raw.filter(\.isNumber).hasPrefix("995")
            let caret = pastedCountry ? next.count : PhoneTextField.caret(afterDigits: before.filter(\.isNumber).count, in: next)

            field.text = next
            if let position = field.position(from: field.beginningOfDocument, offset: caret) {
                field.selectedTextRange = field.textRange(from: position, to: position)
            }
            parent.text = next
            return false
        }

        func textFieldDidBeginEditing(_ field: UITextField) {
            if !parent.focused { parent.focused = true }
        }

        func textFieldDidEndEditing(_ field: UITextField) {
            if parent.focused { parent.focused = false }
        }
    }
}

import SwiftUI
import UIKit

/// Plate input that checks every keystroke against its slot, so the field only ever shows a valid
/// AA-000-AA prefix: capital Latin letters in the letter slots, digits in the middle. The keyboard follows
/// the slot, letters first, then the number pad, then letters again.
struct PlateTextField: UIViewRepresentable {
    @Environment(\.appLanguage) private var lang
    @Binding var text: String
    @Binding var focused: Bool
    var label: String
    var autoFocus = false

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> LatinTextField {
        let field = LatinTextField()
        field.delegate = context.coordinator
        field.autocapitalizationType = .allCharacters
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.smartDashesType = .no
        field.smartQuotesType = .no
        field.smartInsertDeleteType = .no
        field.textAlignment = .center
        field.textColor = UIColor(Theme.ink)
        field.tintColor = UIColor(Theme.navy)
        field.font = AppFont.uiFont(lang: lang, size: 28, weight: .bold)
        field.adjustsFontSizeToFitWidth = true
        field.minimumFontSize = 18
        field.backgroundColor = .clear
        field.borderStyle = .none
        field.attributedPlaceholder = NSAttributedString(
            string: "XX-777-XX",
            attributes: [.foregroundColor: UIColor(Theme.muted)]
        )
        field.accessibilityLabel = label
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.text = text
        field.keyboardType = Coordinator.keyboard(for: text)
        if autoFocus {
            // After the sheet has slid up, so the keyboard opens with it in place.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { field.becomeFirstResponder() }
        }
        return field
    }

    func updateUIView(_ field: LatinTextField, context: Context) {
        context.coordinator.parent = self
        if field.text != text {
            field.text = text
            context.coordinator.switchKeyboard(field)
        }
        field.font = AppFont.uiFont(lang: lang, size: 28, weight: .bold)
        field.accessibilityLabel = label
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: PlateTextField

        init(_ parent: PlateTextField) { self.parent = parent }

        /// Number pad while the next character goes into a digit slot, letters otherwise.
        static func keyboard(for text: String) -> UIKeyboardType {
            (2...4).contains(PlateInput.normalize(text).count) ? .numberPad : .asciiCapable
        }

        func switchKeyboard(_ field: UITextField) {
            let keyboard = Self.keyboard(for: field.text ?? "")
            guard field.keyboardType != keyboard else { return }
            field.keyboardType = keyboard
            field.reloadInputViews()
        }

        func textField(_ field: UITextField, shouldChangeCharactersIn range: NSRange, replacementString string: String) -> Bool {
            let current = field.text ?? ""
            guard let swiftRange = Range(range, in: current) else { return false }
            var raw = current.replacingCharacters(in: swiftRange, with: string)
            // Deleting a dash means deleting the character in front of it.
            if string.isEmpty, current[swiftRange] == "-", range.location > 0,
               let previous = Range(NSRange(location: range.location - 1, length: 1), in: current) {
                raw = current.replacingCharacters(in: previous.lowerBound..<swiftRange.upperBound, with: "")
            }
            let next = PlateInput.formatted(PlateInput.normalize(raw))
            field.text = next
            field.selectedTextRange = field.textRange(from: field.endOfDocument, to: field.endOfDocument)
            parent.text = next
            if PlateInput.valid(PlateInput.normalize(next)) {
                // Plate complete: hide the keyboard, the next step is a pick.
                field.resignFirstResponder()
            } else {
                switchKeyboard(field)
            }
            return false
        }

        func textFieldDidBeginEditing(_ field: UITextField) {
            parent.focused = true
        }

        func textFieldDidEndEditing(_ field: UITextField) {
            parent.focused = false
        }

        func textFieldShouldReturn(_ field: UITextField) -> Bool {
            field.resignFirstResponder()
            return true
        }
    }
}

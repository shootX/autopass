import PhotosUI
import SwiftUI
import UIKit

/// Copy for scanning the tech passport.
extension Words {
    var scanPassport: String { pick("ტექპასპორტის სკანირება", "Scan the tech passport", "Сканировать техпаспорт") }
    var scanPassportHint: String {
        pick("გადაუღე ტექპასპორტის უკანა მხარეს: მარკა, მოდელი, VIN. წელი წინა მხარესაა. ფოტო ტელეფონზე იკითხება და არსად იგზავნება.",
             "Take a photo of the back of the tech passport: make, model, VIN. The year is on the front. The photo is read on your phone and never sent.",
             "Сфотографируйте оборотную сторону техпаспорта: марка, модель, VIN. Год на лицевой стороне. Фото читается на телефоне и никуда не отправляется.")
    }
    var takePhoto: String { pick("ფოტოს გადაღება", "Take a photo", "Сделать фото") }
    var choosePhoto: String { pick("ფოტოს არჩევა", "Choose a photo", "Выбрать фото") }
    var scanFrontForYear: String {
        pick("წლისთვის გადაუღე წინა მხარესაც.", "For the year, also photograph the front.", "Для года сфотографируйте и лицевую сторону.")
    }
    var scanNothing: String {
        pick("ტექპასპორტი ვერ წავიკითხე. გადაუღე ახლოდან, კარგ სინათლეზე, ანარეკლის გარეშე.",
             "Couldn't read the tech passport. Take it closer, in good light, without glare.",
             "Не удалось прочитать техпаспорт. Снимите ближе, при хорошем свете, без бликов.")
    }
    var fillForm: String { pick("ფორმის შევსება", "Fill in the form", "Заполнить форму") }
    var vin: String { pick("VIN კოდი", "VIN", "VIN") }
    var carColor: String { pick("ფერი", "Colour", "Цвет") }
    var engine: String { pick("ძრავი", "Engine", "Двигатель") }
    var optional: String { pick("არასავალდებულო", "Optional", "Необязательно") }
    var passportCheck: String {
        pick("ტექპასპორტიდან შევავსე. გადაამოწმე და აირჩიე დანარჩენი:", "Filled in from the tech passport. Check it and pick the rest:",
             "Заполнено из техпаспорта. Проверьте и выберите остальное:")
    }
    var passportDone: String {
        pick("ტექპასპორტიდან შევავსე. გადაამოწმე და შეინახე.", "Filled in from the tech passport. Check it and save.", "Заполнено из техпаспорта. Проверьте и сохраните.")
    }
    var petrolGrade: String { pick("ბენზინის მარკა", "Petrol grade", "Марка бензина") }
}

/// Reads the tech passport from a photo on the phone (`PassportReader`) and hands the fields to the add form.
/// Each photo fills what is still missing, so the back and the front can be taken one after the other.
struct PassportScanView: View {
    let onDone: (PassportScan) -> Void
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var scan = PassportScan()
    @State private var camera = false
    @State private var library: PhotosPickerItem?
    @State private var busy = false
    @State private var error = ""

    private var w: Words { Words(lang: app.lang) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.s14) {
                Text(w.scanPassport)
                    .textHero()
                    .foregroundStyle(Theme.ink)
                Text(w.scanPassportHint)
                    .textSecondary()
                    .foregroundStyle(Theme.ink2)
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    GhostButton(title: w.takePhoto) { camera = true }
                        .disabled(busy)
                }
                PhotosPicker(selection: $library, matching: .images) {
                    Text(w.choosePhoto)
                        .appFont(.body, weight: .semibold)
                        .foregroundStyle(Theme.navy)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
                }
                .disabled(busy)
                if busy { ProgressView().frame(maxWidth: .infinity) }
                if !scan.isEmpty { found }
                if !scan.isEmpty, scan.year == nil { Note(text: w.scanFrontForYear) }
                if !error.isEmpty { Note(text: error, bad: true) }
                PrimaryButton(title: w.fillForm, loading: false) {
                    onDone(scan)
                    dismiss()
                }
                .disabled(scan.isEmpty || busy)
                .opacity(scan.isEmpty ? 0.45 : 1)
                TextButton(title: app.text(.cancel)) { dismiss() }
                    .frame(maxWidth: .infinity)
            }
            .padding(Theme.Space.s22)
        }
        .background(Theme.background)
        .fullScreenCover(isPresented: $camera) {
            CameraPicker { image in read(image) }
                .ignoresSafeArea()
        }
        .onChange(of: library) { _, item in
            guard let item else { return }
            library = nil
            Task {
                guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
                    error = w.scanNothing
                    return
                }
                read(image)
            }
        }
    }

    private var found: some View {
        let fuel = scan.fuel?.title(w) ?? (scan.petrol ? w.petrol : nil)
        let rows: [(String, String?)] = [
            (app.text(.plate), scan.plate.map(PlateInput.formatted)),
            (app.text(.brand), scan.make),
            (app.text(.model), scan.model),
            (app.text(.year), scan.year.map(String.init)),
            (w.engine, scan.engineCC.map { "\($0) cm³" }),
            (w.fuel, fuel),
            (w.vin, scan.vin),
            (w.carColor, scan.color),
        ]
        return VStack(alignment: .leading, spacing: Theme.Space.s8) {
            ForEach(rows.indices, id: \.self) { index in
                let row = rows[index]
                HStack(alignment: .firstTextBaseline) {
                    Text(row.0).textBadge().foregroundStyle(Theme.muted)
                    Spacer()
                    Text(row.1 ?? "—")
                        .appFont(.body, weight: .semibold)
                        .foregroundStyle(row.1 == nil ? Theme.muted : Theme.ink)
                        .multilineTextAlignment(.trailing)
                }
            }
        }
        .fieldStyle()
    }

    /// The image lives only in memory while Vision reads it.
    private func read(_ image: UIImage) {
        busy = true
        error = ""
        Task {
            defer { busy = false }
            do {
                let next = try await PassportReader.read(image)
                if next.isEmpty {
                    error = w.scanNothing
                } else {
                    scan = scan.merged(with: next)
                }
            } catch {
                self.error = w.scanNothing
            }
        }
    }
}

/// The system camera for one still photo.
private struct CameraPicker: UIViewControllerRepresentable {
    let onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker

        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onImage(image) }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

import PhotosUI
import SwiftUI
import UIKit

/// Copy for scanning the tech passport.
extension Words {
    var scanPassport: String { pick("ტექპასპორტის სკანირება", "Scan the tech passport", "Сканировать техпаспорт") }
    var scanPassportHint: String {
        pick("კამერა QR-ს და VIN-ს თვითონ წაიკითხავს. ფოტო არსად იგზავნება.", "The camera reads the QR and the VIN itself. No photo is sent.",
             "Камера сама прочитает QR и VIN. Фото никуда не отправляется.")
    }
    var recommended: String { pick("რეკომენდებული", "Recommended", "Рекомендуем") }
    var fillByHand: String { pick("ხელით შევსება", "Fill in by hand", "Заполнить вручную") }
    var fillByHandHint: String { pick("აირჩიე მარკა, მოდელი და წელი სიიდან.", "Pick the make, model and year from the list.", "Выберите марку, модель и год из списка.") }
    var placeBack: String {
        pick("მოათავსე ტექპასპორტის უკანა მხარე ჩარჩოში, QR კოდიანად", "Fit the back of the tech passport, with its QR code, in the frame",
             "Поместите оборотную сторону техпаспорта с QR-кодом в рамку")
    }
    var placeFront: String { pick("მოათავსე ტექპასპორტის წინა მხარე ჩარჩოში", "Fit the front of the tech passport in the frame", "Поместите лицевую сторону техпаспорта в рамку") }
    var backSide: String { pick("უკანა მხარე", "Back side", "Оборотная сторона") }
    var frontSide: String { pick("წინა მხარე", "Front side", "Лицевая сторона") }
    var lookingForCard: String { pick("ვეძებ ტექპასპორტს…", "Looking for the tech passport…", "Ищу техпаспорт…") }
    var processing: String { pick("მონაცემები მუშავდება…", "Reading the data…", "Обрабатываю данные…") }
    var scanRead: String { pick("წაკითხულია", "Read", "Прочитано") }
    var fromPhoto: String { pick("ფოტოდან", "From a photo", "Из фото") }
    var continueWithFound: String { pick("გაგრძელება ნაპოვნით", "Continue with what was found", "Продолжить с найденным") }
    var scanNothing: String {
        pick("ტექპასპორტი ვერ წავიკითხე. გადაუღე ახლოდან, კარგ სინათლეზე, ანარეკლის გარეშე.",
             "Couldn't read the tech passport. Take it closer, in good light, without glare.",
             "Не удалось прочитать техпаспорт. Снимите ближе, при хорошем свете, без бликов.")
    }
    var makeAndModel: String { pick("მარკა და მოდელი", "Make and model", "Марка и модель") }
    var vin: String { pick("VIN კოდი", "VIN", "VIN") }
    var carColor: String { pick("ფერი", "Colour", "Цвет") }
    var optional: String { pick("არასავალდებულო", "Optional", "Необязательно") }
    var petrolGrade: String { pick("ბენზინის მარკა", "Petrol grade", "Марка бензина") }
    var passportCheck: String {
        pick("ტექპასპორტიდან შევავსე. აირჩიე დანარჩენი:", "Filled in from the tech passport. Pick the rest:", "Заполнено из техпаспорта. Выберите остальное:")
    }
    var passportDone: String {
        pick("ტექპასპორტიდან შევავსე. გადაამოწმე და შეინახე.", "Filled in from the tech passport. Check it and save.", "Заполнено из техпаспорта. Проверьте и сохраните.")
    }
}

/// Full-screen live camera with a card-shaped frame. Frames vote (`PassportVotes`); once the needed fields agree,
/// a green check shows and the screen closes by itself.
struct PassportCameraScreen: View {
    /// Reading the front side, for the year.
    let front: Bool
    let onDone: (PassportScan) -> Void
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var votes = PassportVotes()
    @State private var done = false
    @State private var library: PhotosPickerItem?
    @State private var error = ""
    @State private var seconds = 0

    private var w: Words { Words(lang: app.lang) }

    var body: some View {
        GeometryReader { geo in
            let focus = cardRect(geo.size)
            ZStack {
                PassportCameraPreview(focus: focus, denied: app.text(.cameraDenied), settings: app.text(.settings)) { scan in
                    add(scan, sure: false)
                }
                CardMask(focus: focus)
                    .fill(Color.black.opacity(0.55), style: FillStyle(eoFill: true))
                    .allowsHitTesting(false)
                CardCorners(focus: focus)
                    .stroke(done ? Theme.success : Color.white, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .animation(.easeOut(duration: 0.2), value: done)
                    .allowsHitTesting(false)
                VStack(spacing: Theme.Space.s14) {
                    topBar
                    Text(front ? w.placeFront : w.placeBack)
                        .appFont(.subheadline, weight: .semibold)
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, Theme.Space.s22)
                    Spacer()
                    panel
                }
                .padding(.top, 56)
                .padding(.bottom, 36)
                if done { successBadge.position(x: focus.midX, y: focus.midY) }
            }
        }
        .ignoresSafeArea()
        .background(Color.black)
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                seconds += 1
            }
        }
        .onChange(of: library) { _, item in
            guard let item else { return }
            library = nil
            Task { await readPhoto(item) }
        }
    }

    private var topBar: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Color.white.opacity(0.18)))
            }
            .accessibilityLabel(app.text(.cancel))
            Spacer()
            Text(front ? w.frontSide : w.backSide)
                .appFont(.headline, weight: .semibold)
                .foregroundStyle(.white)
            Spacer()
            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal, Theme.Space.s14)
    }

    private var panel: some View {
        VStack(spacing: Theme.Space.s10) {
            HStack(spacing: Theme.Space.s8) {
                if !done { ProgressView().tint(.white) }
                Text(done ? w.scanRead : (votes.isEmpty ? w.lookingForCard : w.processing))
                    .appFont(.subheadline, weight: .semibold)
                    .foregroundStyle(.white)
            }
            HStack(spacing: Theme.Space.s6) {
                if front {
                    chip(app.text(.year), votes.confirmed(.year))
                } else {
                    chip(app.text(.plate), votes.confirmed(.plate))
                    chip(w.makeAndModel, votes.confirmed(.makeModel) || votes.confirmed(.make))
                    chip("VIN", votes.confirmed(.vin))
                }
            }
            if !error.isEmpty {
                Text(error).appFont(.footnote, weight: .semibold).foregroundStyle(.white).multilineTextAlignment(.center)
            }
            HStack(spacing: Theme.Space.s10) {
                PhotosPicker(selection: $library, matching: .images) {
                    Label(w.fromPhoto, systemImage: "photo")
                        .appFont(.subheadline, weight: .semibold)
                        .foregroundStyle(.white)
                        .padding(.horizontal, Theme.Space.s14)
                        .frame(minHeight: 44)
                        .background(Capsule().fill(Color.white.opacity(0.18)))
                }
                // A card that never settles: take what was read and fix the rest by hand.
                if !votes.isEmpty, seconds >= 8, !done {
                    Button(w.continueWithFound) { finish() }
                        .appFont(.subheadline, weight: .semibold)
                        .foregroundStyle(Theme.navy)
                        .padding(.horizontal, Theme.Space.s14)
                        .frame(minHeight: 44)
                        .background(Capsule().fill(Color.white))
                }
            }
        }
        .padding(.horizontal, Theme.Space.s14)
    }

    private func chip(_ title: String, _ ok: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: ok ? "checkmark.circle.fill" : "circle.dotted")
            Text(title).lineLimit(1)
        }
        .appFont(.footnote, weight: .semibold)
        .foregroundStyle(ok ? Theme.success : Color.white.opacity(0.8))
        .padding(.horizontal, 10)
        .frame(minHeight: 30)
        .background(Capsule().fill(Color.black.opacity(0.45)))
    }

    private var successBadge: some View {
        Image(systemName: "checkmark.circle.fill")
            .font(.system(size: 72, weight: .bold))
            .foregroundStyle(Color.white, Theme.success)
            .transition(.scale.combined(with: .opacity))
            .accessibilityLabel(w.scanRead)
    }

    /// The card's shape (85.6 × 54 mm), nearly the screen's width, a little above the middle.
    private func cardRect(_ size: CGSize) -> CGRect {
        let width = size.width - 32
        let height = width / 1.586
        return CGRect(x: 16, y: size.height * 0.4 - height / 2, width: width, height: height)
    }

    private func add(_ scan: PassportScan, sure: Bool) {
        guard !done else { return }
        votes.add(scan, sure: sure)
        if front ? votes.frontDone : votes.backDone { finish() }
    }

    private func finish() {
        guard !done else { return }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { done = true }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        let result = votes.result
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            onDone(result)
            dismiss()
        }
    }

    /// A still photo is read once and trusted like two frames; it ends the scan with whatever it gave.
    private func readPhoto(_ item: PhotosPickerItem) async {
        error = ""
        guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data),
              let scan = try? await PassportReader.read(image), !scan.isEmpty else {
            error = w.scanNothing
            return
        }
        add(scan, sure: true)
        finish()
    }
}

/// Dark veil over the camera with a card-shaped hole.
private struct CardMask: Shape {
    let focus: CGRect

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        path.addRoundedRect(in: focus, cornerSize: CGSize(width: 14, height: 14))
        return path
    }
}

/// Corner brackets of the card frame.
private struct CardCorners: Shape {
    let focus: CGRect

    func path(in rect: CGRect) -> Path {
        let arm: CGFloat = 30
        var path = Path()
        let f = focus
        path.move(to: CGPoint(x: f.minX, y: f.minY + arm)); path.addLine(to: CGPoint(x: f.minX, y: f.minY)); path.addLine(to: CGPoint(x: f.minX + arm, y: f.minY))
        path.move(to: CGPoint(x: f.maxX - arm, y: f.minY)); path.addLine(to: CGPoint(x: f.maxX, y: f.minY)); path.addLine(to: CGPoint(x: f.maxX, y: f.minY + arm))
        path.move(to: CGPoint(x: f.maxX, y: f.maxY - arm)); path.addLine(to: CGPoint(x: f.maxX, y: f.maxY)); path.addLine(to: CGPoint(x: f.maxX - arm, y: f.maxY))
        path.move(to: CGPoint(x: f.minX + arm, y: f.maxY)); path.addLine(to: CGPoint(x: f.minX, y: f.maxY)); path.addLine(to: CGPoint(x: f.minX, y: f.maxY - arm))
        return path
    }
}

/// The two ways to add a car: scanning the tech passport (first, recommended) or picking by hand.
struct AddModeCards: View {
    let onScan: () -> Void
    let onManual: () -> Void
    @Environment(AppModel.self) private var app

    var body: some View {
        let w = Words(lang: app.lang)
        VStack(spacing: Theme.Space.s14) {
            card(icon: "qrcode.viewfinder", title: w.scanPassport, hint: w.scanPassportHint, badge: w.recommended, strong: true, action: onScan)
            card(icon: "square.and.pencil", title: w.fillByHand, hint: w.fillByHandHint, badge: nil, strong: false, action: onManual)
        }
        .padding(.top, Theme.Space.s8)
    }

    private func card(icon: String, title: String, hint: String, badge: String?, strong: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: Theme.Space.s14) {
                Image(systemName: icon)
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(strong ? Color.white : Theme.navy)
                    .frame(width: 52, height: 52)
                    .background(RoundedRectangle(cornerRadius: 14).fill(strong ? Theme.navy : Theme.background))
                VStack(alignment: .leading, spacing: Theme.Space.s6) {
                    if let badge {
                        Text(badge)
                            .textBadge()
                            .foregroundStyle(Theme.success)
                    }
                    Text(title).appFont(.headline, weight: .semibold).foregroundStyle(Theme.ink)
                    Text(hint).textSecondary().foregroundStyle(Theme.ink2).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                ChevronMark()
            }
            .padding(Theme.Space.s14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 18).fill(Theme.surface))
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(strong ? Theme.navy : Theme.ghostStroke, lineWidth: strong ? 2 : 1))
        }
        .buttonStyle(.plain)
    }
}

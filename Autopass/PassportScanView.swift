import PhotosUI
import SwiftUI
import UIKit

/// Copy for scanning the tech passport.
extension Words {
    var scanPassport: String { pick("ტექპასპორტის სკანირება", "Scan the tech passport", "Сканировать техпаспорт") }
    var scanPassportHint: String {
        pick("ორი ნაბიჯი: ჯერ უკანა მხარე (QR და VIN), მერე წინა (წელი). ფოტო არსად იგზავნება.",
             "Two steps: the back first (QR and VIN), then the front (year). No photo is sent.",
             "Два шага: сначала оборотная сторона (QR и VIN), потом лицевая (год). Фото никуда не отправляется.")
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
    func stepOf(_ step: Int, _ total: Int) -> String { pick("ნაბიჯი \(step) / \(total)", "Step \(step) of \(total)", "Шаг \(step) из \(total)") }
    var backTitle: String { pick("ტექპასპორტის უკანა მხარე", "Back of the tech passport", "Оборотная сторона техпаспорта") }
    var backWhy: String {
        pick("მხარე, სადაც QR კოდი და VIN წერია. QR-იდან ვიღებთ ნომერს, მარკას და მოდელს, ტექსტიდან VIN-ს. ბარათი მთლიანად ჩარჩოში მოათავსე.",
             "The side with the QR code and the VIN. The QR gives the plate, make and model; the text gives the VIN. Fit the whole card in the frame.",
             "Сторона с QR-кодом и VIN. Из QR берём номер, марку и модель, из текста — VIN. Поместите карточку в рамку целиком.")
    }
    var frontTitle: String { pick("ახლა მოაბრუნე: წინა მხარე", "Now turn it over: front side", "Теперь переверните: лицевая сторона") }
    var frontWhy: String {
        pick("აქედან მხოლოდ გამოშვების წელს ვიღებთ (ველი B). პირად მონაცემებს არ ვკითხულობთ. თუ არ გინდა, გამოტოვე.",
             "Only the year of manufacture is taken from here (field B). Personal data is not read. You can skip it.",
             "Отсюда берём только год выпуска (поле B). Личные данные не читаем. Можно пропустить.")
    }
    var holdSteady: String { pick("დაიჭირე უძრავად, ბარათი ჩარჩოს შიგნით", "Hold still, card inside the frame", "Держите неподвижно, карточка в рамке") }
    var skipYear: String { pick("წლის გარეშე გაგრძელება", "Continue without the year", "Продолжить без года") }
    var pickBrand: String { pick("აირჩიე მარკა სიიდან", "Pick the make from the list", "Выбрать марку из списка") }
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

/// Full-screen live camera with a card-shaped frame, in two named steps: 1) the back side (QR: plate, make, model;
/// text: VIN), 2) the front side, only for the year. Frames vote (`PassportVotes`); each step ends with a green check.
struct PassportCameraScreen: View {
    /// Open straight on the front side (the review card asked only for the year).
    let front: Bool
    let onDone: (PassportScan) -> Void
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var votes = PassportVotes()
    @State private var onFront = false
    @State private var done = false
    @State private var finished = false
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
                    .fill(Color.black.opacity(0.6), style: FillStyle(eoFill: true))
                    .allowsHitTesting(false)
                CardCorners(focus: focus)
                    .stroke(done ? Theme.success : Color.white, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .animation(.easeOut(duration: 0.2), value: done)
                    .allowsHitTesting(false)
                VStack(spacing: Theme.Space.s14) {
                    topBar
                    instructions
                    Spacer()
                    panel
                }
                .padding(.top, 52)
                .padding(.bottom, 34)
                if done { successBadge.position(x: focus.midX, y: focus.midY) }
            }
        }
        .ignoresSafeArea()
        .background(Color.black)
        .onAppear { onFront = front }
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
            Text(front ? w.frontSide : w.stepOf(onFront ? 2 : 1, 2))
                .appFont(.headline, weight: .semibold)
                .foregroundStyle(.white)
            Spacer()
            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal, Theme.Space.s14)
    }

    /// Which side to show and why, in one glance.
    private var instructions: some View {
        HStack(alignment: .top, spacing: Theme.Space.s10) {
            Image(systemName: onFront ? "person.text.rectangle" : "qrcode")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Theme.navy)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
            VStack(alignment: .leading, spacing: 4) {
                Text(onFront ? w.frontTitle : w.backTitle)
                    .appFont(.headline, weight: .bold)
                    .foregroundStyle(.white)
                Text(onFront ? w.frontWhy : w.backWhy)
                    .appFont(.footnote)
                    .foregroundStyle(Color.white.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(Theme.Space.s14)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.black.opacity(0.55)))
        .padding(.horizontal, Theme.Space.s14)
        .animation(.easeInOut(duration: 0.25), value: onFront)
    }

    private var panel: some View {
        VStack(spacing: Theme.Space.s10) {
            HStack(spacing: Theme.Space.s8) {
                if !done { ProgressView().tint(.white) }
                Text(done ? w.scanRead : (votes.isEmpty ? w.holdSteady : w.processing))
                    .appFont(.subheadline, weight: .semibold)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
            }
            HStack(spacing: Theme.Space.s6) {
                if onFront {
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
                if onFront {
                    // The year is optional: the driver can pick it in the form.
                    pill(w.skipYear) { finish() }
                } else if !votes.isEmpty, seconds >= 8, !done {
                    // A card that never settles: go on with what was read and fix the rest by hand.
                    pill(w.continueWithFound) { backFinished() }
                }
            }
        }
        .padding(.horizontal, Theme.Space.s14)
    }

    private func pill(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .appFont(.subheadline, weight: .semibold)
            .foregroundStyle(Theme.navy)
            .padding(.horizontal, Theme.Space.s14)
            .frame(minHeight: 44)
            .background(Capsule().fill(Color.white))
            .disabled(done)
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

    /// The card's shape (85.6 × 54 mm), nearly the screen's width, a little below the instructions.
    private func cardRect(_ size: CGSize) -> CGRect {
        let width = size.width - 32
        let height = width / 1.586
        return CGRect(x: 16, y: size.height * 0.45 - height / 2, width: width, height: height)
    }

    private func add(_ scan: PassportScan, sure: Bool) {
        guard !done, !finished else { return }
        votes.add(scan, sure: sure)
        if onFront {
            if votes.frontDone { finish() }
        } else if votes.backDone {
            backFinished()
        }
    }

    /// Back side read: a green check, then the front side (unless the year is already known).
    private func backFinished() {
        guard !done else { return }
        flash()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            if votes.frontDone {
                complete()
            } else {
                withAnimation { done = false; onFront = true }
                seconds = 0
                error = ""
            }
        }
    }

    private func finish() {
        guard !done else { return }
        flash()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { complete() }
    }

    private func flash() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { done = true }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    private func complete() {
        guard !finished else { return }
        finished = true
        onDone(votes.result)
        dismiss()
    }

    /// A still photo is read once and trusted like two frames.
    private func readPhoto(_ item: PhotosPickerItem) async {
        error = ""
        guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data),
              let scan = try? await PassportReader.read(image), !scan.isEmpty else {
            error = w.scanNothing
            return
        }
        votes.add(scan, sure: true)
        if onFront { finish() } else { backFinished() }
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

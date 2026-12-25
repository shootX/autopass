import AVFoundation
import SwiftUI
import UIKit
import Vision
import VisionKit

/// Copy for scanning the tech passport.
extension Words {
    var scanPassport: String { pick("ტექპასპორტის სკანირება", "Scan the tech passport", "Сканировать техпаспорт") }
    var scanPassportHint: String {
        pick("ორი ნაბიჯი უკანა მხარეზე: QR კოდი, მერე VIN. ფოტო არ იღება და არსად იგზავნება.",
             "Two steps on the back side: the QR code, then the VIN. No photo is taken or sent.",
             "Два шага на оборотной стороне: QR-код, затем VIN. Фото не делается и никуда не отправляется.")
    }
    var recommended: String { pick("რეკომენდებული", "Recommended", "Рекомендуем") }
    var fillByHand: String { pick("ხელით შევსება", "Fill in by hand", "Заполнить вручную") }
    var fillByHandHint: String { pick("აირჩიე მარკა, მოდელი და წელი სიიდან.", "Pick the make, model and year from the list.", "Выберите марку, модель и год из списка.") }
    func stepOf(_ step: Int, _ total: Int) -> String { pick("ნაბიჯი \(step) / \(total)", "Step \(step) of \(total)", "Шаг \(step) из \(total)") }
    var qrTitle: String { pick("QR კოდი ტექპასპორტის უკანა მხარეზე", "The QR code on the back of the tech passport", "QR-код на обороте техпаспорта") }
    var qrWhy: String {
        pick("QR კოდი ჩარჩოში მოათავსე. აქედან ვიღებთ მარკას და მოდელს.",
             "Fit the QR code in the frame. It gives the make and model.",
             "Поместите QR-код в рамку. Из него берём марку и модель.")
    }
    var vinTitle: String { pick("VIN კოდი (ველი E)", "The VIN (field E)", "VIN (поле E)") }
    var vinWhy: String {
        pick("იმავე მხარეზე 17-სიმბოლოიანი ხაზი მოათავსე ზოლში. მონიშნულ VIN-ს შეეხე ან დააჭირე „გამოყენება“.",
             "On the same side, fit the 17-character line in the strip. Tap the highlighted VIN or press Use.",
             "На той же стороне поместите строку из 17 символов в полосу. Нажмите на выделенный VIN или «Использовать».")
    }
    var lookingForQR: String { pick("ვეძებ QR კოდს…", "Looking for the QR code…", "Ищу QR-код…") }
    var lookingForVin: String { pick("ვეძებ VIN-ს…", "Looking for the VIN…", "Ищу VIN…") }
    var notPassportCode: String {
        pick("ეს QR ტექპასპორტის არ არის. მოათავსე ტექპასპორტის უკანა მხარის QR.",
             "This QR code is not the tech passport's. Use the QR on the back of the tech passport.",
             "Это не QR техпаспорта. Наведите на QR на обороте техпаспорта.")
    }
    var useVin: String { pick("გამოყენება", "Use", "Использовать") }
    var skipVin: String { pick("VIN-ის გარეშე", "Without the VIN", "Без VIN") }
    var scanRead: String { pick("წაკითხულია", "Read", "Прочитано") }
    var scannerUnsupported: String {
        pick("ამ მოწყობილობაზე სკანერი არ მუშაობს. შეავსე ხელით.", "The scanner doesn't work on this device. Fill it in by hand.",
             "Сканер не работает на этом устройстве. Заполните вручную.")
    }
    var pickBrand: String { pick("აირჩიე მარკა სიიდან", "Pick the make from the list", "Выбрать марку из списка") }
    var vin: String { pick("VIN კოდი", "VIN", "VIN") }
    var carColor: String { pick("ფერი", "Colour", "Цвет") }
    var optional: String { pick("არასავალდებულო", "Optional", "Необязательно") }
    var passportCheck: String {
        pick("ტექპასპორტიდან შევავსე. აირჩიე დანარჩენი:", "Filled in from the tech passport. Pick the rest:", "Заполнено из техпаспорта. Выберите остальное:")
    }
    var passportDone: String {
        pick("ტექპასპორტიდან შევავსე. გადაამოწმე და შეინახე.", "Filled in from the tech passport. Check it and save.", "Заполнено из техпаспорта. Проверьте и сохраните.")
    }
}

/// The two scan steps, both on the back side of the card.
enum PassportScanStep {
    case qr, vin
}

/// Apple's system scanner (VisionKit `DataScannerViewController`, the one the Camera and Notes apps use), in two
/// steps: 1) the QR code → plate, make and model; 2) the VIN line in a narrow strip, which the driver confirms by
/// tapping it or pressing Use. The scanner reads live video on the phone; nothing is recorded, saved or sent.
struct PassportScannerScreen: View {
    let onDone: (PassportScan) -> Void
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var step = PassportScanStep.qr
    @State private var scan = PassportScan()
    @State private var foundVin: String?
    @State private var wrongCode = false
    @State private var flash = false
    @State private var ready = false
    @State private var finished = false

    private var w: Words { Words(lang: app.lang) }
    private var works: Bool { DataScannerViewController.isSupported && DataScannerViewController.isAvailable }

    var body: some View {
        GeometryReader { geo in
            let hole = holeRect(geo.size)
            ZStack {
                Color.black
                if ready {
                    if works {
                        PassportDataScanner(step: step, region: hole, onItems: found, onTap: tapped)
                            .id(step)
                        ScanMask(hole: hole)
                            .fill(Color.black.opacity(0.55), style: FillStyle(eoFill: true))
                            .allowsHitTesting(false)
                        ScanCorners(hole: hole)
                            .stroke(flash ? Theme.success : Color.white, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                            .animation(.easeOut(duration: 0.2), value: flash)
                            .allowsHitTesting(false)
                    } else {
                        unavailable
                    }
                }
                VStack(spacing: Theme.Space.s14) {
                    topBar
                    if works { instructions }
                    Spacer()
                    if works { panel }
                }
                .padding(.top, 52)
                .padding(.bottom, 34)
                if flash { badge.position(x: hole.midX, y: hole.midY) }
            }
        }
        .ignoresSafeArea()
        .background(Color.black)
        .task {
            // Ask for the camera first, so the scanner reports it as available.
            if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined {
                _ = await AVCaptureDevice.requestAccess(for: .video)
            }
            ready = true
        }
    }

    private var topBar: some View {
        HStack {
            Button {
                // Closed during the green check: the pending `complete()` must not hand this scan over after all.
                finished = true
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Color.white.opacity(0.18)))
            }
            .accessibilityLabel(app.text(.cancel))
            Spacer()
            if works {
                Text(w.stepOf(step == .qr ? 1 : 2, 2))
                    .appFont(.headline, weight: .semibold)
                    .foregroundStyle(.white)
            }
            Spacer()
            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal, Theme.Space.s14)
    }

    private var instructions: some View {
        HStack(alignment: .top, spacing: Theme.Space.s10) {
            Image(systemName: step == .qr ? "qrcode" : "barcode.viewfinder")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Theme.navy)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
            VStack(alignment: .leading, spacing: 4) {
                Text(step == .qr ? w.qrTitle : w.vinTitle)
                    .appFont(.headline, weight: .bold)
                    .foregroundStyle(.white)
                Text(step == .qr ? w.qrWhy : w.vinWhy)
                    .appFont(.footnote)
                    .foregroundStyle(Color.white.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(Theme.Space.s14)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.black.opacity(0.6)))
        .padding(.horizontal, Theme.Space.s14)
        .animation(.easeInOut(duration: 0.25), value: step)
    }

    @ViewBuilder private var panel: some View {
        VStack(spacing: Theme.Space.s10) {
            if step == .vin, let makeModel = scan.makeModel {
                // What the QR gave, so the driver sees step 1 worked.
                Label(makeModel, systemImage: "checkmark.circle.fill")
                    .appFont(.footnote, weight: .semibold)
                    .foregroundStyle(Theme.success)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 32)
                    .background(Capsule().fill(Color.black.opacity(0.6)))
            }
            if step == .vin, let vin = foundVin {
                vinCard(vin)
            } else if !flash {
                HStack(spacing: Theme.Space.s8) {
                    ProgressView().tint(.white)
                    Text(step == .qr ? (wrongCode ? w.notPassportCode : w.lookingForQR) : w.lookingForVin)
                        .appFont(.subheadline, weight: .semibold)
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, Theme.Space.s14)
            }
            if step == .vin {
                Button(w.skipVin) { complete() }
                    .appFont(.subheadline, weight: .semibold)
                    .foregroundStyle(.white)
                    .padding(.horizontal, Theme.Space.s14)
                    .frame(minHeight: 44)
                    .background(Capsule().fill(Color.white.opacity(0.18)))
                    .disabled(flash)
            }
        }
        .padding(.horizontal, Theme.Space.s14)
    }

    private func vinCard(_ vin: String) -> some View {
        let checked = VinCode.checkDigitOK(vin)
        return VStack(spacing: Theme.Space.s10) {
            Text(vin)
                .font(.system(size: 22, weight: .bold, design: .monospaced))
                .foregroundStyle(Theme.ink)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Label(checked ? w.vinChecked : w.vinCompare, systemImage: checked ? "checkmark.seal.fill" : "exclamationmark.circle")
                .appFont(.footnote, weight: .semibold)
                .foregroundStyle(checked ? Theme.success : Theme.muted)
            PrimaryButton(title: w.useVin) { useVin() }
        }
        .padding(Theme.Space.s14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.surface))
    }

    private var unavailable: some View {
        VStack(spacing: Theme.Space.s14) {
            Text(DataScannerViewController.isSupported ? app.text(.cameraDenied) : w.scannerUnsupported)
                .appFont(.headline, weight: .semibold)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            if DataScannerViewController.isSupported {
                Button(app.text(.settings)) {
                    guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                    UIApplication.shared.open(url)
                }
                .appFont(.headline, weight: .semibold)
            }
            Button(w.fillByHand) { dismiss() }
                .appFont(.subheadline, weight: .semibold)
                .foregroundStyle(.white)
        }
        .padding(Theme.Space.s22)
    }

    private var badge: some View {
        Image(systemName: "checkmark.circle.fill")
            .font(.system(size: 72, weight: .bold))
            .foregroundStyle(Color.white, Theme.success)
            .transition(.scale.combined(with: .opacity))
            .accessibilityLabel(w.scanRead)
    }

    /// A square for the QR, a narrow strip for the one VIN line, a little below the instructions.
    private func holeRect(_ size: CGSize) -> CGRect {
        let centerY = size.height * 0.5
        switch step {
        case .qr:
            let side = min(size.width - 80, 280)
            return CGRect(x: (size.width - side) / 2, y: centerY - side / 2, width: side, height: side)
        case .vin:
            let height: CGFloat = 84
            return CGRect(x: 16, y: centerY - height / 2, width: size.width - 32, height: height)
        }
    }

    private func found(_ items: [RecognizedItem]) {
        guard !flash, !finished else { return }
        switch step {
        case .qr:
            let codes = items.compactMap { item -> String? in
                if case .barcode(let code) = item { return code.payloadStringValue }
                return nil
            }
            guard !codes.isEmpty else { return }
            if let read = codes.lazy.compactMap({ PassportParser.qr($0) }).first {
                qrRead(read)
            } else {
                wrongCode = true
            }
        case .vin:
            let lines = items.compactMap { item -> String? in
                if case .text(let text) = item { return text.transcript }
                return nil
            }
            // The last VIN seen stays on screen until another one is read.
            if let vin = VinCode.find(in: lines) { foundVin = vin }
        }
    }

    /// Tapping a highlighted VIN takes it at once.
    private func tapped(_ item: RecognizedItem) {
        guard step == .vin, !flash, case .text(let text) = item, let vin = VinCode.find(in: [text.transcript]) else { return }
        foundVin = vin
        useVin()
    }

    private func qrRead(_ read: PassportScan) {
        scan = read
        wrongCode = false
        succeed {
            foundVin = nil
            step = .vin
        }
    }

    private func useVin() {
        guard let foundVin, !flash else { return }
        scan.vin = foundVin
        succeed { complete() }
    }

    /// A green check and a haptic, then the next step.
    private func succeed(then next: @escaping () -> Void) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { flash = true }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            withAnimation { flash = false }
            next()
        }
    }

    private func complete() {
        guard !finished else { return }
        finished = true
        onDone(scan)
        dismiss()
    }
}

/// The system scanner for one step: QR codes only, or English text only for the VIN, inside `region`.
private struct PassportDataScanner: UIViewControllerRepresentable {
    let step: PassportScanStep
    let region: CGRect
    let onItems: ([RecognizedItem]) -> Void
    let onTap: (RecognizedItem) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let types: Set<DataScannerViewController.RecognizedDataType> = step == .qr
            ? [.barcode(symbologies: [.qr])]
            // Vision has no Georgian; the VIN is Latin letters and digits.
            : [.text(languages: ["en-US"])]
        let scanner = DataScannerViewController(
            recognizedDataTypes: types,
            qualityLevel: .accurate,
            recognizesMultipleItems: step == .vin,
            isHighFrameRateTrackingEnabled: false,
            isPinchToZoomEnabled: true,
            isGuidanceEnabled: true,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        // The scanner starts once its view is on screen; the update below retries if this is too early.
        DispatchQueue.main.async { try? scanner.startScanning() }
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        context.coordinator.onItems = onItems
        context.coordinator.onTap = onTap
        if region.width > 0, scanner.regionOfInterest != region { scanner.regionOfInterest = region }
        if !scanner.isScanning { try? scanner.startScanning() }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    @MainActor final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var onItems: ([RecognizedItem]) -> Void = { _ in }
        var onTap: (RecognizedItem) -> Void = { _ in }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            onItems(allItems)
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didUpdate updatedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            onItems(allItems)
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didTapOn item: RecognizedItem) {
            onTap(item)
        }
    }
}

/// Dark veil over the camera with a hole for the QR or the VIN strip.
private struct ScanMask: Shape {
    let hole: CGRect

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        path.addRoundedRect(in: hole, cornerSize: CGSize(width: 14, height: 14))
        return path
    }
}

/// Corner brackets of the hole.
private struct ScanCorners: Shape {
    let hole: CGRect

    func path(in rect: CGRect) -> Path {
        let arm = min(30, hole.height / 3)
        var path = Path()
        let f = hole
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

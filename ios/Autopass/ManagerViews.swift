import AVFoundation
import SwiftUI
import UIKit

struct ManagerAgendaView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.appLanguage) private var lang
    @State private var error = ""
    @State private var day: String?
    @State private var picked: Visit?
    @State private var showStats = false

    private var w: Words { Words(lang: lang) }
    private var days: [String] { Array(Set(app.agenda.map(\.date))).sorted() }
    private var shownDay: String? { day.flatMap { days.contains($0) ? $0 : nil } ?? days.first }
    private var visits: [Visit] {
        app.agenda.filter { $0.date == shownDay }.sorted { $0.time < $1.time }
    }

    var body: some View {
        NavigationStack {
            Screen {
                HStack(alignment: .firstTextBaseline) {
                    Text(app.text(.agenda))
                        .textLargeTitle()
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: Theme.Space.s8)
                    Button(w.stats) { showStats = true }
                        .buttonStyle(.plain)
                        .textBodyStrong()
                        .foregroundStyle(Theme.navy)
                        .frame(minHeight: 44)
                }
                .padding(.top, Theme.Space.s16)
                if !error.isEmpty { Note(text: error, bad: true) }
                if app.agenda.isEmpty, error.isEmpty {
                    EmptyState(icon: "calendar", title: app.text(.empty))
                        .padding(.top, Theme.Space.s28)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: Theme.Space.s8) {
                            ForEach(days, id: \.self) { item in
                                Chip(title: "\(dayTitle(item)) · \(app.agenda.filter { $0.date == item }.count)", selected: item == shownDay) {
                                    day = item
                                }
                            }
                        }
                        .padding(.vertical, Theme.Space.s4)
                    }
                    ListGroup {
                        ForEach(Array(visits.enumerated()), id: \.element.id) { index, visit in
                            row(visit, divider: index < visits.count - 1)
                        }
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .refreshable { error = await app.loadAgenda() ?? "" }
            .task { error = await app.loadAgenda() ?? "" }
            .navigationDestination(isPresented: $showStats) { ManagerStatsView() }
            .sheet(item: $picked) { visit in
                VisitActionsSheet(visit: visit)
            }
        }
    }

    private func row(_ visit: Visit, divider: Bool) -> some View {
        Button { picked = visit } label: { rowLabel(visit, divider: divider).contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .accessibilityHint(w.visitActionsHint)
    }

    private func rowLabel(_ visit: Visit, divider: Bool) -> some View {
        HStack(alignment: .center, spacing: Theme.Space.s12) {
            VStack(alignment: .leading, spacing: 2) {
                Text([visit.time, displayPlate(visit.plate)].filter { !$0.isEmpty }.joined(separator: " · "))
                    .textBodyStrong()
                    .foregroundStyle(Theme.ink)
                let detail = [visit.person, visit.service].filter { !$0.isEmpty }.joined(separator: " · ")
                if !detail.isEmpty {
                    Text(detail)
                        .textSecondary()
                        .foregroundStyle(Theme.ink2)
                }
            }
            Spacer(minLength: Theme.Space.s8)
            Tag(text: app.statusText(visit.status), kind: statusKind(visit.status))
        }
        .padding(.horizontal, Theme.Space.s16)
        .padding(.vertical, Theme.Space.s12)
        .frame(minHeight: Theme.Space.row)
        .overlay(alignment: .bottom) {
            if divider {
                Rectangle()
                    .fill(Theme.hairline)
                    .frame(height: 1)
                    .padding(.horizontal, Theme.Space.s16)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func statusKind(_ code: Int) -> Tag.Kind { visitStatusKind(code) }

    private func dayTitle(_ raw: String) -> String {
        let today = ServiceDay.today
        if raw == ServiceDay.string(today) { return w.today }
        if let tomorrow = ServiceDay.calendar.date(byAdding: .day, value: 1, to: today), raw == ServiceDay.string(tomorrow) {
            return w.tomorrow
        }
        return spokenDate(raw, lang: lang)
    }
}

func visitStatusKind(_ code: Int) -> Tag.Kind {
    switch code {
    case 1: return .ok
    case 2, 4: return .bad
    case 3: return .neutral
    case 5: return .accent
    default: return .warn
    }
}

struct ScannerScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.appLanguage) private var lang
    @State private var hit: ScanHit?
    @State private var error = ""
    @State private var notice = ""
    @State private var busy = false
    @State private var approved = false
    @State private var generation = 0

    private var w: Words { Words(lang: lang) }

    var body: some View {
        ZStack {
            if let hit {
                result(hit)
            } else if !error.isEmpty {
                // The camera stays stopped after a failed code, so the same QR is not re-read in a loop.
                failure
            } else {
                Theme.ink.ignoresSafeArea()
                ScannerPreview(denied: app.text(.cameraDenied), settings: app.text(.settings)) { code in
                    Task { await lookup(code) }
                }
                .id(generation)
                .ignoresSafeArea()
                RoundedRectangle(cornerRadius: 24)
                    .stroke(Theme.mint, lineWidth: 3)
                    .frame(width: 230, height: 230)
                    .accessibilityHidden(true)
            }
        }
    }

    private var failure: some View {
        VStack(spacing: Theme.Space.s12) {
            Spacer()
            Image(systemName: "xmark")
                .appFont(size: 40, weight: .semibold)
                .foregroundStyle(Theme.danger)
                .frame(width: 96, height: 96)
                .background(Theme.dangerTint, in: Circle())
                .accessibilityHidden(true)
            Text(w.qrFailed)
                .textHero()
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .padding(.top, Theme.Space.s8)
            Text(error)
                .appFont(.callout)
                .foregroundStyle(Theme.ink2)
                .multilineTextAlignment(.center)
            PrimaryButton(title: app.text(.rescan), action: reset)
                .padding(.top, Theme.Space.s22)
            Spacer()
        }
        .padding(.horizontal, Theme.Space.screen)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
    }

    @ViewBuilder
    private func result(_ hit: ScanHit) -> some View {
        if let company = hit.company {
            CompanyScanResult(
                hit: hit,
                company: company,
                approved: approved,
                busy: busy,
                notice: notice,
                error: error,
                onApprove: { Task { await approve(hit) } },
                onRescan: reset
            )
        } else {
            packageResult(hit)
        }
    }

    private func packageResult(_ hit: ScanHit) -> some View {
        let left = max(0, hit.total - hit.used - (approved ? 1 : 0))
        return ScrollView {
            VStack(spacing: Theme.Space.s16) {
                if !hit.person.isEmpty {
                    Text(hit.person)
                        .textSecondary()
                        .foregroundStyle(Theme.ink2)
                }
                if !hit.plate.isEmpty {
                    PlateView(plate: displayPlate(hit.plate), large: true)
                }
                if hit.unlimited {
                    HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s8) {
                        InfinityMark(color: Theme.ink, size: 44)
                        Text(w.unlimited)
                            .textLargeTitle()
                            .foregroundStyle(Theme.ink)
                    }
                    .padding(.vertical, Theme.Space.s8)
                } else {
                    SegmentedRing(
                        left: left,
                        total: max(hit.total, 1),
                        size: 180,
                        lineWidth: 16,
                        remainingColor: Theme.navy,
                        usedColor: Theme.ringTrack,
                        labelColor: Theme.ink,
                        captionColor: Theme.muted
                    )
                    .padding(.vertical, Theme.Space.s8)
                    Text(approved ? w.washesLeftOf(left, hit.total) : "\(w.washesLeftOf(left, hit.total)) · \(w.afterApproval(max(0, left - 1)))")
                        .textBodyStrong()
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.center)
                }
                // A discount package: the manager sees only what to take from the driver.
                if let toPay = hit.toPay {
                    Text(w.driverPays(toPay))
                        .textHero()
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.center)
                }
                if !notice.isEmpty {
                    Tag(text: notice, kind: .ok)
                }
                if !error.isEmpty { Note(text: error, bad: true) }
                if !approved, hit.unlimited || left > 0 {
                    PrimaryButton(title: app.text(.approve), icon: "checkmark", loading: busy) { Task { await approve(hit) } }
                        .padding(.top, Theme.Space.s8)
                }
                TextButton(title: app.text(.rescan), action: reset)
            }
            .padding(.horizontal, Theme.Space.screen)
            .padding(.top, Theme.Space.s28)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.background)
    }

    private func lookup(_ code: String) async {
        guard hit == nil, !busy else { return }
        busy = true
        defer { busy = false }
        do {
            hit = try await app.readQR(code)
            error = ""
        } catch {
            self.error = app.describe(error)
        }
    }

    private func approve(_ hit: ScanHit) async {
        guard !busy, !approved else { return }
        busy = true
        defer { busy = false }
        do {
            try await app.approve(hit)
            approved = true
            notice = app.text(.approved)
            error = ""
        } catch {
            self.error = app.describe(error)
        }
    }

    private func reset() {
        hit = nil
        approved = false
        notice = ""
        error = ""
        generation += 1
    }
}

struct ScannerPreview: UIViewControllerRepresentable {
    let denied: String
    let settings: String
    let onCode: (String) -> Void

    func makeUIViewController(context: Context) -> ScannerController {
        let controller = ScannerController()
        controller.deniedText = denied
        controller.settingsText = settings
        controller.onCode = onCode
        return controller
    }

    func updateUIViewController(_ controller: ScannerController, context: Context) {
        controller.deniedText = denied
        controller.settingsText = settings
        controller.onCode = onCode
    }
}

final class ScannerController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCode: (String) -> Void = { _ in }
    var deniedText = ""
    var settingsText = ""
    private let session = AVCaptureSession()
    private var locked = false
    private let preview = AVCaptureVideoPreviewLayer()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configure()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async { granted ? self.configure() : self.showDenied() }
            }
        default:
            showDenied()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        preview.frame = view.bounds
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        let session = session
        DispatchQueue.global(qos: .userInitiated).async { session.stopRunning() }
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard !locked, let code = metadataObjects.compactMap({ $0 as? AVMetadataMachineReadableCodeObject }).first?.stringValue, !code.isEmpty else { return }
        locked = true
        let session = session
        DispatchQueue.global(qos: .userInitiated).async { session.stopRunning() }
        onCode(code)
    }

    private func configure() {
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            showDenied()
            return
        }
        session.addInput(input)
        let output = AVCaptureMetadataOutput()
        guard session.canAddOutput(output) else { return }
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: .main)
        output.metadataObjectTypes = [.qr]
        preview.session = session
        preview.videoGravity = .resizeAspectFill
        preview.frame = view.bounds
        view.layer.addSublayer(preview)
        let session = session
        DispatchQueue.global(qos: .userInitiated).async { session.startRunning() }
    }

    private func showDenied() {
        let label = UILabel()
        label.text = deniedText
        label.textColor = .white
        label.numberOfLines = 0
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            label.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            label.centerYAnchor.constraint(equalTo: view.centerYAnchor),
        ])
        let button = UIButton(type: .system)
        button.setTitle(settingsText, for: .normal)
        button.addAction(UIAction { _ in
            guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
            UIApplication.shared.open(url)
        }, for: .touchUpInside)
        button.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(button)
        NSLayoutConstraint.activate([
            button.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 16),
            button.centerXAnchor.constraint(equalTo: view.centerXAnchor),
        ])
    }
}

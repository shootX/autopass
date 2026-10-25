import AVFoundation
import SwiftUI
import UIKit

struct ManagerAgendaView: View {
    @Environment(AppModel.self) private var app
    @State private var error = ""

    var body: some View {
        NavigationStack {
            Screen {
                if !error.isEmpty { Note(text: error, bad: true) }
                if app.agenda.isEmpty, error.isEmpty { Note(text: app.text(.empty)) }
                ForEach(app.agenda) { visit in
                    Card {
                        Text("\(dayLabel(visit.date))  \(visit.time)")
                            .appFont(size: 17, weight: .bold)
                        if !visit.person.isEmpty { Text(visit.person) }
                        if !visit.plate.isEmpty { Text(visit.plate).foregroundStyle(Theme.muted) }
                        if !visit.service.isEmpty { Text(visit.service).foregroundStyle(Theme.muted) }
                        Text(app.statusText(visit.status)).foregroundStyle(Theme.navy)
                    }
                }
            }
            .navigationTitle(app.text(.agenda))
            .navigationBarTitleDisplayMode(.inline)
            .refreshable { error = await app.loadAgenda() ?? "" }
            .task { error = await app.loadAgenda() ?? "" }
        }
    }
}

struct ScannerScreen: View {
    @Environment(AppModel.self) private var app
    @State private var hit: ScanHit?
    @State private var error = ""
    @State private var notice = ""
    @State private var busy = false
    @State private var approved = false
    @State private var generation = 0

    var body: some View {
        ZStack {
            Theme.ink.ignoresSafeArea()
            if let hit {
                result(hit)
            } else {
                ScannerPreview(denied: app.text(.cameraDenied), settings: app.text(.settings)) { code in
                    Task { await lookup(code) }
                }
                .id(generation)
                .ignoresSafeArea()
                RoundedRectangle(cornerRadius: 24)
                    .stroke(Theme.mint, lineWidth: 3)
                    .frame(width: 230, height: 230)
                VStack {
                    Spacer()
                    if !error.isEmpty {
                        VStack(spacing: Theme.Space.s12) {
                            Text(error)
                                .appFont(size: 15, weight: .semibold)
                                .foregroundStyle(.white)
                                .multilineTextAlignment(.center)
                            // The camera stays stopped after a failed code, so the same QR is not re-read in a loop.
                            Button(app.text(.rescan)) { reset() }
                                .buttonStyle(.plain)
                                .appFont(.body, weight: .bold)
                                .foregroundStyle(Theme.danger)
                                .padding(.horizontal, Theme.Space.s16)
                                .frame(minHeight: 44)
                                .background(Color.white, in: Capsule())
                        }
                        .padding(Theme.Space.s16)
                        .background(Theme.danger)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .padding(.horizontal, Theme.Space.screen)
                        .padding(.bottom, Theme.Space.tabClearance)
                    }
                }
            }
        }
    }

    private func result(_ hit: ScanHit) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(hit.person.isEmpty ? app.text(.scan) : hit.person)
                .appFont(size: 28, weight: .heavy)
                .foregroundStyle(Theme.ink)
            Text(hit.plate).appFont(size: 20, weight: .bold)
            Text("\(app.text(.remaining)) \(max(0, hit.total - hit.used - (approved ? 1 : 0)))/\(hit.total)")
            if !notice.isEmpty { Note(text: notice) }
            if !error.isEmpty { Note(text: error, bad: true) }
            if !approved {
                PrimaryButton(title: app.text(.approve), loading: busy) { Task { await approve(hit) } }
            }
            Button(app.text(.rescan)) { reset() }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.navy)
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.foam)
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

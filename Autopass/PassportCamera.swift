import AVFoundation
import SwiftUI
import UIKit

/// Live camera for the tech passport. Frames are read on the phone a few times a second, only inside the card frame
/// drawn on screen; nothing is recorded, saved or sent.
final class PassportCameraController: UIViewController, AVCaptureVideoDataOutputSampleBufferDelegate, AVCaptureMetadataOutputObjectsDelegate {
    var onScan: (PassportScan) -> Void = { _ in }
    var deniedText = ""
    var settingsText = ""
    /// The card frame in this view's coordinates; set by the SwiftUI overlay.
    var focus: CGRect = .zero {
        didSet { updateRegion() }
    }

    private let session = AVCaptureSession()
    private let preview = AVCaptureVideoPreviewLayer()
    private let queue = DispatchQueue(label: "passport.camera")
    /// Read on the camera queue only.
    private var region: CGRect?
    private var bufferSize: CGSize = .zero
    private var lastRead = Date.distantPast
    private var reading = false
    /// Main thread only.
    private var lastCode = Date.distantPast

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
        updateRegion()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        let session = session
        queue.async { session.stopRunning() }
    }

    private func configure() {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            showDenied()
            return
        }
        session.sessionPreset = .hd1920x1080
        session.addInput(input)
        if (try? device.lockForConfiguration()) != nil {
            if device.isFocusModeSupported(.continuousAutoFocus) { device.focusMode = .continuousAutoFocus }
            // The card is held close: tell autofocus to look near.
            if device.isAutoFocusRangeRestrictionSupported { device.autoFocusRangeRestriction = .near }
            device.unlockForConfiguration()
        }
        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: queue)
        guard session.canAddOutput(output) else { return }
        session.addOutput(output)
        // The system QR reader, alongside Vision: it catches the code on frames where text recognition misses it.
        let codes = AVCaptureMetadataOutput()
        if session.canAddOutput(codes) {
            session.addOutput(codes)
            codes.setMetadataObjectsDelegate(self, queue: .main)
            codes.metadataObjectTypes = [.qr]
        }
        preview.session = session
        preview.videoGravity = .resizeAspectFill
        preview.frame = view.bounds
        view.layer.addSublayer(preview)
        let session = session
        queue.async { session.startRunning() }
    }

    /// The card frame in Vision's coordinates for an upright portrait frame (origin bottom left, 0...1), matching how
    /// the preview fills the screen.
    private func updateRegion() {
        let bounds = view.bounds
        let size = bufferSize
        let focus = focus
        guard bounds.width > 0, size.width > 0, focus.width > 0 else { return }
        // Portrait: the 1920×1080 sensor frame stands up as 1080×1920.
        let image = CGSize(width: min(size.width, size.height), height: max(size.width, size.height))
        let scale = max(bounds.width / image.width, bounds.height / image.height)
        let shown = CGSize(width: image.width * scale, height: image.height * scale)
        let origin = CGPoint(x: (bounds.width - shown.width) / 2, y: (bounds.height - shown.height) / 2)
        let x = (focus.minX - origin.x) / shown.width
        let top = (focus.minY - origin.y) / shown.height
        let rect = CGRect(x: x, y: 1 - top - focus.height / shown.height, width: focus.width / shown.width, height: focus.height / shown.height)
            .intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
        queue.async { self.region = rect.isNull ? nil : rect }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let frame = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        if bufferSize == .zero {
            bufferSize = CGSize(width: CVPixelBufferGetWidth(frame), height: CVPixelBufferGetHeight(frame))
            DispatchQueue.main.async { self.updateRegion() }
        }
        // About three reads a second is enough and keeps the phone cool.
        guard !reading, Date().timeIntervalSince(lastRead) > 0.3 else { return }
        reading = true
        lastRead = Date()
        let scan = try? PassportReader.read(frame: frame, orientation: .right, region: region)
        reading = false
        guard let scan, !scan.isEmpty else { return }
        DispatchQueue.main.async { self.onScan(scan) }
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        let codes = metadataObjects.compactMap { ($0 as? AVMetadataMachineReadableCodeObject)?.stringValue }
        // The reader fires on every frame; a few times a second is plenty.
        guard !codes.isEmpty, Date().timeIntervalSince(lastCode) > 0.4 else { return }
        lastCode = Date()
        let scan = PassportParser.parse(rows: [], codes: codes)
        if !scan.isEmpty { onScan(scan) }
    }

    private func showDenied() {
        let label = UILabel()
        label.text = deniedText
        label.textColor = .white
        label.numberOfLines = 0
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)
        let button = UIButton(type: .system)
        button.setTitle(settingsText, for: .normal)
        button.addAction(UIAction { _ in
            guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
            UIApplication.shared.open(url)
        }, for: .touchUpInside)
        button.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(button)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            label.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            label.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            button.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 16),
            button.centerXAnchor.constraint(equalTo: view.centerXAnchor),
        ])
    }
}

struct PassportCameraPreview: UIViewControllerRepresentable {
    let focus: CGRect
    let denied: String
    let settings: String
    let onScan: (PassportScan) -> Void

    func makeUIViewController(context: Context) -> PassportCameraController {
        let controller = PassportCameraController()
        updateUIViewController(controller, context: context)
        return controller
    }

    func updateUIViewController(_ controller: PassportCameraController, context: Context) {
        controller.deniedText = denied
        controller.settingsText = settings
        controller.onScan = onScan
        if controller.focus != focus { controller.focus = focus }
    }
}

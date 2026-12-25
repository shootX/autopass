import Lottie
import SwiftUI
import UIKit

struct SplashView: UIViewRepresentable {
    var onFinished: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onFinished: onFinished)
    }

    func makeUIView(context: Context) -> SplashHost {
        let host = SplashHost()
        host.onFinished = { context.coordinator.finish() }
        return host
    }

    func updateUIView(_ uiView: SplashHost, context: Context) {
        context.coordinator.onFinished = onFinished
        uiView.onFinished = { context.coordinator.finish() }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: SplashHost, context: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions()
    }

    final class Coordinator {
        var onFinished: () -> Void
        private var didFinish = false

        init(onFinished: @escaping () -> Void) {
            self.onFinished = onFinished
        }

        func finish() {
            guard !didFinish else { return }
            didFinish = true
            onFinished()
        }
    }
}

final class SplashHost: UIView {
    var onFinished: () -> Void = {}

    private let animationView = LottieAnimationView(name: "splash")
    private var started = false

    static let background = UIColor(red: 0x13 / 255, green: 0x3A / 255, blue: 0x6B / 255, alpha: 1)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = Self.background
        isOpaque = true
        isAccessibilityElement = true
        accessibilityLabel = "autopass"

        animationView.backgroundColor = Self.background
        animationView.contentMode = .scaleAspectFill
        animationView.loopMode = .playOnce
        animationView.clipsToBounds = true
        animationView.translatesAutoresizingMaskIntoConstraints = false
        animationView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        animationView.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        animationView.setContentHuggingPriority(.defaultLow, for: .horizontal)
        animationView.setContentHuggingPriority(.defaultLow, for: .vertical)
        addSubview(animationView)
        NSLayoutConstraint.activate([
            animationView.leadingAnchor.constraint(equalTo: leadingAnchor),
            animationView.trailingAnchor.constraint(equalTo: trailingAnchor),
            animationView.topAnchor.constraint(equalTo: topAnchor),
            animationView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: UIView.noIntrinsicMetric)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else { return }
        startIfNeeded()
    }

    private func startIfNeeded() {
        guard !started else { return }
        started = true
        if animationView.animation == nil || UIAccessibility.isReduceMotionEnabled {
            animationView.currentProgress = 1
            DispatchQueue.main.async { [weak self] in
                self?.onFinished()
            }
            return
        }
        animationView.play(completion: { [weak self] _ in
            DispatchQueue.main.async {
                self?.onFinished()
            }
        })
    }
}

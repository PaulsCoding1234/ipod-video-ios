// SPDX-License-Identifier: GPL-2.0-or-later
import SwiftUI

/// Shows the emulated 320 x 240 display.
struct IPodScreen: UIViewRepresentable {
    @Binding var started: Bool

    func makeUIView(context: Context) -> ScreenView {
        let view = ScreenView()
        view.onStart = { started = true }
        return view
    }

    func updateUIView(_ view: ScreenView, context: Context) {}
}

final class ScreenView: UIView {
    var onStart: (() -> Void)?
    private var link: CADisplayLink?
    private var serial: UInt32 = 0
    private let created = Date()
    private var pixels = [UInt32](repeating: 0, count: 320 * 240)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        layer.contentsGravity = .resize
        isAccessibilityElement = true
        accessibilityLabel = "iPod screen"
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        link?.invalidate()
        link = nil
        guard window != nil else { return }
        link = CADisplayLink(target: self, selector: #selector(tick))
        link?.add(to: .main, forMode: .common)
    }

    @objc private func tick() {
        guard ipodcore_copy_frame(&pixels, &serial) else { return }
        let data = pixels.withUnsafeBytes { Data($0) }
        guard let provider = CGDataProvider(data: data as CFData) else { return }
        layer.contents = CGImage(
            width: 320, height: 240, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: 320 * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: [.byteOrder32Little,
                         CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue)],
            provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        // The screen stays black until the firmware draws.
        if let onStart, pixels.contains(where: { $0 & 0xffffff != 0 }) {
            self.onStart = nil
            fputs(String(format: "iPod screen on after %.1f s\n", Date().timeIntervalSince(created)), stderr)
            onStart()
        }
    }
}

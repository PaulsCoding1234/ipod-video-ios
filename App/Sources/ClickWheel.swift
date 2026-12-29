// SPDX-License-Identifier: GPL-2.0-or-later
import SwiftUI

struct ClickWheel: UIViewRepresentable {
    func makeUIView(context: Context) -> WheelView { WheelView() }
    func updateUIView(_ view: WheelView, context: Context) {}
}

/// Sliding a finger around the ring turns the wheel. Tapping the ring presses
/// the button there, holding it keeps the button down.
final class WheelView: UIView {
    private enum Mode { case idle, center, undecided, scrolling, holding(UInt32) }

    private static let positions = 96
    private var mode = Mode.idle
    private var startPosition = 0
    private var lastPosition = 0
    private var holdTimer: Timer?
    private let haptics = UISelectionFeedbackGenerator()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        contentMode = .redraw
        isAccessibilityElement = false
        accessibilityElements = [
            element("Menu", IPODCORE_MENU), element("Next", IPODCORE_NEXT),
            element("Play/Pause", IPODCORE_PLAY), element("Previous", IPODCORE_PREV),
            element("Select", IPODCORE_SELECT),
        ]
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    private var radius: CGFloat { min(bounds.width, bounds.height) / 2 }
    private var middle: CGPoint { CGPoint(x: bounds.midX, y: bounds.midY) }
    private var innerRadius: CGFloat { radius * 0.36 }

    // MARK: Touch

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard case .idle = mode, let point = touches.first?.location(in: self) else { return }
        let distance = hypot(point.x - middle.x, point.y - middle.y)
        if distance <= innerRadius {
            mode = .center
            ipodcore_button(IPODCORE_SELECT.rawValue, true)
            haptics.selectionChanged()
        } else if distance <= radius * 1.08 {
            mode = .undecided
            startPosition = position(of: point)
            lastPosition = startPosition
            ipodcore_wheel(UInt32(startPosition), true)
            holdTimer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { [weak self] _ in
                guard let self, case .undecided = self.mode else { return }
                let button = self.button(at: self.startPosition)
                self.mode = .holding(button)
                ipodcore_button(button, true)
                self.haptics.selectionChanged()
            }
        }
        setNeedsDisplay()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let point = touches.first?.location(in: self) else { return }
        let now = position(of: point)
        switch mode {
        case .undecided:
            guard abs(delta(from: startPosition, to: now)) >= 3 else { return }
            holdTimer?.invalidate()
            mode = .scrolling
            fallthrough
        case .scrolling:
            guard now != lastPosition else { return }
            if now / 4 != lastPosition / 4 { haptics.selectionChanged() }
            lastPosition = now
            ipodcore_wheel(UInt32(now), true)
        default:
            break
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { finish(tap: true) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { finish(tap: false) }

    private func finish(tap: Bool) {
        holdTimer?.invalidate()
        switch mode {
        case .center: ipodcore_button(IPODCORE_SELECT.rawValue, false)
        case .holding(let button): ipodcore_button(button, false)
        case .undecided where tap: press(button(at: startPosition))
        default: break
        }
        ipodcore_wheel(UInt32(lastPosition), false)
        mode = .idle
        setNeedsDisplay()
    }

    private func press(_ button: UInt32) {
        haptics.selectionChanged()
        ipodcore_button(button, true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { ipodcore_button(button, false) }
    }

    /// 0 at the top, increasing clockwise.
    private func position(of point: CGPoint) -> Int {
        var angle = atan2(point.x - middle.x, middle.y - point.y)
        if angle < 0 { angle += 2 * .pi }
        return Int(angle / (2 * .pi) * CGFloat(Self.positions)) % Self.positions
    }

    private func delta(from a: Int, to b: Int) -> Int {
        let d = (b - a + Self.positions) % Self.positions
        return d > Self.positions / 2 ? d - Self.positions : d
    }

    private func button(at position: Int) -> UInt32 {
        [IPODCORE_MENU, IPODCORE_NEXT, IPODCORE_PLAY, IPODCORE_PREV][((position + 12) / 24) % 4].rawValue
    }

    // MARK: Drawing

    override func draw(_ rect: CGRect) {
        UIColor(white: 1, alpha: 1).setFill()
        UIBezierPath(arcCenter: middle, radius: radius - 1, startAngle: 0, endAngle: 2 * .pi, clockwise: true).fill()
        var pressed = false
        if case .center = mode { pressed = true }
        UIColor(white: pressed ? 0.8 : 0.93, alpha: 1).setFill()
        UIBezierPath(arcCenter: middle, radius: innerRadius, startAngle: 0, endAngle: 2 * .pi, clockwise: true).fill()

        let color = UIColor(white: 0.55, alpha: 1)
        let ring = (radius + innerRadius) / 2 + radius * 0.08
        let font = UIFont.systemFont(ofSize: radius * 0.115, weight: .bold)
        let menu = NSAttributedString(string: "MENU", attributes: [.font: font, .foregroundColor: color])
        let size = menu.size()
        menu.draw(at: CGPoint(x: middle.x - size.width / 2, y: middle.y - ring - size.height / 2))
        symbol("forward.end.alt.fill", CGPoint(x: middle.x + ring, y: middle.y), color)
        symbol("backward.end.alt.fill", CGPoint(x: middle.x - ring, y: middle.y), color)
        symbol("playpause.fill", CGPoint(x: middle.x, y: middle.y + ring), color)
    }

    private func symbol(_ name: String, _ center: CGPoint, _ color: UIColor) {
        let config = UIImage.SymbolConfiguration(pointSize: radius * 0.12, weight: .bold)
        guard let image = UIImage(systemName: name, withConfiguration: config)?.withTintColor(color) else { return }
        image.draw(at: CGPoint(x: center.x - image.size.width / 2, y: center.y - image.size.height / 2))
    }

    // MARK: VoiceOver

    private final class ButtonElement: UIAccessibilityElement {
        var action: (() -> Void)?
        var frameProvider: (() -> CGRect)?
        override func accessibilityActivate() -> Bool { action?(); return true }
        override var accessibilityFrameInContainerSpace: CGRect {
            get { frameProvider?() ?? .zero }
            set {}
        }
    }

    private func element(_ label: String, _ button: ipodcore_button_t) -> UIAccessibilityElement {
        let element = ButtonElement(accessibilityContainer: self)
        element.accessibilityLabel = label
        element.accessibilityTraits = .button
        element.action = { [weak self] in self?.press(button.rawValue) }
        element.frameProvider = { [weak self] in
            guard let self else { return .zero }
            let ring = (self.radius + self.innerRadius) / 2, side = self.innerRadius
            var center = self.middle
            switch button {
            case IPODCORE_MENU: center.y -= ring
            case IPODCORE_PLAY: center.y += ring
            case IPODCORE_NEXT: center.x += ring
            case IPODCORE_PREV: center.x -= ring
            default: break
            }
            return CGRect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side)
        }
        return element
    }
}

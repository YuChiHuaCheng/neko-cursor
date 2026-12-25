import AppKit
import CatCursorCore

/// Independent zero-lag floating dot panel pinned directly to the real macOS pointer hotspot,
/// matching the `#dot` target on catcursor.space (or a glowing red laser dot).
@MainActor
public final class PointerDotWindow {
    private let panel: NSPanel
    private let dotView: PointerDotView
    private let windowSize: CGFloat = 46
    private var isVisible = false

    public init() {
        let frame = NSRect(x: 0, y: 0, width: windowSize, height: windowSize)
        panel = NSPanel(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isFloatingPanel = true
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.cursorWindow)) - 1)
        panel.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]

        dotView = PointerDotView(frame: NSRect(origin: .zero, size: frame.size))
        dotView.wantsLayer = true
        dotView.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentView = dotView
    }

    public func hide() {
        if isVisible {
            panel.orderOut(nil)
            isVisible = false
        }
    }

    public func update(pointerScreenPos: CGPoint, style: PointerDotStyle, enabled: Bool) {
        guard enabled, style != .off else {
            hide()
            return
        }

        let origin = CGPoint(
            x: round(pointerScreenPos.x - windowSize * 0.5),
            y: round(pointerScreenPos.y - windowSize * 0.5)
        )
        if panel.frame.origin != origin {
            panel.setFrameOrigin(origin)
        }

        if dotView.style != style {
            dotView.style = style
            dotView.needsDisplay = true
        }

        if !isVisible {
            panel.orderFrontRegardless()
            isVisible = true
        }
    }
}

private final class PointerDotView: NSView {
    var style: PointerDotStyle = .classic

    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clear(bounds)

        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        switch style {
        case .off:
            return

        case .classic:
            // Classic catcursor.space dot: crisp #050505 circle with bright white rim + subtle drop shadow
            ctx.saveGState()
            let r: CGFloat = 5.4
            let shadowRect = CGRect(x: center.x - r - 2.4, y: center.y - r - 3.2, width: (r + 2.4) * 2, height: (r + 2.4) * 2)
            ctx.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.14))
            ctx.fillEllipse(in: shadowRect)

            let dotRect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
            ctx.setFillColor(CGColor(srgbRed: 0.02, green: 0.02, blue: 0.02, alpha: 0.98))
            ctx.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.98))
            ctx.setLineWidth(2.6)
            ctx.fillEllipse(in: dotRect)
            ctx.strokeEllipse(in: dotRect)
            ctx.restoreGState()

        case .yarn:
            // Tactile miniature wound yarn ball cursor centered cleanly on the exact click hotspot!
            ctx.saveGState()
            let r: CGFloat = 7.4
            let ballRect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)

            // 1. Soft ambient drop shadow
            let shadowRect = CGRect(x: center.x - r - 1.4, y: center.y - r - 2.6, width: (r + 1.4) * 2, height: (r + 1.4) * 2)
            ctx.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.16))
            ctx.fillEllipse(in: shadowRect)

            // 2. Cute delicate wavy yarn tail trailing gently down-right (with crisp white halo)
            let tail = CGMutablePath()
            tail.move(to: CGPoint(x: center.x + r * 0.55, y: center.y - r * 0.45))
            tail.addCurve(
                to: CGPoint(x: center.x + r + 7.2, y: center.y - r - 2.2),
                control1: CGPoint(x: center.x + r + 2.0, y: center.y - r - 4.4),
                control2: CGPoint(x: center.x + r + 4.4, y: center.y - r + 1.8)
            )
            ctx.setLineCap(.round)
            ctx.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.96))
            ctx.setLineWidth(3.8)
            ctx.addPath(tail)
            ctx.strokePath()

            ctx.setStrokeColor(CGColor(srgbRed: 0.88, green: 0.62, blue: 0.14, alpha: 1.0))
            ctx.setLineWidth(1.9)
            ctx.addPath(tail)
            ctx.strokePath()

            // 3. Crisp white outer sticker rim so yarn ball stays sharp on both dark and light windows
            let rimRect = ballRect.insetBy(dx: -1.4, dy: -1.4)
            ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.98))
            ctx.fillEllipse(in: rimRect)

            // 4. Clipped yarn sphere with warm golden gradient + crisscrossed wound wool strand texture!
            ctx.saveGState()
            ctx.addEllipse(in: ballRect)
            ctx.clip()

            let cs = CGColorSpaceCreateDeviceRGB()
            let sphereColors: [CGColor] = [
                CGColor(srgbRed: 0.99, green: 0.89, blue: 0.48, alpha: 1.0),
                CGColor(srgbRed: 0.92, green: 0.70, blue: 0.21, alpha: 1.0),
                CGColor(srgbRed: 0.74, green: 0.48, blue: 0.08, alpha: 1.0)
            ]
            if let grad = CGGradient(colorsSpace: cs, colors: sphereColors as CFArray, locations: [0.0, 0.58, 1.0]) {
                ctx.drawRadialGradient(
                    grad,
                    startCenter: CGPoint(x: center.x - r * 0.30, y: center.y + r * 0.32),
                    startRadius: 0.5,
                    endCenter: center,
                    endRadius: r * 1.15,
                    options: [.drawsAfterEndLocation]
                )
            }

            // Diagonal wound wool thread grooves (group A: +34 deg)
            ctx.saveGState()
            ctx.translateBy(x: center.x, y: center.y)
            ctx.rotate(by: 0.58)
            ctx.setStrokeColor(CGColor(srgbRed: 0.58, green: 0.35, blue: 0.04, alpha: 0.78))
            ctx.setLineWidth(1.15)
            for dy in [-3.4, 0.0, 3.4] as [CGFloat] {
                ctx.strokeEllipse(in: CGRect(x: -r * 1.15, y: dy - 2.3, width: r * 2.3, height: 4.6))
            }
            ctx.restoreGState()

            // Opposite wound wool thread grooves (group B: -38 deg)
            ctx.saveGState()
            ctx.translateBy(x: center.x, y: center.y)
            ctx.rotate(by: -0.66)
            ctx.setStrokeColor(CGColor(srgbRed: 0.66, green: 0.41, blue: 0.05, alpha: 0.70))
            ctx.setLineWidth(1.1)
            for dy in [-2.6, 2.2] as [CGFloat] {
                ctx.strokeEllipse(in: CGRect(x: -r * 1.15, y: dy - 2.5, width: r * 2.3, height: 5.0))
            }
            // Silky warm highlight strand catching top-left light
            ctx.setStrokeColor(CGColor(srgbRed: 1.0, green: 0.96, blue: 0.76, alpha: 0.85))
            ctx.setLineWidth(1.0)
            ctx.strokeEllipse(in: CGRect(x: -r * 0.95, y: 0.6, width: r * 1.9, height: 3.6))
            ctx.restoreGState()

            ctx.restoreGState()

            // Subtle warm border & tiny precision center glint
            ctx.setStrokeColor(CGColor(srgbRed: 0.68, green: 0.43, blue: 0.06, alpha: 0.65))
            ctx.setLineWidth(0.7)
            ctx.strokeEllipse(in: ballRect)

            let coreR: CGFloat = 1.15
            ctx.setFillColor(CGColor(srgbRed: 1.0, green: 0.98, blue: 0.90, alpha: 0.92))
            ctx.fillEllipse(in: CGRect(x: center.x - coreR, y: center.y - coreR, width: coreR * 2, height: coreR * 2))
            ctx.restoreGState()

        case .laser:
            // Playful glowing red laser pointer dot!
            ctx.saveGState()
            let cs = CGColorSpaceCreateDeviceRGB()
            let haloColors: [CGColor] = [
                CGColor(srgbRed: 0.98, green: 0.22, blue: 0.22, alpha: 0.52),
                CGColor(srgbRed: 0.98, green: 0.22, blue: 0.22, alpha: 0.0)
            ]
            if let grad = CGGradient(colorsSpace: cs, colors: haloColors as CFArray, locations: [0.0, 1.0]) {
                ctx.drawRadialGradient(
                    grad,
                    startCenter: center,
                    startRadius: 2.0,
                    endCenter: center,
                    endRadius: 14.5,
                    options: []
                )
            }
            let r: CGFloat = 5.0
            let dotRect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
            ctx.setFillColor(CGColor(srgbRed: 0.96, green: 0.19, blue: 0.22, alpha: 1.0))
            ctx.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.95))
            ctx.setLineWidth(2.0)
            ctx.fillEllipse(in: dotRect)
            ctx.strokeEllipse(in: dotRect)

            // Tiny bright specular core
            let cr: CGFloat = 1.9
            ctx.setFillColor(CGColor(srgbRed: 1, green: 0.92, blue: 0.92, alpha: 0.95))
            ctx.fillEllipse(in: CGRect(x: center.x - cr, y: center.y - cr, width: cr * 2, height: cr * 2))
            ctx.restoreGState()
        }
    }
}

/// Transparent, click-through floating NSPanel that tracks the cat across all Spaces and displays.
@MainActor
public final class CatOverlayWindow {
    public static let basePixelsPerUnit: Double = 46.0

    private let panel: NSPanel
    private let canvasView: CatOverlayCanvasView
    private var panelSize: CGFloat = 260

    public init() {
        let frame = NSRect(x: 0, y: 0, width: 260, height: 260)
        panel = NSPanel(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isFloatingPanel = true
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.cursorWindow)))
        panel.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]

        canvasView = CatOverlayCanvasView(frame: NSRect(origin: .zero, size: frame.size))
        canvasView.wantsLayer = true
        canvasView.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentView = canvasView
    }

    public func show() {
        panel.orderFrontRegardless()
    }

    public func hide() {
        panel.orderOut(nil)
    }

    public func update(
        snapshot: CatFrameSnapshot,
        settings: AppSettings
    ) {
        let desiredSize = ceil(CGFloat(260.0 * max(0.75, settings.sizeScale)))
        if abs(desiredSize - panelSize) > 1.0 {
            panelSize = desiredSize
            panel.setContentSize(NSSize(width: desiredSize, height: desiredSize))
            canvasView.frame = NSRect(x: 0, y: 0, width: desiredSize, height: desiredSize)
        }

        let origin = CGPoint(
            x: round(snapshot.position.x - panelSize * 0.5),
            y: round(snapshot.position.y - panelSize * 0.5)
        )
        if panel.frame.origin != origin {
            panel.setFrameOrigin(origin)
        }

        canvasView.snapshot = snapshot
        canvasView.coat = settings.coat
        canvasView.customCoat = settings.activeCustomCoat
        canvasView.sizeScale = settings.sizeScale
        canvasView.showBones = settings.showBones
        canvasView.needsDisplay = true
    }
}

/// CoreGraphics view inside `CatOverlayWindow` drawing the cat sticker.
private final class CatOverlayCanvasView: NSView {
    var snapshot: CatFrameSnapshot?
    var coat: CatCoat = .black
    var customCoat: CustomCatProfile? = nil
    var sizeScale: Double = 1.0
    var showBones: Bool = false

    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clear(bounds)

        guard let snapshot else { return }
        let ppu = CatOverlayWindow.basePixelsPerUnit * sizeScale
        CatRenderer.draw(
            in: ctx,
            rect: bounds,
            pose: snapshot.pose,
            yaw: snapshot.yaw,
            pixelsPerUnit: ppu,
            options: CatRenderer.RenderOptions(
                coat: coat,
                customCoat: customCoat,
                showBones: showBones,
                showShadow: true,
                showPlatform: false
            )
        )
    }
}

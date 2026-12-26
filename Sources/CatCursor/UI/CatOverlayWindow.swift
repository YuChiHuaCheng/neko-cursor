import AppKit
import QuartzCore
import IOSurface
import CoreVideo
import simd
import CatCursorCore

/// Zero-copy ring-buffered 8-bit sRGB `IOSurface` surface backing `CALayer.contents` directly.
/// Checks `surface.isInUse` across a 4-slot ring so we NEVER clear or overwrite a buffer while
/// macOS WindowServer is still compositing it (eliminating all flicker/flashing!).
@MainActor
private final class ReusableBitmapSurface {
    private var surfaces: [IOSurface] = []
    private var nextSlot: Int = 0
    private var pixelW: Int = 0
    private var pixelH: Int = 0
    private var scale: CGFloat = 1.0
    private let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

    private func makeSurface(width: Int, height: Int) -> IOSurface? {
        let bytesPerRow = ((width * 4) + 63) & ~63
        let props: [IOSurfacePropertyKey: Any] = [
            .width: width,
            .height: height,
            .bytesPerElement: 4,
            .bytesPerRow: bytesPerRow,
            .allocSize: bytesPerRow * height,
            .pixelFormat: Int(kCVPixelFormatType_32BGRA)
        ]
        guard let surf = IOSurface(properties: props) else { return nil }
        IOSurfaceSetValue(surf, "IOSurfaceColorSpace" as CFString, CGColorSpace.sRGB)
        return surf
    }

    private func acquireIdleSurface(width: Int, height: Int) -> IOSurface? {
        for offset in 0..<surfaces.count {
            let idx = (nextSlot + offset) % surfaces.count
            let candidate = surfaces[idx]
            if !candidate.isInUse {
                nextSlot = (idx + 1) % surfaces.count
                return candidate
            }
        }
        // If WindowServer still holds all existing slots (e.g. heavy display transition), allocate a fresh one up to 6
        if surfaces.count < 6, let extra = makeSurface(width: width, height: height) {
            surfaces.append(extra)
            return extra
        }
        return nil
    }

    func render(
        into layer: CALayer,
        size: CGSize,
        backingScale: CGFloat,
        draw: (CGContext, CGRect) -> Void
    ) {
        let s = max(1.0, backingScale)
        let pw = max(1, Int(ceil(size.width * s)))
        let ph = max(1, Int(ceil(size.height * s)))

        if surfaces.isEmpty || pixelW != pw || pixelH != ph || scale != s {
            surfaces.removeAll(keepingCapacity: true)
            for _ in 0..<4 {
                if let surf = makeSurface(width: pw, height: ph) {
                    surfaces.append(surf)
                }
            }
            pixelW = pw
            pixelH = ph
            scale = s
            nextSlot = 0
            layer.contentsScale = s
            layer.contentsFormat = .RGBA8Uint
        }

        guard let surface = acquireIdleSurface(width: pw, height: ph) else { return }

        surface.lock(options: [], seed: nil)
        let bitmapInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        if let ctx = CGContext(
            data: surface.baseAddress,
            width: pw,
            height: ph,
            bitsPerComponent: 8,
            bytesPerRow: surface.bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) {
            ctx.clear(CGRect(x: 0, y: 0, width: pw, height: ph))
            ctx.scaleBy(x: s, y: s)
            draw(ctx, CGRect(origin: .zero, size: size))
        }
        surface.unlock(options: [], seed: nil)

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.contents = surface
        CATransaction.commit()
    }

    func release() {
        surfaces.removeAll()
        pixelW = 0
        pixelH = 0
    }
}

/// Independent zero-lag floating target panel pinned directly to the real macOS pointer hotspot,
/// supporting classic dot, glowing laser dot, and a 3D physically rolling editorial yarn ball
/// with live trailing string physics & elastic click bounce!
@MainActor
public final class PointerDotWindow {
    private let panel: NSPanel
    private let dotView: NSView
    private let bitmapSurface = ReusableBitmapSurface()
    private let windowSize: CGFloat = 56
    private var isVisible = false
    private var currentStyle: PointerDotStyle = .off
    private var lastSubOffset: CGPoint = .zero

    // Live 3D rolling & trailing yarn physics state
    private var lastPointerPos: CGPoint?
    private var rollMatrix = simd_float3x3(1)
    private var angularVel = SIMD3<Float>(0, 0, 0)
    private var bouncePhase: Double = 0
    private var bounceAmp: Double = 0
    private var holdSquash: Double = 0
    private var wasHeld: Bool = false
    private var tailNodes: [CGPoint] = []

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
        panel.colorSpace = .sRGB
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

        dotView = NSView(frame: NSRect(origin: .zero, size: frame.size))
        dotView.wantsLayer = true
        dotView.layer?.backgroundColor = NSColor.clear.cgColor
        dotView.layer?.contentsFormat = .RGBA8Uint
        panel.contentView = dotView
    }

    public func hide() {
        if isVisible {
            panel.orderOut(nil)
            dotView.layer?.contents = nil
            bitmapSurface.release()
            isVisible = false
        }
    }

    /// Triggers an elastic squash-and-stretch jiggle + spin kick when the cat slaps the yarn ball!
    public func triggerClickBounce(intensity: Double = 1.0) {
        bounceAmp = min(0.28, 0.16 + intensity * 0.10)
        bouncePhase = 0
        // Playful little spin kick when batted by a paw
        angularVel += SIMD3<Float>(Float.random(in: -5.5...5.5), Float.random(in: -6.5...6.5), Float.random(in: -2.0...2.0))
    }

    public func update(pointerScreenPos: CGPoint, style: PointerDotStyle, enabled: Bool, isHeld: Bool = false, dt: Double = 1.0 / 60.0) {
        guard enabled, style != .off else {
            hide()
            return
        }

        let clampedDt = max(0.001, min(0.05, dt))
        let origin = CGPoint(
            x: round(pointerScreenPos.x - windowSize * 0.5),
            y: round(pointerScreenPos.y - windowSize * 0.5)
        )
        if panel.frame.origin != origin {
            panel.setFrameOrigin(origin)
        }

        var needsRedraw = (currentStyle != style) || !isVisible
        currentStyle = style
        var localTail: [CGPoint] = []
        var squash: CGFloat = 0

        if style == .yarn {
            // Release spring-back pop when the cat lifts its paw off the yarn ball!
            if wasHeld && !isHeld {
                triggerClickBounce(intensity: 0.45)
                needsRedraw = true
            }
            wasHeld = isHeld
            let prevHold = holdSquash
            let targetHold: Double = isHeld ? 0.14 : 0.0
            holdSquash += (targetHold - holdSquash) * (1.0 - exp(-18.0 * clampedDt))
            if abs(holdSquash - prevHold) > 0.0005 {
                needsRedraw = true
            }

            let movedOrSpinning = stepYarnPhysics(pointer: pointerScreenPos, isHeld: isHeld, dt: clampedDt)
            if movedOrSpinning || bounceAmp > 0.002 || needsRedraw {
                squash = CGFloat(bounceAmp * sin(bouncePhase * 28.0) - holdSquash)
                let center = CGPoint(x: windowSize * 0.5, y: windowSize * 0.5)
                localTail = tailNodes.map { pt in
                    CGPoint(
                        x: center.x + (pt.x - pointerScreenPos.x),
                        y: center.y + (pt.y - pointerScreenPos.y)
                    )
                }
                needsRedraw = true
            }
        } else {
            wasHeld = isHeld
        }

        if needsRedraw, let layer = dotView.layer {
            let scale = panel.backingScaleFactor
            let size = CGSize(width: windowSize, height: windowSize)
            let mat = rollMatrix
            bitmapSurface.render(into: layer, size: size, backingScale: scale) { ctx, rect in
                PointerDotView.drawPointer(
                    in: ctx,
                    center: CGPoint(x: rect.midX, y: rect.midY),
                    style: style,
                    rollMatrix: mat,
                    bounceSquash: squash,
                    tailPoints: localTail
                )
            }
        }

        if !isVisible {
            panel.orderFrontRegardless()
            isVisible = true
        }
    }

    private func stepYarnPhysics(pointer: CGPoint, isHeld: Bool, dt: Double) -> Bool {
        let ballRadius: Float = 8.4
        var dirty = false

        if let prev = lastPointerPos {
            let dx = Float(pointer.x - prev.x)
            let dy = Float(pointer.y - prev.y)
            let dist = hypot(dx, dy)
            if dist > 0.05 {
                dirty = true
                // Under the cat's paw, the yarn ball slides with light rolling friction (~35% roll)
                let rollFactor: Float = isHeld ? 0.35 : 1.0
                let angle = min(1.2, (dist / ballRadius) * rollFactor)
                let axis = simd_normalize(SIMD3<Float>(-dy, dx, 0.0))
                let deltaRot = Self.rotationMatrix(axis: axis, angle: angle)
                rollMatrix = deltaRot * rollMatrix
                let instOmega = axis * Float(min(22.0, Double(angle) / dt))
                angularVel = angularVel * 0.55 + instOmega * 0.45
            } else {
                // Pin rotation quickly when pressed under a paw; otherwise coast smoothly
                let speed = simd_length(angularVel)
                if !isHeld && speed > 0.08 {
                    dirty = true
                    let axis = angularVel / speed
                    rollMatrix = Self.rotationMatrix(axis: axis, angle: speed * Float(dt)) * rollMatrix
                    angularVel *= Float(exp(-10.5 * dt))
                } else {
                    angularVel = .zero
                }
            }
        } else {
            dirty = true
        }
        lastPointerPos = pointer

        // Elastic squash-and-stretch bounce decay
        if bounceAmp > 0.002 {
            dirty = true
            bouncePhase += dt
            bounceAmp *= exp(-8.5 * dt)
        } else {
            bounceAmp = 0
        }

        // 6-node trailing yarn thread: genuine soft wavy S-curl hugging the bottom edge when still,
        // and flowing smoothly behind the rolling ball when moving!
        let segLen: CGFloat = 2.4
        if tailNodes.isEmpty {
            dirty = true
            let restOffsets: [(CGFloat, CGFloat)] = [
                (4.4, -6.2), (6.6, -7.2), (9.0, -6.4), (10.8, -4.8), (12.6, -5.2), (13.6, -6.8)
            ]
            for (ox, oy) in restOffsets {
                tailNodes.append(CGPoint(x: pointer.x + ox, y: pointer.y + oy))
            }
        } else {
            tailNodes[0] = CGPoint(x: pointer.x + 4.4, y: pointer.y - 6.2)
            let speed = simd_length(angularVel)
            let restOffsets: [(CGFloat, CGFloat)] = [
                (4.4, -6.2), (6.6, -7.2), (9.0, -6.4), (10.8, -4.8), (12.6, -5.2), (13.6, -6.8)
            ]
            for i in 1..<tailNodes.count {
                var cur = tailNodes[i]
                let prev = tailNodes[i - 1]
                if speed < 2.5 {
                    let tx = pointer.x + restOffsets[i].0
                    let ty = pointer.y + restOffsets[i].1
                    if hypot(tx - cur.x, ty - cur.y) > 0.12 {
                        dirty = true
                        cur.x += (tx - cur.x) * CGFloat(min(1.0, dt * 6.0))
                        cur.y += (ty - cur.y) * CGFloat(min(1.0, dt * 6.0))
                        tailNodes[i] = cur
                    }
                } else {
                    dirty = true
                    let vx = cur.x - prev.x
                    let vy = cur.y - prev.y
                    let d = max(0.001, hypot(vx, vy))
                    tailNodes[i] = CGPoint(
                        x: prev.x + (vx / d) * segLen,
                        y: prev.y + (vy / d) * segLen
                    )
                }
            }
            let maxReach: CGFloat = windowSize * 0.42
            for i in 1..<tailNodes.count {
                let rx = tailNodes[i].x - pointer.x
                let ry = tailNodes[i].y - pointer.y
                let rd = hypot(rx, ry)
                if rd > maxReach {
                    tailNodes[i] = CGPoint(
                        x: pointer.x + (rx / rd) * maxReach,
                        y: pointer.y + (ry / rd) * maxReach
                    )
                }
            }
        }
        return dirty
    }

    private static func rotationMatrix(axis: SIMD3<Float>, angle: Float) -> simd_float3x3 {
        let c = cos(angle)
        let s = sin(angle)
        let t = 1 - c
        let x = axis.x, y = axis.y, z = axis.z
        return simd_float3x3(rows: [
            SIMD3<Float>(t*x*x + c,   t*x*y - s*z, t*x*z + s*y),
            SIMD3<Float>(t*x*y + s*z, t*y*y + c,   t*y*z - s*x),
            SIMD3<Float>(t*x*z - s*y, t*y*z + s*x, t*z*z + c)
        ])
    }
}

/// Editorial 3D-rolling yarn ball + classic dot + laser renderer matching CatRenderer's exact visual craft.
public final class PointerDotView: NSView {
    public var style: PointerDotStyle = .yarn
    public var rollMatrix = simd_float3x3(1)
    public var bounceSquash: CGFloat = 0
    public var localTailPoints: [CGPoint] = []

    /// Precomputed 3D great-circle wool wrap rings grouped in 3 woven bundles (tilted planes on the unit sphere).
    private struct YarnWrap {
        let normal: SIMD3<Float>
        let uAxis: SIMD3<Float>
        let vAxis: SIMD3<Float>
        let offset: Float      // parallel strand offset along normal (-0.32..+0.32)
        let width: CGFloat
        let shade: CGFloat     // 0 = warm bright strand, 1 = cozy deep golden-amber strand
    }

    private static let woolWraps: [YarnWrap] = {
        let bundleNormals: [(SIMD3<Float>, CGFloat)] = [
            (simd_normalize(SIMD3<Float>(0.25, 0.92, 0.28)), 0.0),
            (simd_normalize(SIMD3<Float>(0.88, -0.35, 0.32)), 0.45),
            (simd_normalize(SIMD3<Float>(-0.55, -0.45, 0.70)), 0.85)
        ]
        var wraps: [YarnWrap] = []
        for (n, baseShade) in bundleNormals {
            let ref = abs(n.y) < 0.9 ? SIMD3<Float>(0, 1, 0) : SIMD3<Float>(1, 0, 0)
            let u = simd_normalize(simd_cross(ref, n))
            let v = simd_cross(n, u)
            for off in [-0.28, 0.0, 0.28] as [Float] {
                wraps.append(YarnWrap(
                    normal: n,
                    uAxis: u,
                    vAxis: v,
                    offset: off,
                    width: off == 0 ? 1.55 : 1.25,
                    shade: baseShade + (off == 0 ? 0.0 : 0.12)
                ))
            }
        }
        return wraps
    }()

    public override var isOpaque: Bool { false }

    public override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clear(bounds)
        Self.drawPointer(
            in: ctx,
            center: CGPoint(x: bounds.midX, y: bounds.midY),
            style: style,
            rollMatrix: rollMatrix,
            bounceSquash: bounceSquash,
            tailPoints: localTailPoints
        )
    }

    public static func drawPointer(
        in ctx: CGContext,
        center: CGPoint,
        style: PointerDotStyle,
        rollMatrix: simd_float3x3,
        bounceSquash: CGFloat,
        tailPoints: [CGPoint]
    ) {
        switch style {
        case .off:
            return

        case .classic:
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
            drawEditorial3DYarnBall(
                in: ctx,
                center: center,
                radius: 8.2,
                rollMatrix: rollMatrix,
                bounceSquash: bounceSquash,
                tailPoints: tailPoints
            )

        case .laser:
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

            let cr: CGFloat = 1.9
            ctx.setFillColor(CGColor(srgbRed: 1, green: 0.92, blue: 0.92, alpha: 0.95))
            ctx.fillEllipse(in: CGRect(x: center.x - cr, y: center.y - cr, width: cr * 2, height: cr * 2))
            ctx.restoreGState()
        }
    }

    /// Renders a tactile, hand-crafted editorial 3D rolling yarn ball matching CatCursor's exact sticker aesthetic:
    /// - Squashed soft ground shadow
    /// - Live physics-simulated wavy trailing wool thread (with matching #F6F6F3 die-cut sticker halo)
    /// - Crisp #F6F6F3 sticker outline + warm editorial ink contour
    /// - Real 3D rotated spherical wool-wrap curves that visibly roll in 3D as you move the mouse!
    public static func drawEditorial3DYarnBall(
        in ctx: CGContext,
        center: CGPoint,
        radius r: CGFloat,
        rollMatrix: simd_float3x3,
        bounceSquash: CGFloat,
        tailPoints: [CGPoint]
    ) {
        ctx.saveGState()
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        let sx = 1.0 + bounceSquash
        let sy = max(0.74, 1.0 - bounceSquash * 0.85)
        let stickerCol = CGColor(srgbRed: 0.965, green: 0.965, blue: 0.953, alpha: 1.0) // #F6F6F3 matching cat sticker!
        let softEdgeCol = CGColor(srgbRed: 0.66, green: 0.44, blue: 0.08, alpha: 0.42)
        let woolMain = CGColor(srgbRed: 0.914, green: 0.710, blue: 0.227, alpha: 1.0)   // CatTheme.amber #E9B53A

        // 1. Soft squashed ground shadow directly beneath the rolling ball
        let shW = (r + 1.4) * sx
        let shH = (r * 0.46)
        ctx.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.13))
        ctx.fillEllipse(in: CGRect(x: center.x - shW, y: center.y - r - 2.4, width: shW * 2, height: shH * 2))

        // 2. Soft S-curved trailing physics wool thread (matching #F6F6F3 sticker halo + warm wool thread — NO heavy black border!)
        if tailPoints.count >= 3 {
            let threadPath = CGMutablePath()
            threadPath.move(to: tailPoints[0])
            for i in 1..<(tailPoints.count - 1) {
                let mid = CGPoint(
                    x: (tailPoints[i].x + tailPoints[i + 1].x) * 0.5,
                    y: (tailPoints[i].y + tailPoints[i + 1].y) * 0.5
                )
                threadPath.addQuadCurve(to: mid, control: tailPoints[i])
            }
            if let last = tailPoints.last {
                threadPath.addLine(to: last)
            }

            ctx.setStrokeColor(stickerCol)
            ctx.setLineWidth(3.6)
            ctx.addPath(threadPath)
            ctx.strokePath()

            ctx.setStrokeColor(woolMain)
            ctx.setLineWidth(1.45)
            ctx.addPath(threadPath)
            ctx.strokePath()
        }

        // Apply elastic squash-and-stretch around ball center
        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: sx, y: sy)

        let ballRect = CGRect(x: -r, y: -r, width: r * 2, height: r * 2)

        // 3. Matching #F6F6F3 die-cut white sticker rim (identical to CatRenderer!)
        ctx.setFillColor(stickerCol)
        ctx.fillEllipse(in: ballRect.insetBy(dx: -2.3, dy: -2.3))

        // 4. Flat editorial base wool fill (soft warm cream-gold with gentle top-left daylight lift)
        ctx.saveGState()
        ctx.addEllipse(in: ballRect)
        ctx.clip()

        ctx.setFillColor(woolMain)
        ctx.fill(ballRect)

        // Gentle cel-shaded bottom-right shadow crescent
        ctx.setFillColor(CGColor(srgbRed: 0.78, green: 0.54, blue: 0.11, alpha: 0.45))
        ctx.fillEllipse(in: CGRect(x: -r * 0.72, y: -r * 1.24, width: r * 2.1, height: r * 1.85))
        ctx.setFillColor(woolMain)
        ctx.fillEllipse(in: CGRect(x: -r * 1.14, y: -r * 0.76, width: r * 1.96, height: r * 1.94))

        // Soft warm daylight highlight lobe top-left
        ctx.setFillColor(CGColor(srgbRed: 0.99, green: 0.89, blue: 0.54, alpha: 0.62))
        ctx.fillEllipse(in: CGRect(x: -r * 0.76, y: r * 0.08, width: r * 1.02, height: r * 0.80))

        // 5. True 3D projected rolling wool-wrap curves!
        let samples = 28
        for wrap in woolWraps {
            let circleRadius = sqrt(max(0.05, 1.0 - wrap.offset * wrap.offset))
            var frontRun: [CGPoint] = []
            frontRun.reserveCapacity(samples)

            func flushRun() {
                guard frontRun.count >= 2 else {
                    frontRun.removeAll(keepingCapacity: true)
                    return
                }
                let path = CGMutablePath()
                path.move(to: frontRun[0])
                for pt in frontRun.dropFirst() {
                    path.addLine(to: pt)
                }

                // Soft warm terracotta-ochre wool grooves (no muddy black strokes!)
                let grooveAlpha = 0.42 + wrap.shade * 0.22
                ctx.setStrokeColor(CGColor(srgbRed: 0.56, green: 0.34, blue: 0.05, alpha: grooveAlpha))
                ctx.setLineWidth(wrap.width * 0.88)
                ctx.addPath(path)
                ctx.strokePath()

                if wrap.offset == 0 {
                    ctx.saveGState()
                    ctx.translateBy(x: -0.5, y: 0.55)
                    ctx.setStrokeColor(CGColor(srgbRed: 1.0, green: 0.95, blue: 0.76, alpha: 0.52))
                    ctx.setLineWidth(0.75)
                    ctx.addPath(path)
                    ctx.strokePath()
                    ctx.restoreGState()
                }
                frontRun.removeAll(keepingCapacity: true)
            }

            for i in 0...samples {
                let theta = Float(i) / Float(samples) * Float.pi * 2.0
                let localP = wrap.normal * wrap.offset + (wrap.uAxis * cos(theta) + wrap.vAxis * sin(theta)) * circleRadius
                let worldP = rollMatrix * localP
                if worldP.z >= -0.08 {
                    frontRun.append(CGPoint(x: CGFloat(worldP.x) * r, y: CGFloat(worldP.y) * r))
                } else {
                    flushRun()
                }
            }
            flushRun()
        }

        ctx.restoreGState()

        // 6. Whisper-soft warm contour (matches CatRenderer's subtle rim — ZERO heavy black magnifying-glass border!)
        ctx.setStrokeColor(softEdgeCol)
        ctx.setLineWidth(0.75)
        ctx.strokeEllipse(in: ballRect)

        ctx.restoreGState()
    }
}

/// Transparent, click-through floating NSPanel that tracks the cat across all Spaces and displays.
@MainActor
public final class CatOverlayWindow {
    public static let basePixelsPerUnit: Double = 46.0

    private let panel: NSPanel
    private let canvasView: NSView
    private let bitmapSurface = ReusableBitmapSurface()
    private var panelSize: CGFloat = 236

    public init() {
        let frame = NSRect(x: 0, y: 0, width: 236, height: 236)
        panel = NSPanel(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.colorSpace = .sRGB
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

        canvasView = NSView(frame: NSRect(origin: .zero, size: frame.size))
        canvasView.wantsLayer = true
        canvasView.layer?.backgroundColor = NSColor.clear.cgColor
        canvasView.layer?.contentsFormat = .RGBA8Uint
        panel.contentView = canvasView
    }

    public func show() {
        panel.orderFrontRegardless()
    }

    public func hide() {
        panel.orderOut(nil)
        canvasView.layer?.contents = nil
        bitmapSurface.release()
    }

    public func update(
        snapshot: CatFrameSnapshot,
        settings: AppSettings
    ) {
        let desiredSize = ceil(CGFloat(236.0 * max(0.75, settings.sizeScale)))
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

        guard let layer = canvasView.layer else { return }
        let size = CGSize(width: panelSize, height: panelSize)
        let scale = panel.backingScaleFactor
        let ppu = CatOverlayWindow.basePixelsPerUnit * settings.sizeScale
        let opts = CatRenderer.RenderOptions(
            coat: settings.coat,
            customCoat: settings.activeCustomCoat,
            proportion: settings.proportion,
            furLength: settings.furLength,
            showBones: settings.showBones,
            showShadow: true,
            showPlatform: false
        )
        bitmapSurface.render(into: layer, size: size, backingScale: scale) { ctx, rect in
            CatRenderer.draw(
                in: ctx,
                rect: rect,
                pose: snapshot.pose,
                yaw: snapshot.yaw,
                pixelsPerUnit: ppu,
                options: opts
            )
        }
    }
}

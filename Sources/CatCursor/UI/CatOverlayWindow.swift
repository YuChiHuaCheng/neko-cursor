import AppKit
import Darwin
import Metal
import QuartzCore
import IOSurface
import CoreVideo
import simd
import CatCursorCore

/// Sendable wrapper for passing an `IOSurface` produced on the background render queue
/// onto the main thread for atomic `CALayer.contents` presentation.
private struct SendableSurface: @unchecked Sendable {
    let surface: IOSurface
}

/// Zero-copy ring-buffered 8-bit sRGB `IOSurface` surface pool owned exclusively by the
/// serial background render queue. Checks `surface.isInUse` across a 4–8 slot ring so we
/// NEVER clear or overwrite a buffer while macOS WindowServer is still compositing it.
private final class ReusableBitmapSurface: @unchecked Sendable {
    private static let sRGBColorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    private nonisolated(unsafe) static let sRGBPropertyList: CFPropertyList? = sRGBColorSpace.copyPropertyList()

    private var surfaces: [IOSurface] = []
    private var nextSlot: Int = 0
    private var pixelW: Int = 0
    private var pixelH: Int = 0
    private var scale: CGFloat = 1.0

    private func makeSurface(width: Int, height: Int) -> IOSurface? {
        let bytesPerRow = ((width * 4) + 63) & ~63
        let props: [IOSurfacePropertyKey: Int] = [
            .width: width,
            .height: height,
            .bytesPerElement: 4,
            .bytesPerRow: bytesPerRow,
            .allocSize: bytesPerRow * height,
            .pixelFormat: Int(kCVPixelFormatType_32BGRA)
        ]
        guard let surf = IOSurface(properties: props) else { return nil }
        // Pass a valid CGColorSpace property list (NOT the bare CFString name) so QuartzCore's
        // `iosurface_load_attachments` never fails decoding and throws `swift_allocError`!
        if let plist = Self.sRGBPropertyList {
            IOSurfaceSetValue(surf, "IOSurfaceColorSpace" as CFString, plist)
        }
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
        // If WindowServer temporarily holds existing slots (e.g. Stage Manager 3D transition), expand ring up to 8
        if surfaces.count < 8, let extra = makeSurface(width: width, height: height) {
            surfaces.append(extra)
            return extra
        }
        return nil
    }

    func renderSurface(
        size: CGSize,
        backingScale: CGFloat,
        draw: (CGContext, CGRect) -> Void
    ) -> SendableSurface? {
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
        }

        guard let surface = acquireIdleSurface(width: pw, height: ph) else { return nil }

        surface.lock(options: [], seed: nil)
        let bitmapInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        if let ctx = CGContext(
            data: surface.baseAddress,
            width: pw,
            height: ph,
            bitsPerComponent: 8,
            bytesPerRow: surface.bytesPerRow,
            space: Self.sRGBColorSpace,
            bitmapInfo: bitmapInfo
        ) {
            ctx.clear(CGRect(x: 0, y: 0, width: pw, height: ph))
            ctx.scaleBy(x: s, y: s)
            draw(ctx, CGRect(origin: .zero, size: size))
        }
        surface.unlock(options: [], seed: nil)
        return SendableSurface(surface: surface)
    }

    func release() {
        surfaces.removeAll()
        pixelW = 0
        pixelH = 0
    }
}

/// Editorial 3D-rolling yarn ball + classic dot + laser renderer matching CatRenderer's exact visual craft.
public final class PointerDotView: NSView {
    public var style: PointerDotStyle = .yarn
    public var rollMatrix = simd_float3x3(1)
    public var bounceSquash: CGFloat = 0
    public var localTailPoints: [CGPoint] = []

    /// Precomputed 3D great-circle wool wrap rings grouped in 3 woven bundles (tilted planes on the unit sphere).
    private struct YarnWrap: Sendable {
        let normal: SIMD3<Float>
        let uAxis: SIMD3<Float>
        let vAxis: SIMD3<Float>
        let offset: Float      // parallel strand offset along normal (-0.32..+0.32)
        let width: CGFloat
        let shade: CGFloat     // 0 = warm bright strand, 1 = cozy deep golden-amber strand
    }

    private nonisolated static let woolWraps: [YarnWrap] = {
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

    public nonisolated static func drawPointer(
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
    public nonisolated static func drawEditorial3DYarnBall(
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

        // 2. Soft S-curved trailing physics wool thread (matching #F6F6F3 sticker halo + warm wool thread)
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

        // 6. Whisper-soft warm contour
        ctx.setStrokeColor(softEdgeCol)
        ctx.setLineWidth(0.75)
        ctx.strokeEllipse(in: ballRect)

        ctx.restoreGState()
    }
}

/// Present the cat independently of Core Animation's window transactions, which can
/// retain a stale contents image throughout a Stage Manager transition.
@MainActor
private final class CatPresenter {
    // Only nextDrawable runs on the acquisition queue. Geometry and use of the
    // returned drawable stay on the main actor.
    private struct DrawableSource: @unchecked Sendable {
        let layer: CAMetalLayer
        func acquire() -> AcquiredDrawable { AcquiredDrawable(value: layer.nextDrawable()) }
    }
    private struct AcquiredDrawable: @unchecked Sendable {
        let value: CAMetalDrawable?
    }
    private let layer = CAMetalLayer()
    private let commands: MTLCommandQueue
    private let acquisition = DispatchQueue(label: "com.catcursor.drawable", qos: .userInteractive)
    private var waiting = false
    private var latest: SendableSurface?
    private var disabled = false

    init?(parent: CALayer) {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { return nil }
        commands = queue
        layer.device = device
        layer.pixelFormat = .bgra8Unorm
        layer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        layer.framebufferOnly = false
        layer.isOpaque = false
        layer.presentsWithTransaction = false
        layer.actions = ["position": NSNull(), "bounds": NSNull(), "contentsScale": NSNull()]
        parent.addSublayer(layer)
    }

    func reset() {
        latest?.surface.decrementUseCount()
        latest = nil
    }

    func present(_ frame: SendableSurface, in parent: CALayer) {
        guard !disabled else {
            parent.contents = frame.surface
            return
        }
        let size = CGSize(width: frame.surface.width, height: frame.surface.height)
        if layer.frame != parent.bounds || layer.contentsScale != parent.contentsScale || layer.drawableSize != size {
            layer.frame = parent.bounds
            layer.contentsScale = parent.contentsScale
            layer.drawableSize = size
        }
        // The bitmap ring may recycle a surface as soon as its use count reaches zero.
        frame.surface.incrementUseCount()
        reset()
        latest = frame
        guard !waiting else { return }
        waiting = true
        // nextDrawable can block. Keep only the newest frame while waiting, leaving
        // the main thread and the pointer's render queue free to keep updating.
        acquisition.async { [weak self, source = DrawableSource(layer: layer)] in
            let drawable = source.acquire()
            DispatchQueue.main.async {
                self?.submit(drawable.value)
            }
        }
    }

    private func submit(_ drawable: CAMetalDrawable?) {
        waiting = false
        guard let frame = latest else { return }
        latest = nil
        let surface = frame.surface
        guard let drawable else {
            surface.decrementUseCount()
            return
        }
        guard drawable.texture.width == surface.width, drawable.texture.height == surface.height else {
            // A resize or screen change overtook the outstanding drawable request.
            surface.decrementUseCount()
            return
        }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm, width: surface.width, height: surface.height, mipmapped: false
        )
        descriptor.storageMode = .shared
        guard let texture = commands.device.makeTexture(descriptor: descriptor, iosurface: surface, plane: 0),
              let buffer = commands.makeCommandBuffer(), let blit = buffer.makeBlitCommandEncoder() else {
            disabled = true
            layer.superlayer?.contents = surface
            layer.removeFromSuperlayer()
            surface.decrementUseCount()
            return
        }
        blit.copy(from: texture, to: drawable.texture)
        blit.endEncoding()
        buffer.addCompletedHandler { _ in frame.surface.decrementUseCount() }
        buffer.present(drawable)
        buffer.commit()
    }
}

/// A click-through overlay shared across application sets. Position follows the latest
/// input sample even when a previous cat or pointer bitmap is still being drawn.
@MainActor
public final class CatOverlayWindow {
    public static let basePixelsPerUnit: Double = 46.0

    private struct CatDrawSpec: Sendable {
        let pose: CatPose
        let yaw: Double
        let ppu: Double
        let size: CGSize
        let options: CatRenderer.RenderOptions
    }

    private struct DotDrawSpec: Sendable {
        let style: PointerDotStyle
        let size: CGSize
        let rollMatrix: simd_float3x3
        let bounceSquash: CGFloat
        let tailPoints: [CGPoint]
    }

    private struct RenderJob: Sendable {
        let generation: UInt64
        let backingScale: CGFloat
        let catDraw: CatDrawSpec?
        var dotDraw: DotDrawSpec?
    }

    private typealias CursorSeedFn = @convention(c) () -> Int32
    private static let currentCursorSeedFn: CursorSeedFn? = {
        guard let handle = dlopen(nil, RTLD_NOW),
              let sym = dlsym(handle, "CGSCurrentCursorSeed") else {
            return nil
        }
        return unsafeBitCast(sym, to: CursorSeedFn.self)
    }()

    private let panel: NSPanel
    private let rootView: NSView
    private let rootLayer = CALayer()
    private let dotLayer = CALayer()
    private let systemCursorLayer = CALayer()
    private let catLayer = CALayer()
    private let catPresenter: CatPresenter?
    private let dotSize: CGFloat = 56
    private var panelSize: CGFloat = 236
    private var currentScreenFrame: CGRect = .zero
    private var isVisible = false
    private var lastSystemCursorSeed: Int32 = -1
    private var lastSystemCursorRefresh: CFTimeInterval = 0
    private var mirroredCursorSize: CGSize = .zero
    private var mirroredCursorHotSpot: CGPoint = .zero

    // Keep at most one render in flight and one pending job, both scheduled on main.
    // Only the render queue touches the surface pools.
    private var pendingJob: RenderJob?
    private var rendering = false
    private var generation: UInt64 = 0
    private var backingScale: CGFloat = 0
    private let renderQueue = DispatchQueue(label: "com.catcursor.render", qos: .userInteractive)
    private let catSurfaceRing = ReusableBitmapSurface()
    private let dotSurfaceRing = ReusableBitmapSurface()

    // Live 3D rolling & trailing yarn physics state (main-actor, <0.02ms/frame)
    private var currentDotStyle: PointerDotStyle = .off
    private var hasRenderedDotForCurrentStyle: Bool = false
    private var lastPointerPos: CGPoint?
    private var rollMatrix = simd_float3x3(1)
    private var angularVel = SIMD3<Float>(0, 0, 0)
    private var bouncePhase: Double = 0
    private var bounceAmp: Double = 0
    private var holdSquash: Double = 0
    private var wasHeld: Bool = false
    private var tailNodes: [CGPoint] = []

    public init() {
        let initialScreen = NSScreen.main?.frame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        currentScreenFrame = initialScreen
        panel = NSPanel(
            contentRect: initialScreen,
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
        panel.canHide = false
        panel.isExcludedFromWindowsMenu = true
        panel.animationBehavior = .none
        panel.isFloatingPanel = true
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.cursorWindow)))
        panel.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .canJoinAllApplications,
            .stationary,
            .ignoresCycle
        ]

        // Pure Layer-Hosting View (assign `layer` BEFORE `wantsLayer = true`):
        // rootLayer has `contents = nil` (0 bytes full-screen VRAM!), while only `dotLayer` (56×56)
        // and `catLayer` (236×236) hold compact IOSurface rings and move directly on the GPU!
        rootView = NSView(frame: NSRect(origin: .zero, size: initialScreen.size))
        rootLayer.frame = NSRect(origin: .zero, size: initialScreen.size)
        rootLayer.backgroundColor = nil
        rootLayer.isOpaque = false
        rootLayer.contents = nil

        dotLayer.bounds = CGRect(x: 0, y: 0, width: dotSize, height: dotSize)
        dotLayer.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        dotLayer.backgroundColor = nil
        dotLayer.isOpaque = false
        dotLayer.contentsFormat = .RGBA8Uint
        dotLayer.zPosition = 0
        dotLayer.isHidden = true
        rootLayer.addSublayer(dotLayer)

        // Mirrored native macOS cursor layer positioned strictly BELOW `catLayer` (zPosition 0.5 < 1.0)
        // so when "系统箭头：保留" is enabled, the cat naturally walks over and hides the arrow just like the yarn ball!
        systemCursorLayer.anchorPoint = .zero
        systemCursorLayer.backgroundColor = nil
        systemCursorLayer.isOpaque = false
        systemCursorLayer.zPosition = 0.5
        systemCursorLayer.isHidden = true
        rootLayer.addSublayer(systemCursorLayer)

        catLayer.bounds = CGRect(x: 0, y: 0, width: panelSize, height: panelSize)
        catLayer.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        catLayer.backgroundColor = nil
        catLayer.isOpaque = false
        catLayer.contentsFormat = .RGBA8Uint
        catLayer.zPosition = 1
        rootLayer.addSublayer(catLayer)
        catPresenter = CatPresenter(parent: catLayer)

        // Let the run loop batch geometry and bitmap changes without implicit animation
        // or a forced flush of unrelated AppKit transactions.
        for layer in [catLayer, dotLayer, systemCursorLayer] {
            layer.actions = [
                "position": NSNull(), "bounds": NSNull(), "hidden": NSNull(),
                "contents": NSNull(), "contentsScale": NSNull()
            ]
        }
        rootView.layer = rootLayer
        rootView.wantsLayer = true
        panel.contentView = rootView
    }

    private func ensurePanelCovers(_ point: CGPoint) {
        if currentScreenFrame.contains(point) { return }
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) ?? NSScreen.main {
            let f = screen.frame
            if f != currentScreenFrame {
                currentScreenFrame = f
                panel.setFrame(f, display: false)
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                rootView.frame = NSRect(origin: .zero, size: f.size)
                rootLayer.frame = NSRect(origin: .zero, size: f.size)
                CATransaction.commit()
            }
        }
    }

    public func show() {
        isVisible = true
        panel.orderFrontRegardless()
    }

    public func hide() {
        isVisible = false
        hasRenderedDotForCurrentStyle = false
        generation &+= 1
        pendingJob = nil
        panel.orderOut(nil)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        catPresenter?.reset()
        catLayer.contents = nil
        dotLayer.contents = nil
        dotLayer.isHidden = true
        systemCursorLayer.contents = nil
        systemCursorLayer.isHidden = true
        lastSystemCursorSeed = -1
        CATransaction.commit()
        let catRing = catSurfaceRing
        let dotRing = dotSurfaceRing
        renderQueue.async {
            catRing.release()
            dotRing.release()
        }
    }

    /// Triggers an elastic squash-and-stretch jiggle + spin kick when the cat slaps the yarn ball!
    public func triggerClickBounce(intensity: Double = 1.0) {
        bounceAmp = min(0.28, 0.16 + intensity * 0.10)
        bouncePhase = 0
        angularVel += SIMD3<Float>(
            Float.random(in: -5.5...5.5),
            Float.random(in: -6.5...6.5),
            Float.random(in: -2.0...2.0)
        )
    }

    /// Lightweight main-thread frame submission: steps yarn physics, computes layer positions,
    /// and enqueues coalesced off-main-thread rendering for any dirty cat/dot surfaces.
    public func present(
        snapshot: CatFrameSnapshot,
        settings: AppSettings,
        drawCat: Bool,
        pointerScreenPos: CGPoint,
        isHeld: Bool,
        dt: Double,
        editing: Bool = false,
        showSystemCursorUnderCat: Bool = false
    ) {
        if !isVisible {
            show()
        }

        ensurePanelCovers(pointerScreenPos)

        // Keep panelSize strictly even so `anchorPoint = (0.5, 0.5)` at integer `position` stays pixel-crisp
        let rawSize = Int(ceil(236.0 * max(0.75, settings.sizeScale)))
        let desiredCatSize = CGFloat(rawSize + (rawSize & 1))
        var catLocalPos = CGPoint(
            x: round(snapshot.position.x - currentScreenFrame.minX),
            y: round(snapshot.position.y - currentScreenFrame.minY)
        )
        // Keep visual avoidance independent of the actual pointer and hit tests.
        if editing {
            let p = pointerScreenPos
            let bounds = NSScreen.screens.first { $0.frame.contains(p) }?.frame ?? currentScreenFrame
            let gap = 68 * settings.sizeScale
            catLocalPos.x = round(p.x - currentScreenFrame.minX + (p.x + 2 * gap < bounds.maxX ? gap : -gap))
            catLocalPos.y = round(p.y - currentScreenFrame.minY + (p.y + 2 * gap < bounds.maxY ? gap : -gap))
        }
        let dotLocalPos = CGPoint(
            x: round(pointerScreenPos.x - currentScreenFrame.minX),
            y: round(pointerScreenPos.y - currentScreenFrame.minY)
        )

        let dotStyle = settings.pointerDotStyle
        let dotVisible = settings.isEnabled && !editing && dotStyle != .off
        catLayer.opacity = editing ? 0.32 : 1
        let scale = max(1, panel.backingScaleFactor)
        let scaleChanged = scale != backingScale
        backingScale = scale
        let sizeChanged = desiredCatSize != panelSize
        if sizeChanged {
            panelSize = desiredCatSize
            catLayer.bounds = CGRect(x: 0, y: 0, width: panelSize, height: panelSize)
        }
        if catLayer.position != catLocalPos { catLayer.position = catLocalPos }
        if dotLayer.isHidden != !dotVisible {
            dotLayer.isHidden = !dotVisible
            if !dotVisible { dotLayer.contents = nil }
        }
        if dotVisible && dotLayer.position != dotLocalPos { dotLayer.position = dotLocalPos }

        updateMirroredSystemCursor(
            visible: settings.isEnabled && showSystemCursorUnderCat,
            pointerLocalPos: dotLocalPos,
            backingScale: scale,
            scaleChanged: scaleChanged
        )

        var dotDrawSpec: DotDrawSpec?

        if dotVisible {
            let clampedDt = max(0.001, min(0.05, dt))
            var needsDotRedraw = scaleChanged || (currentDotStyle != dotStyle) || !hasRenderedDotForCurrentStyle
            currentDotStyle = dotStyle
            var localTail: [CGPoint] = []
            var squash: CGFloat = 0

            if dotStyle == .yarn {
                if wasHeld && !isHeld {
                    triggerClickBounce(intensity: 0.45)
                    needsDotRedraw = true
                }
                wasHeld = isHeld
                let prevHold = holdSquash
                let targetHold: Double = isHeld ? 0.14 : 0.0
                holdSquash += (targetHold - holdSquash) * (1.0 - exp(-18.0 * clampedDt))
                if abs(holdSquash - prevHold) > 0.0005 {
                    needsDotRedraw = true
                }

                let movedOrSpinning = stepYarnPhysics(pointer: pointerScreenPos, isHeld: isHeld, dt: clampedDt)
                if movedOrSpinning || bounceAmp > 0.002 || needsDotRedraw {
                    squash = CGFloat(bounceAmp * sin(bouncePhase * 28.0) - holdSquash)
                    let center = CGPoint(x: dotSize * 0.5, y: dotSize * 0.5)
                    localTail = tailNodes.map { pt in
                        CGPoint(
                            x: center.x + (pt.x - pointerScreenPos.x),
                            y: center.y + (pt.y - pointerScreenPos.y)
                        )
                    }
                    needsDotRedraw = true
                }
            } else {
                wasHeld = isHeld
            }

            if needsDotRedraw {
                hasRenderedDotForCurrentStyle = true
                dotDrawSpec = DotDrawSpec(
                    style: dotStyle,
                    size: CGSize(width: dotSize, height: dotSize),
                    rollMatrix: rollMatrix,
                    bounceSquash: squash,
                    tailPoints: localTail
                )
            }
        } else {
            currentDotStyle = .off
            hasRenderedDotForCurrentStyle = false
            wasHeld = isHeld
        }

        var catDrawSpec: CatDrawSpec?
        if drawCat || scaleChanged || sizeChanged {
            let ppu = CatOverlayWindow.basePixelsPerUnit * settings.sizeScale
            let opts = CatRenderer.RenderOptions(
                species: settings.species,
                coat: settings.coat,
                frenchieCoat: settings.frenchieCoat,
                customCoat: settings.activeCustomCoat,
                proportion: settings.proportion,
                face: settings.species == .frenchie ? .natural : settings.face,
                furLength: settings.species == .frenchie ? .short : settings.furLength,
                showBones: settings.species == .cat && settings.showBones,
                showShadow: true,
                showPlatform: false
            )
            catDrawSpec = CatDrawSpec(
                pose: snapshot.pose,
                yaw: opts.desktopYaw(for: snapshot),
                ppu: ppu,
                size: CGSize(width: desiredCatSize, height: desiredCatSize),
                options: opts
            )
        }

        if !dotVisible {
            pendingJob?.dotDraw = nil
            if pendingJob?.catDraw == nil { pendingJob = nil }
        }
        guard catDrawSpec != nil || dotDrawSpec != nil else { return }
        pendingJob = RenderJob(
            generation: generation,
            backingScale: scale,
            catDraw: catDrawSpec ?? pendingJob?.catDraw,
            dotDraw: dotDrawSpec ?? pendingJob?.dotDraw
        )
        startPendingRender()
    }

    private func updateMirroredSystemCursor(
        visible: Bool,
        pointerLocalPos: CGPoint,
        backingScale: CGFloat,
        scaleChanged: Bool
    ) {
        guard visible else {
            if !systemCursorLayer.isHidden {
                systemCursorLayer.isHidden = true
            }
            return
        }

        let seed = Self.currentCursorSeedFn?() ?? -1
        let now = CACurrentMediaTime()
        let needsRefresh: Bool
        if systemCursorLayer.contents == nil || scaleChanged {
            needsRefresh = true
        } else if Self.currentCursorSeedFn != nil {
            needsRefresh = (seed != lastSystemCursorSeed)
        } else {
            needsRefresh = (now - lastSystemCursorRefresh >= 0.08)
        }

        if needsRefresh {
            lastSystemCursorSeed = seed
            lastSystemCursorRefresh = now
            if let cur = NSCursor.currentSystem {
                let rawSize = cur.image.size
                if rawSize.width > 0 && rawSize.height > 0 {
                    let uaScale = UserDefaults(suiteName: "com.apple.universalaccess")?.double(forKey: "mouseDriverCursorSize") ?? 1.0
                    let cursorScale = CGFloat(uaScale > 0.1 ? min(max(uaScale, 0.5), 4.0) : 1.0)
                    let displaySize = CGSize(
                        width: rawSize.width * cursorScale,
                        height: rawSize.height * cursorScale
                    )
                    let displayHotSpot = CGPoint(
                        x: cur.hotSpot.x * cursorScale,
                        y: cur.hotSpot.y * cursorScale
                    )
                    var proposedRect = NSRect(origin: .zero, size: displaySize)
                    let pixelScale = backingScale * cursorScale
                    if let cgImage = cur.image.cgImage(
                        forProposedRect: &proposedRect,
                        context: nil,
                        hints: [.ctm: AffineTransform(scale: pixelScale)]
                    ) {
                        mirroredCursorSize = displaySize
                        mirroredCursorHotSpot = displayHotSpot
                        systemCursorLayer.bounds = CGRect(origin: .zero, size: displaySize)
                        systemCursorLayer.contentsScale = backingScale
                        systemCursorLayer.contents = cgImage
                    }
                }
            }
        }

        guard mirroredCursorSize.width > 0, mirroredCursorSize.height > 0, systemCursorLayer.contents != nil else {
            if !systemCursorLayer.isHidden {
                systemCursorLayer.isHidden = true
            }
            return
        }

        // Convert macOS top-left cursor hotSpot into AppKit Y-up bottom-left layer origin
        let origin = CGPoint(
            x: round(pointerLocalPos.x - mirroredCursorHotSpot.x),
            y: round(pointerLocalPos.y - (mirroredCursorSize.height - mirroredCursorHotSpot.y))
        )
        if systemCursorLayer.position != origin {
            systemCursorLayer.position = origin
        }
        if systemCursorLayer.isHidden {
            systemCursorLayer.isHidden = false
        }
    }

    private func startPendingRender() {
        guard !rendering, let job = pendingJob else { return }
        pendingJob = nil
        rendering = true
        renderQueue.async { [weak self] in
            self?.render(job)
        }
    }

    private nonisolated func render(_ job: RenderJob) {
        var renderedCat: SendableSurface?
        var renderedDot: SendableSurface?

        autoreleasepool {
            if let c = job.catDraw {
                renderedCat = catSurfaceRing.renderSurface(size: c.size, backingScale: job.backingScale) { ctx, rect in
                    CatRenderer.draw(
                        in: ctx,
                        rect: rect,
                        pose: c.pose,
                        yaw: c.yaw,
                        pixelsPerUnit: c.ppu,
                        options: c.options
                    )
                }
            }
            if let d = job.dotDraw {
                renderedDot = dotSurfaceRing.renderSurface(size: d.size, backingScale: job.backingScale) { ctx, rect in
                    PointerDotView.drawPointer(
                        in: ctx,
                        center: CGPoint(x: rect.midX, y: rect.midY),
                        style: d.style,
                        rollMatrix: d.rollMatrix,
                        bounceSquash: d.bounceSquash,
                        tailPoints: d.tailPoints
                    )
                }
            }
        }

        DispatchQueue.main.async(qos: .userInteractive) { [weak self, renderedCat, renderedDot] in
            self?.finishRender(job, cat: renderedCat, dot: renderedDot)
        }
    }

    private func finishRender(_ job: RenderJob, cat: SendableSurface?, dot: SendableSurface?) {
        defer {
            rendering = false
            startPendingRender()
        }
        guard isVisible, job.generation == generation, job.backingScale == backingScale else { return }
        // A late render may replace pixels, never the current hotspot, size or visibility.
        if let cat, job.catDraw?.size.width == panelSize {
            catLayer.contentsScale = backingScale
            if let catPresenter {
                catPresenter.present(cat, in: catLayer)
            } else {
                catLayer.contents = cat.surface
            }
        }
        if job.dotDraw?.style == currentDotStyle {
            if let dot {
                dotLayer.contentsScale = backingScale
                dotLayer.contents = dot.surface
            } else {
                // Retry static dots if WindowServer held every surface during the switch.
                hasRenderedDotForCurrentStyle = false
            }
        }
    }

    // MARK: - 3D Rolling Yarn Ball Physics

    private func stepYarnPhysics(pointer: CGPoint, isHeld: Bool, dt: Double) -> Bool {
        let ballRadius: Float = 8.4
        var dirty = false

        if let prev = lastPointerPos {
            let dx = Float(pointer.x - prev.x)
            let dy = Float(pointer.y - prev.y)
            let dist = hypot(dx, dy)
            if dist > 0.05 {
                dirty = true
                let rollFactor: Float = isHeld ? 0.35 : 1.0
                let angle = min(1.2, (dist / ballRadius) * rollFactor)
                let axis = simd_normalize(SIMD3<Float>(-dy, dx, 0.0))
                let deltaRot = Self.rotationMatrix(axis: axis, angle: angle)
                rollMatrix = deltaRot * rollMatrix
                let instOmega = axis * Float(min(22.0, Double(angle) / dt))
                angularVel = angularVel * 0.55 + instOmega * 0.45
            } else {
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

        if bounceAmp > 0.002 {
            dirty = true
            bouncePhase += dt
            bounceAmp *= exp(-8.5 * dt)
        } else {
            bounceAmp = 0
        }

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
            let maxReach: CGFloat = dotSize * 0.42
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

import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import CatCursorCore

/// Supports headless offline rendering flags for build-time app icon export and QA visual verification:
/// - `--export-icon <path.png> [size]`
/// - `--render-qa-sheet <path.png>`
@MainActor
private func handleUtilityFlagsIfPresent() -> Bool {
    let args = CommandLine.arguments
    if let idx = args.firstIndex(of: "--export-icon"), idx + 1 < args.count {
        let outPath = args[idx + 1]
        let size = (idx + 2 < args.count ? Int(args[idx + 2]) : nil) ?? 1024
        exportAppIconPNG(to: outPath, size: size)
        return true
    }
    if let idx = args.firstIndex(of: "--render-qa-sheet"), idx + 1 < args.count {
        exportVisualQASheet(to: args[idx + 1])
        return true
    }
    if let idx = args.firstIndex(of: "--render-frenchie-qa"), idx + 1 < args.count {
        exportFrenchieQASheet(to: args[idx + 1])
        return true
    }
    if let idx = args.firstIndex(of: "--preview-custom"), idx + 2 < args.count {
        let jsonPath = args[idx + 1]
        let outPath = args[idx + 2]
        exportCustomCoatPreviewSheet(jsonPath: jsonPath, to: outPath)
        return true
    }
    if let idx = args.firstIndex(of: "--render-styles"), idx + 2 < args.count {
        let jsonPath = args[idx + 1]
        let outPath = args[idx + 2]
        exportVisualStyleComparisonSheet(jsonPath: jsonPath, to: outPath)
        return true
    }
    if let idx = args.firstIndex(of: "--render-clip-strip"), idx + 2 < args.count {
        let clipName = args[idx + 1]
        let outPath = args[idx + 2]
        if let clip = CatClip(rawValue: clipName) {
            exportClipStrip(clip: clip, to: outPath)
            return true
        }
        fputs("Unknown clip: \(clipName)\n", stderr)
        exit(1)
    }
    if args.contains("--verify-audio") {
        let engine = SoundEngine()
        let loaded = engine.loadedAssetCount
        let expected = SoundEngine.SoundID.allCases.count
        print("Loaded \(loaded)/\(expected) cat audio assets")
        if loaded != expected { exit(1) }
        return true
    }
    return false
}

private func writePNG(image: CGImage, to path: String) {
    let url = URL(fileURLWithPath: path)
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        fputs("Failed to create PNG destination at \(path)\n", stderr)
        exit(1)
    }
    CGImageDestinationAddImage(dest, image, nil)
    if !CGImageDestinationFinalize(dest) {
        fputs("Failed to write PNG at \(path)\n", stderr)
        exit(1)
    }
}

private func exportAppIconPNG(to path: String, size: Int) {
    let cs = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: size * 4,
        space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { exit(1) }

    let s = CGFloat(size)
    let inset = s * 0.08
    let cardRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cardPath = CGPath(roundedRect: cardRect, cornerWidth: s * 0.22, cornerHeight: s * 0.22, transform: nil)

    // Warm light macOS squircle backdrop matching the Cat cursor brand
    ctx.setFillColor(CGColor(srgbRed: 0.94, green: 0.94, blue: 0.925, alpha: 1.0))
    ctx.addPath(cardPath)
    ctx.fillPath()

    ctx.setStrokeColor(CGColor(srgbRed: 0.82, green: 0.82, blue: 0.80, alpha: 1.0))
    ctx.setLineWidth(max(2.0, s * 0.01))
    ctx.addPath(cardPath)
    ctx.strokePath()

    let pose = CatAnimations.evaluate(clip: .sit, progress: 0.1, yaw: -.pi / 4.0)
    CatRenderer.draw(
        in: ctx,
        rect: CGRect(x: -s * 0.045, y: -s * 0.015, width: s, height: s),
        pose: pose,
        yaw: -.pi / 4.0,
        pixelsPerUnit: Double(s) * 0.39,
        options: CatRenderer.RenderOptions(
            coat: .black,
            showBones: false,
            showShadow: true,
            showPlatform: false,
            stickerOutlineScale: 1.12
        )
    )

    guard let cgImg = ctx.makeImage() else { exit(1) }
    writePNG(image: cgImg, to: path)
}

private func exportVisualQASheet(to path: String) {
    let cols = 4
    let rows = 6
    let cell = 240
    let width = cols * cell
    let height = rows * cell
    let cs = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { exit(1) }

    // Warm Cat cursor background
    ctx.setFillColor(CGColor(srgbRed: 0.918, green: 0.918, blue: 0.918, alpha: 1.0))
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))

    enum QAPoseSource {
        case clip(CatClip, Double)
        case drowsySit
        case headTrack(Double)
        case rollStage(angle: Double, curl: Double, landing: Double)
    }

    let perchYaw = CatStateMachine.canonicalRestYaw
    let samples: [(source: QAPoseSource, yaw: Double, coat: CatCoat, bones: Bool, platform: Bool, showDot: Bool)] = [
        // Row 1: Idle, Walk (with platform), Run (with platform), Sit
        (.clip(.idle, 0.15), perchYaw, .black, false, false, true),
        (.clip(.walk, 0.25), perchYaw, .black, false, true, false),
        (.clip(.run, 0.45), perchYaw, .black, false, true, false),
        (.clip(.sit, 0.15), perchYaw, .black, false, false, true),
        // Row 2: Loading, Sleep, Wake stretch, Meow!
        (.clip(.loading, 0.25), perchYaw, .black, false, false, false),
        (.clip(.sleep, 0.35), perchYaw, .black, false, false, true),
        (.clip(.wakeUp, 0.55), perchYaw, .black, false, false, false),
        (.clip(.meow, 0.40), perchYaw, .black, false, false, false),
        // Row 3: Left paw windup & hit, Both paws hit, Purr & turn
        (.clip(.leftPaw, 0.24), perchYaw, .black, false, false, true),
        (.clip(.leftPaw, 0.42), perchYaw, .black, false, false, true),
        (.clip(.bothPaws, 0.42), perchYaw, .black, false, false, true),
        (.clip(.purrAndTurn, 0.35), perchYaw, .black, false, false, false),
        // Row 4: Spin & fall (stars + dizzy eyes), Roll, Stretch, Show bones!
        (.clip(.spinAndFall, 0.72), perchYaw, .black, false, false, false),
        (.clip(.roll, 0.86), perchYaw, .black, false, false, false),
        (.clip(.stretch, 0.20), perchYaw, .black, false, false, true),
        (.clip(.walk, 0.25), perchYaw, .black, true, true, false),
        // Row 5: Orange Tabby showcase (Idle, Meow, Sleep, Drag)
        (.clip(.idle, 0.15), perchYaw, .orange, false, false, true),
        (.clip(.meow, 0.40), perchYaw, .orange, false, false, false),
        (.clip(.sleep, 0.35), perchYaw, .orange, false, false, true),
        (.clip(.drag, 0.25), perchYaw, .orange, false, false, true),
        (.clip(.lick, 0.38), perchYaw, .black, false, false, false),
        (.clip(.wash, 0.50), perchYaw, .black, false, false, false),
        (.clip(.brake, 0.32), perchYaw, .orange, false, false, false),
        (.clip(.peek, 0.65), perchYaw, .orange, false, false, false)
    ]

    for (idx, s) in samples.enumerated() {
        let col = idx % cols
        let row = rows - 1 - (idx / cols)
        let rect = CGRect(x: col * cell, y: row * cell, width: cell, height: cell)
        let card = rect.insetBy(dx: 10, dy: 10)
        ctx.setFillColor(CGColor(srgbRed: 0.965, green: 0.965, blue: 0.953, alpha: 1.0))
        ctx.addPath(CGPath(roundedRect: card, cornerWidth: 20, cornerHeight: 20, transform: nil))
        ctx.fillPath()

        let ppu = 68.0
        var pose: CatPose
        let anchorClip: CatClip
        switch s.source {
        case .clip(let c, let p):
            pose = CatAnimations.evaluate(clip: c, progress: p, yaw: s.yaw)
            anchorClip = c
        case .drowsySit:
            pose = CatAnimations.evaluate(clip: .sit, progress: 0.15, yaw: s.yaw)
            pose.eyes.open = 0.42
            pose.head.pitch += 4.0 * CatPose.deg
            anchorClip = .sit
        case .headTrack(let hYaw):
            pose = CatAnimations.evaluate(clip: .idle, progress: 0.2, yaw: s.yaw)
            pose.head.yaw = hYaw
            pose.head.roll = -hYaw * 0.14
            pose.chest.y -= 2.2
            anchorClip = .idle
        case .rollStage(let angle, let curl, let landing):
            pose = CatAnimations.evaluateRoll(angle: angle, curl: curl, landingBounce: landing)
            anchorClip = .roll
        }

        CatRenderer.draw(
            in: ctx,
            rect: card,
            pose: pose,
            yaw: s.yaw,
            pixelsPerUnit: ppu,
            options: CatRenderer.RenderOptions(
                coat: s.coat,
                showBones: s.bones,
                showShadow: true,
                showPlatform: s.platform,
                platformActiveDirection: s.platform ? 5 : nil
            )
        )

        if s.showDot {
            let offset = CatProjection.screenOffsetFromCenter(
                localPoint: CatProjection.pawContactAnchor(for: anchorClip),
                yaw: s.yaw,
                pixelsPerUnit: ppu
            )
            let pt = CGPoint(x: card.midX + offset.x, y: card.midY + offset.y)
            ctx.saveGState()
            let r: CGFloat = 6.0
            let dot = CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)
            ctx.setFillColor(CGColor(srgbRed: 0.02, green: 0.02, blue: 0.02, alpha: 0.96))
            ctx.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.98))
            ctx.setLineWidth(2.6)
            ctx.fillEllipse(in: dot)
            ctx.strokeEllipse(in: dot)
            ctx.restoreGState()
        }
    }

    guard let cgImg = ctx.makeImage() else { exit(1) }
    writePNG(image: cgImg, to: path)
}

/// Renders a crisp 3x2 6-pose preview sheet of a user's custom JSON cat profile so the companion
/// AI Skill (`cat-cursor-customizer`) can visually verify & fine-tune the cat with the user!
private func exportCustomCoatPreviewSheet(jsonPath: String, to outPath: String) {
    let doc = CustomCoatStore.loadDocument(from: URL(fileURLWithPath: jsonPath))
    guard let profile = doc.activeCustomId.flatMap({ id in doc.profiles.first(where: { $0.id == id }) }) ?? doc.profiles.first else {
        fputs("No valid CustomCatProfile found in \(jsonPath)\n", stderr)
        exit(1)
    }

    let cols = 3
    let rows = 2
    let cell = 280
    let width = cols * cell
    let height = rows * cell
    let cs = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { exit(1) }

    ctx.setFillColor(CGColor(srgbRed: 0.918, green: 0.918, blue: 0.918, alpha: 1.0))
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))

    let perchYaw = CatStateMachine.canonicalRestYaw
    let poses: [(CatClip, Double, Double)] = [
        (.sit, 0.15, perchYaw),
        (.walk, 0.25, -.pi / 3.0),
        (.leftPaw, 0.42, perchYaw),
        (.sleep, 0.35, perchYaw),
        (.stretch, 0.20, perchYaw),
        (.meow, 0.40, perchYaw)
    ]

    for (idx, item) in poses.enumerated() {
        let col = idx % cols
        let row = rows - 1 - (idx / cols)
        let rect = CGRect(x: col * cell, y: row * cell, width: cell, height: cell)
        let card = rect.insetBy(dx: 12, dy: 12)
        ctx.setFillColor(CGColor(srgbRed: 0.965, green: 0.965, blue: 0.953, alpha: 1.0))
        ctx.addPath(CGPath(roundedRect: card, cornerWidth: 22, cornerHeight: 22, transform: nil))
        ctx.fillPath()

        let pose = CatAnimations.evaluate(clip: item.0, progress: item.1, yaw: item.2)
        CatRenderer.draw(
            in: ctx,
            rect: card,
            pose: pose,
            yaw: item.2,
            pixelsPerUnit: 80.0,
            options: CatRenderer.RenderOptions(
                coat: .black,
                customCoat: profile,
                proportion: profile.resolvedProportion ?? .round,
                face: profile.faceShape.flatMap(CatFace.init) ?? .natural,
                furLength: profile.furLength.flatMap(CatFurLength.init) ?? .short,
                showBones: false,
                showShadow: true,
                showPlatform: false
            )
        )
    }

    guard let cgImg = ctx.makeImage() else { exit(1) }
    writePNG(image: cgImg, to: outPath)
}

/// Renders a crisp 2-row × 5-column proportion comparison sheet (pure minimalist subtraction aesthetic!):
/// Row 1: 经典修长比例 (Classic)
/// Row 2: 圆润团子比例 (Round Chubby Kitten)
private func exportVisualStyleComparisonSheet(jsonPath: String, to outPath: String) {
    let doc = CustomCoatStore.loadDocument(from: URL(fileURLWithPath: jsonPath))
    let profile = doc.activeCustomId.flatMap({ id in doc.profiles.first(where: { $0.id == id }) }) ?? doc.profiles.first

    let cols = 5
    let rows = 2
    let cell = 260
    let width = cols * cell
    let height = rows * cell
    let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
        space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { exit(1) }

    ctx.setFillColor(CGColor(srgbRed: 0.935, green: 0.930, blue: 0.916, alpha: 1.0))
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))

    let perchYaw = CatStateMachine.canonicalRestYaw
    let items: [(clip: CatClip, progress: Double, yaw: Double, coat: CatCoat, useCustom: Bool)] = [
        (.sit, 0.15, perchYaw, .black, true),
        (.walk, 0.25, -.pi / 3.0, .black, true),
        (.loaf, 0.15, perchYaw, .black, true),
        (.sit, 0.15, perchYaw, .white, false),
        (.walk, 0.25, -.pi / 3.0, .black, false)
    ]
    let furLengths: [CatFurLength] = [.short, .long]

    for (rIdx, furLen) in furLengths.enumerated() {
        let row = rows - 1 - rIdx
        for (cIdx, item) in items.enumerated() {
            let rect = CGRect(x: cIdx * cell, y: row * cell, width: cell, height: cell)
            let card = rect.insetBy(dx: 11, dy: 11)
            ctx.setFillColor(CGColor(srgbRed: 0.976, green: 0.973, blue: 0.962, alpha: 1.0))
            ctx.addPath(CGPath(roundedRect: card, cornerWidth: 22, cornerHeight: 22, transform: nil))
            ctx.fillPath()

            let pose = CatAnimations.evaluate(clip: item.clip, progress: item.progress, yaw: item.yaw)
            CatRenderer.draw(
                in: ctx,
                rect: card,
                pose: pose,
                yaw: item.yaw,
                pixelsPerUnit: 74.0,
                options: CatRenderer.RenderOptions(
                    coat: item.coat,
                    customCoat: item.useCustom ? profile : nil,
                    proportion: .round,
                    furLength: furLen,
                    showBones: false,
                    showShadow: true,
                    showPlatform: false
                )
            )
        }
    }

    guard let cgImg = ctx.makeImage() else { exit(1) }
    writePNG(image: cgImg, to: outPath)
}

private func exportClipStrip(clip: CatClip, to path: String) {
    let cols = 6
    let rows = 2
    let cell = 220
    let width = cols * cell
    let height = rows * cell
    let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
        space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { exit(1) }

    ctx.setFillColor(CGColor(srgbRed: 0.918, green: 0.918, blue: 0.918, alpha: 1.0))
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))

    // 6 key phases across the full wash cycle (shown on BOTH Round Orange & Classic Black):
    // 1: lick1 (0.18), 2: lick2 (0.31), 3: arc behind ear (0.49), 4: ear comb press (0.53), 5: cheek sweep (0.60), 6: finish/settle (0.92)
    let phases: [Double] = [0.18, 0.31, 0.49, 0.53, 0.60, 0.92]
    let yaw = CatStateMachine.canonicalRestYaw
    for r in 0..<rows {
        let coat: CatCoat = (r == 0) ? .orange : .black
        let prop: CatProportion = (r == 0) ? .round : .classic
        let showBones = false
        for c in 0..<cols {
            let t = phases[c]
            let rowY = (rows - 1 - r) * cell
            let rect = CGRect(x: c * cell, y: rowY, width: cell, height: cell)
            let card = rect.insetBy(dx: 8, dy: 8)
            ctx.setFillColor(CGColor(srgbRed: 0.965, green: 0.965, blue: 0.953, alpha: 1.0))
            ctx.addPath(CGPath(roundedRect: card, cornerWidth: 18, cornerHeight: 18, transform: nil))
            ctx.fillPath()

            let pose = CatAnimations.evaluate(clip: clip, progress: t, yaw: yaw)
            CatRenderer.draw(
                in: ctx,
                rect: card,
                pose: pose,
                yaw: yaw,
                pixelsPerUnit: 72.0,
                options: CatRenderer.RenderOptions(
                    coat: coat,
                    proportion: prop,
                    showBones: showBones,
                    showShadow: true,
                    showPlatform: false
                )
            )
        }
    }
    guard let cgImg = ctx.makeImage() else { exit(1) }
    writePNG(image: cgImg, to: path)
}

/// Compare the same views and actions across every built-in Frenchie coat.
private func exportFrenchieQASheet(to path: String) {
    let samples: [(clip: CatClip, progress: Double, yaw: Double, ppu: Double)] = [
        (.sit, 0, 0, 98), (.sit, 0, .pi / 2, 98), (.sit, 0, .pi, 98),
        (.walk, 0.20, -0.7, 92), (.run, 0.36, .pi / 2, 92),
        (.sleep, 0.35, -0.65, 98), (.meow, 0.4, 0, 82), (.sit, 0, 0, 46)
    ]
    let cols = FrenchieCoat.allCases.count
    let rows = samples.count
    let cell = 260
    let width = cols * cell
    let height = rows * cell
    let cs = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { exit(1) }

    ctx.setFillColor(CGColor(srgbRed: 0.918, green: 0.918, blue: 0.918, alpha: 1.0))
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))

    for idx in 0..<(rows * cols) {
        let col = idx % cols
        let row = rows - 1 - idx / cols
        let s = samples[idx / cols]
        let rect = CGRect(x: col * cell, y: row * cell, width: cell, height: cell)
        let card = rect.insetBy(dx: 10, dy: 10)
        ctx.setFillColor(CGColor(srgbRed: 0.965, green: 0.965, blue: 0.953, alpha: 1.0))
        ctx.addPath(CGPath(roundedRect: card, cornerWidth: 20, cornerHeight: 20, transform: nil))
        ctx.fillPath()

        let pose = CatAnimations.evaluate(clip: s.clip, progress: s.progress, yaw: s.yaw)
        CatRenderer.draw(
            in: ctx,
            rect: card,
            pose: pose,
            yaw: s.yaw,
            pixelsPerUnit: s.ppu,
            options: CatRenderer.RenderOptions(
                species: .frenchie,
                coat: .black,
                frenchieCoat: FrenchieCoat.allCases[col],
                proportion: .round,
                showShadow: true,
                showPlatform: false
            )
        )
    }

    guard let cgImg = ctx.makeImage() else { exit(1) }
    writePNG(image: cgImg, to: path)
}

if !handleUtilityFlagsIfPresent() {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}

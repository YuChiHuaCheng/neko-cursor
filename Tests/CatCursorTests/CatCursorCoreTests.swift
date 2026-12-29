import XCTest
import CoreGraphics
@testable import CatCursorCore

final class CatCursorCoreTests: XCTestCase {

    func testAllClipsEvaluateCleanlyAcrossFullPhase() {
        XCTAssertEqual(CatClip.allCases.count, 22)
        for clip in CatClip.allCases {
            for frame in 0..<clip.frameCount {
                let t = Double(frame) / Double(max(1, clip.frameCount - 1))
                let pose = CatAnimations.evaluate(clip: clip, progress: t)
                let solved = CatRigSolver.solve(pose)
                XCTAssertEqual(solved.tail.count, CatRigSpec.tailN + 1, "Tail should have 13 joints for \(clip)")
                XCTAssertFalse(solved.head.x.isNaN || solved.head.y.isNaN || solved.head.z.isNaN)
                XCTAssertFalse(solved.pelvis.y.isNaN)
                XCTAssertFalse(pose.root.yaw.isNaN)
            }
        }
    }

    func testProjectionProducesFiniteCoordinatesAcross360Degrees() {
        let pose = CatAnimations.evaluate(clip: .walk, progress: 0.25)
        let solved = CatRigSolver.solve(pose)
        for deg in stride(from: -180, through: 180, by: 45) {
            let yaw = Double(deg) * .pi / 180.0
            let proj = CatProjection(center: CGPoint(x: 100, y: 100), pixelsPerUnit: 50, yaw: yaw)
            let pHead = proj.project(solved.head)
            XCTAssertFalse(pHead.point.x.isNaN)
            XCTAssertFalse(pHead.point.y.isNaN)
            XCTAssertGreaterThan(pHead.scale, 0.2)
        }
    }

    func testShortestAngleDeltaWrapsCorrectly() {
        let delta = CatStateMachine.shortestAngleDelta(from: .pi - 0.1, to: -.pi + 0.1)
        XCTAssertEqual(delta, 0.2, accuracy: 1e-6)
        let deltaBack = CatStateMachine.shortestAngleDelta(from: -.pi + 0.1, to: .pi - 0.1)
        XCTAssertEqual(deltaBack, -0.2, accuracy: 1e-6)
    }

    func testWalkAndRunTransitionsWithHysteresis() {
        let sm = CatStateMachine(initialPosition: CGPoint(x: 100, y: 100))
        // Slow slide (~150 pt/s) -> stays Walk
        var lastClip = CatClip.idle
        for i in 1...18 {
            sm.updatePointerTarget(CGPoint(x: 100 + CGFloat(i) * 2.5, y: 100))
            lastClip = sm.tick(dt: 1.0 / 60.0).clip
        }
        XCTAssertEqual(lastClip, .walk)

        // Fast swipe (~720 pt/s) -> promptly switches to Run
        for i in 1...14 {
            sm.updatePointerTarget(CGPoint(x: 145 + CGFloat(i) * 12.0, y: 100))
            lastClip = sm.tick(dt: 1.0 / 60.0).clip
        }
        XCTAssertEqual(lastClip, .run)
    }

    func testLeftDragActivatesDragClipAndReleasesCleanly() {
        let sm = CatStateMachine(initialPosition: CGPoint(x: 200, y: 200))
        sm.handleLeftClick(at: CGPoint(x: 200, y: 200))
        XCTAssertEqual(sm.tick(dt: 1.0 / 60.0).clip, .leftPaw)

        // Move > 6pt while holding left button -> transitions into Drag
        sm.handleLeftDrag(to: CGPoint(x: 180, y: 200))
        let dragSnap = sm.tick(dt: 1.0 / 60.0)
        XCTAssertEqual(dragSnap.clip, .drag)
        XCTAssertTrue(sm.isDragging)

        // Release left button -> cleanly exits Drag
        sm.handleLeftUp()
        let afterUp = sm.tick(dt: 1.0 / 60.0)
        XCTAssertFalse(sm.isDragging)
        XCTAssertNotEqual(afterUp.clip, .drag)
    }

    func testPawHotspotAlignsExactlyWithPointerAcrossAllDirections() {
        let pointer = CGPoint(x: 500, y: 400)
        let ppu = 34.0
        for deg in stride(from: -180, through: 135, by: 45) {
            let yaw = Double(deg) * .pi / 180.0
            for clip in [CatClip.leftPaw, .rightPaw, .bothPaws, .drag] {
                let bodyCenter = CatStateMachine.computeAlignedBodyCenter(
                    pointer: pointer,
                    clip: clip,
                    yaw: yaw,
                    followMode: .onPointer,
                    pixelsPerUnit: ppu
                )
                let projectedPawOffset = CatProjection.screenOffsetFromCenter(
                    localPoint: CatProjection.pawContactAnchor(for: clip),
                    yaw: yaw,
                    pixelsPerUnit: ppu
                )
                let landedPoint = CGPoint(
                    x: bodyCenter.x + projectedPawOffset.x,
                    y: bodyCenter.y + projectedPawOffset.y
                )
                XCTAssertEqual(landedPoint.x, pointer.x, accuracy: 0.01)
                XCTAssertEqual(landedPoint.y, pointer.y, accuracy: 0.01)
            }
        }
    }

    func testClicksEmitSwatsAndSoundCues() {
        let sm = CatStateMachine()
        sm.handleLeftClick()
        let left = sm.tick(dt: 1.0 / 60.0)
        XCTAssertEqual(left.clip, .leftPaw)
        XCTAssertTrue(left.soundCues.contains(where: { if case .pawTap = $0 { return true }; return false }))

        sm.handleRightClick()
        XCTAssertEqual(sm.tick(dt: 1.0 / 60.0).clip, .rightPaw)

        sm.handleMiddleClick()
        XCTAssertEqual(sm.tick(dt: 1.0 / 60.0).clip, .bothPaws)
    }

    func testVolumeChangeTriggersMeowWithPitchScaling() {
        let sm = CatStateMachine()
        sm.handleVolumeChange(volume: 0.9, muted: false)
        let snap = sm.tick(dt: 1.0 / 60.0)
        XCTAssertEqual(snap.clip, .meow)
        guard case .meow(let pitch) = snap.soundCues.first else {
            return XCTFail("Expected meow sound cue")
        }
        XCTAssertGreaterThan(pitch, 1.15)
    }

    func testBidirectionalScrollDrives3DRollAndSettlesUpright() {
        // Mouse wheel stepped notch (non-precise)
        let sm = CatStateMachine()
        sm.handleScroll(deltaX: 0, deltaY: 4.0, isPrecise: false, isMomentum: false)
        let upSnap = sm.tick(dt: 1.0 / 60.0)
        XCTAssertEqual(upSnap.clip, .roll)
        XCTAssertGreaterThan(sm.rollAngularVelocity, 0)
        XCTAssertTrue(upSnap.soundCues.contains(.rollWhoosh))

        // Trackpad precise scrolling couples angle linearly to pixel deltas
        let smTrackpad = CatStateMachine()
        let beforeAnchor = CatProjection.pawContactAnchor(for: .idle)
        let rollAnchor = CatProjection.pawContactAnchor(for: .roll)
        XCTAssertEqual(beforeAnchor, rollAnchor, "Entering Roll must keep anchor stable with zero jump")

        smTrackpad.handleScroll(deltaX: 0, deltaY: 20.0, isPrecise: true, isMomentum: false)
        let angleAfterUp = smTrackpad.rollAngle
        XCTAssertGreaterThan(angleAfterUp, 0.8)

        smTrackpad.handleScroll(deltaX: 0, deltaY: -40.0, isPrecise: true, isMomentum: false)
        // A direction reversal flips the heading while the cat keeps rolling forward.
        XCTAssertEqual(abs(smTrackpad.targetYaw), Double.pi, accuracy: 1e-6)
        XCTAssertEqual(smTrackpad.rollAngle - angleAfterUp, 40 * 0.054, accuracy: 1e-6)

        // After scrolling stops, settles upright and uncurls cleanly back out of roll
        for _ in 0..<180 {
            _ = sm.tick(dt: 1.0 / 60.0)
        }
        XCTAssertNotEqual(sm.currentClip, .roll)
    }

    func testForwardGaitLegsNeverMoonwalkAcrossWalkRunAndDrag() {
        // Mathematical kinematics invariant (+Z is forward):
        // - During swing phase (lifted in air), dz/dt MUST be > 0 (swinging forward!)
        // - During stance phase (planted on ground), dz/dt MUST be < 0 (pushing backward!)
        let eps = 0.01

        // 1. Walk (`clips.js`: duty = 0.62; phases BL=0, FL=0.25, BR=0.5, FR=0.75)
        let walkPaws: [(String, Double, (CatPose) -> CatPose.LegTarget)] = [
            ("BL", 0.00, { $0.legBL }),
            ("FL", 0.25, { $0.legFL }),
            ("BR", 0.50, { $0.legBR }),
            ("FR", 0.75, { $0.legFR })
        ]
        for (name, offset, getter) in walkPaws {
            let swingT = (offset + 0.81).truncatingRemainder(dividingBy: 1.0)
            let pA = getter(CatAnimations.evaluate(clip: .walk, progress: swingT - eps))
            let pB = getter(CatAnimations.evaluate(clip: .walk, progress: swingT + eps))
            XCTAssertGreaterThan(pB.z, pA.z, "Walk \(name) must swing FORWARD (+Z) while lifted")
            XCTAssertGreaterThan(pA.y, 4.0, "Walk \(name) must be lifted during swing phase")

            let stanceT = (offset + 0.31).truncatingRemainder(dividingBy: 1.0)
            let sA = getter(CatAnimations.evaluate(clip: .walk, progress: stanceT - eps))
            let sB = getter(CatAnimations.evaluate(clip: .walk, progress: stanceT + eps))
            XCTAssertLessThan(sB.z, sA.z, "Walk \(name) must push BACKWARD (-Z) while planted on ground")
            XCTAssertEqual(sA.y, 0.0, accuracy: 0.01, "Walk \(name) must stay planted during stance")
        }

        // 2. Run (`clips.js`: duty = 0.27; FL offset = 0.51)
        let runFLSwingT = (0.51 + 0.635).truncatingRemainder(dividingBy: 1.0)
        let runFLSwingA = CatAnimations.evaluate(clip: .run, progress: runFLSwingT - eps).legFL
        let runFLSwingB = CatAnimations.evaluate(clip: .run, progress: runFLSwingT + eps).legFL
        XCTAssertGreaterThan(runFLSwingB.z, runFLSwingA.z, "Run FL must swing FORWARD while lifted")

        let runFLStanceT = (0.51 + 0.135).truncatingRemainder(dividingBy: 1.0)
        let runFLStanceA = CatAnimations.evaluate(clip: .run, progress: runFLStanceT - eps).legFL
        let runFLStanceB = CatAnimations.evaluate(clip: .run, progress: runFLStanceT + eps).legFL
        XCTAssertLessThan(runFLStanceB.z, runFLStanceA.z, "Run FL must pull BACKWARD during stance")

        // 3. Drag: hind leg BL (offset = 0.0) propels backward when planted
        let dragBLSwingA = CatAnimations.evaluate(clip: .drag, progress: 0.81 - eps).legBL
        let dragBLSwingB = CatAnimations.evaluate(clip: .drag, progress: 0.81 + eps).legBL
        XCTAssertGreaterThan(dragBLSwingB.z, dragBLSwingA.z, "Drag BL must swing FORWARD while lifted")

        let dragBLStanceA = CatAnimations.evaluate(clip: .drag, progress: 0.31 - eps).legBL
        let dragBLStanceB = CatAnimations.evaluate(clip: .drag, progress: 0.31 + eps).legBL
        XCTAssertLessThan(dragBLStanceB.z, dragBLStanceA.z, "Drag BL must push BACKWARD while planted")
    }

    func testGentleShakeTriggersPurrAndHardShakeTriggersSpinAndFall() {
        // Gentle shake
        let gentle = CatStateMachine(initialPosition: CGPoint(x: 300, y: 300))
        var triggeredPurr = false
        for step in 0..<24 {
            let offset: CGFloat = (step / 4) % 2 == 0 ? 32 : -32
            gentle.updatePointerTarget(CGPoint(x: 300 + offset, y: 300))
            let snap = gentle.tick(dt: 1.0 / 60.0)
            if snap.clip == .purrAndTurn {
                triggeredPurr = true
                break
            }
        }
        XCTAssertTrue(triggeredPurr, "Gentle back-and-forth shake should trigger Purr and turn")

        // Hard shake
        let hard = CatStateMachine(initialPosition: CGPoint(x: 300, y: 300))
        var triggeredSpin = false
        for step in 0..<24 {
            let offset: CGFloat = (step / 2) % 2 == 0 ? 140 : -140
            hard.updatePointerTarget(CGPoint(x: 300 + offset, y: 300))
            let snap = hard.tick(dt: 1.0 / 60.0)
            if snap.clip == .spinAndFall {
                triggeredSpin = true
                break
            }
        }
        XCTAssertTrue(triggeredSpin, "Vigorous rapid shake should trigger Spin and fall")
    }

    func testIdleProgressionThroughSitDrowsyLieDownSleepDeadzoneAndGentleWakeStretch() {
        let sm = CatStateMachine(initialPosition: CGPoint(x: 200, y: 200))
        var seen: Set<CatClip> = []
        var sawDrowsySit = false

        // Allow for grooming, 7.4 seconds of rest, then 1.5 seconds to lie down.
        for _ in 0..<(13 * 30) {
            let snap = sm.tick(dt: 1.0 / 30.0)
            seen.insert(snap.clip)
            if snap.clip == .loaf && sm.isDrowsySitting && snap.pose.eyes.open <= 0.45 {
                sawDrowsySit = true
            }
        }
        XCTAssertTrue(seen.contains(.sit))
        XCTAssertTrue(sawDrowsySit, "Should enter half-lidded drowsy loaf right before lying down")
        XCTAssertTrue(seen.contains(.lieDown))
        XCTAssertTrue(seen.contains(.sleep))
        XCTAssertEqual(sm.currentClip, .sleep)

        // Tiny 5pt desk bump must NOT wake a sleeping cat!
        sm.updatePointerTarget(CGPoint(x: 205, y: 200))
        for _ in 0..<15 {
            _ = sm.tick(dt: 1.0 / 60.0)
        }
        XCTAssertEqual(sm.currentClip, .sleep, "Sleeping cat should ignore tiny <=8pt pointer micro-jitter")

        // Gentle 16pt nudge-and-stop should wake in place into the full open-eyes + deep stretch wakeUp!
        sm.updatePointerTarget(CGPoint(x: 216, y: 200))
        let wakeSnap = sm.tick(dt: 1.0 / 60.0)
        XCTAssertEqual(wakeSnap.clip, .wakeUp)
        XCTAssertTrue(wakeSnap.soundCues.contains(.wakeStretch))

        // Mid-stretch should keep eyes closed blissfully while staying in wakeUp
        for _ in 0..<50 {
            _ = sm.tick(dt: 1.0 / 60.0)
        }
        XCTAssertEqual(sm.currentClip, .wakeUp)

        // Pulling cursor far away mid-stretch must immediately cancel lazy stretch into chase!
        sm.updatePointerTarget(CGPoint(x: 340, y: 200))
        let chaseSnap = sm.tick(dt: 1.0 / 60.0)
        XCTAssertTrue(chaseSnap.clip == .walk || chaseSnap.clip == .run)
    }

    func testAllFourApproachDirectionsSettleToIdenticalCanonicalPerch() {
        let stopPoint = CGPoint(x: 500, y: 400)
        let starts = [
            CGPoint(x: 320, y: 400), // from left
            CGPoint(x: 680, y: 400), // from right
            CGPoint(x: 500, y: 580), // from top
            CGPoint(x: 500, y: 220)  // from bottom
        ]

        var settledPositions: [CGPoint] = []
        var settledYaws: [Double] = []

        for start in starts {
            let sm = CatStateMachine(initialPosition: start)
            // Move steadily to stopPoint
            for i in 1...18 {
                let t = CGFloat(i) / 18.0
                let pt = CGPoint(x: start.x + (stopPoint.x - start.x) * t, y: start.y + (stopPoint.y - start.y) * t)
                sm.updatePointerTarget(pt)
                _ = sm.tick(dt: 1.0 / 60.0)
            }
            // Wait 2.0 seconds after stopping so dwell + outer-arc walk-around finishes
            for _ in 0..<120 {
                _ = sm.tick(dt: 1.0 / 60.0)
            }
            XCTAssertTrue(sm.isSettledAtCanonicalPerch, "Approach from \(start) should settle at canonical perch")
            settledPositions.append(sm.position)
            settledYaws.append(sm.yaw)
        }

        let expectedPerch = CatStateMachine(initialPosition: stopPoint).canonicalPerchCenter(for: stopPoint)
        for idx in 0..<starts.count {
            XCTAssertEqual(settledPositions[idx].x, expectedPerch.x, accuracy: 2.5)
            XCTAssertEqual(settledPositions[idx].y, expectedPerch.y, accuracy: 2.5)
            XCTAssertEqual(
                CatStateMachine.shortestAngleDelta(from: settledYaws[idx], to: CatStateMachine.canonicalRestYaw),
                0.0,
                accuracy: 0.12
            )
        }
    }

    func testLeftRightTeasingLocksPlantedHeadTrackingAndPouncesOnStop() {
        let sm = CatStateMachine(initialPosition: CGPoint(x: 400, y: 300))
        var enteredTracking = false
        var plantedPos: CGPoint?
        var minHeadYaw = Double.greatestFiniteMagnitude
        var maxHeadYaw = -Double.greatestFiniteMagnitude

        // Medium-fast left-right waving (±110pt at ~2.2 Hz -> ~960 pt/s, well inside teasing tier!)
        let dt = 1.0 / 60.0
        for i in 1...90 {
            let t = Double(i) * dt
            let x = 400.0 + sin(t * .pi * 2.0 * 2.2) * 110.0
            sm.updatePointerTarget(CGPoint(x: x, y: 300))
            let snap = sm.tick(dt: dt)
            if sm.isFascinatedTracking {
                if !enteredTracking {
                    enteredTracking = true
                    plantedPos = sm.position
                } else if let anchor = plantedPos {
                    // Cat must stay planted in place rather than chasing back and forth!
                    let drift = hypot(Double(sm.position.x - anchor.x), Double(sm.position.y - anchor.y))
                    XCTAssertLessThan(drift, 6.0, "Planted fascinated cat must not chase cursor back-and-forth")
                }
                minHeadYaw = min(minHeadYaw, snap.pose.head.yaw)
                maxHeadYaw = max(maxHeadYaw, snap.pose.head.yaw)
            }
        }
        XCTAssertTrue(enteredTracking, "Rhythmic medium-fast left-right waving should trigger fascinated head-tracking")
        XCTAssertGreaterThan(maxHeadYaw - minHeadYaw, 0.7, "Head must visibly swivel left and right tracking cursor")

        // Now STOP the cursor on the far right (+110pt) -> cat must exit tracking and POUNCE rapidly!
        sm.updatePointerTarget(CGPoint(x: 510, y: 300))
        var triggeredPounce = false
        for _ in 0..<20 {
            let snap = sm.tick(dt: dt)
            if sm.isPouncing || snap.clip == .run {
                triggeredPounce = true
                break
            }
        }
        XCTAssertTrue(triggeredPounce, "Stopping after teasing should immediately launch a rapid Run pounce toward the cursor")
    }

    func testFarAwayClickDashesToDotBeforeSlapping() {
        let sm = CatStateMachine(initialPosition: CGPoint(x: 200, y: 200))
        // Jump pointer 220pt away and click immediately
        sm.handleLeftClick(at: CGPoint(x: 420, y: 200))
        let dashSnap = sm.tick(dt: 1.0 / 60.0)
        XCTAssertEqual(dashSnap.clip, .run, "Far-away click should dash toward dot first instead of slapping empty air")

        var slappedNearDot = false
        for _ in 0..<30 {
            let snap = sm.tick(dt: 1.0 / 60.0)
            if snap.clip == .leftPaw {
                let distToDot = hypot(Double(sm.position.x - 420.0), Double(sm.position.y - 200.0))
                XCTAssertLessThan(distToDot, 45.0, "Paw slap should fire once cat has reached the dot")
                slappedNearDot = true
                break
            }
        }
        XCTAssertTrue(slappedNearDot, "Far-away click should complete dash and fire leftPaw at the dot")
    }

    func testLongClickLungeNeverTeleportsAndStrikesOnce() {
        for hz in [60.0, 120.0] {
            let sm = CatStateMachine(initialPosition: CGPoint(x: 1200, y: 500))
            let target = CGPoint(x: 110, y: 500)
            sm.handleLeftClick(at: target)
            sm.handleLeftUp()
            var previous = sm.position
            var maxStep = 0.0
            var taps = 0
            for _ in 0..<Int(1.25 * hz) {
                let frame = sm.tick(dt: 1.0 / hz)
                maxStep = max(maxStep, hypot(frame.position.x - previous.x, frame.position.y - previous.y))
                previous = frame.position
                for cue in frame.soundCues {
                    if case .pawTap = cue {
                        taps += 1
                        XCTAssertEqual(frame.clip, .leftPaw)
                        XCTAssertLessThan(hypot(previous.x - target.x, previous.y - target.y), 45)
                    }
                }
            }
            XCTAssertLessThan(maxStep, 1650 / hz + 0.01)
            XCTAssertEqual(taps, 1)
        }
    }

    func testReleasedPawFollowsFastPointerWithoutSnapping() {
        let sm = CatStateMachine(initialPosition: CGPoint(x: 110, y: 500))
        sm.handleLeftClick()
        XCTAssertEqual(sm.tick(dt: 1.0 / 60.0).clip, .leftPaw)
        sm.handleLeftUp()
        let previous = sm.position
        sm.updatePointerTarget(CGPoint(x: 1200, y: 500))
        let next = sm.tick(dt: 1.0 / 60.0).position
        XCTAssertGreaterThan(next.x, previous.x)
        XCTAssertLessThan(hypot(next.x - previous.x, next.y - previous.y), 27.51)
    }

    func testOffscreenCoreGraphicsRenderSucceedsForAllCoatsAndBones() {
        let size = 180
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: size * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return XCTFail("Failed to allocate bitmap context")
        }

        for coat in CatCoat.allCases {
            for clip in [CatClip.walk, .meow, .purrAndTurn, .spinAndFall, .loading, .sleep, .roll] {
                let pose = CatAnimations.evaluate(clip: clip, progress: 0.45)
                ctx.clear(CGRect(x: 0, y: 0, width: size, height: size))
                CatRenderer.draw(
                    in: ctx,
                    rect: CGRect(x: 0, y: 0, width: size, height: size),
                    pose: pose,
                    yaw: 0.45,
                    pixelsPerUnit: 52,
                    options: CatRenderer.RenderOptions(coat: coat, showBones: clip == .purrAndTurn)
                )
            }
        }
        XCTAssertNotNil(ctx.makeImage())
    }

    func testFrenchieRigHasShortTailAndRendersAllCoatsCleanly() {
        let pose = CatAnimations.evaluate(clip: .sit, progress: 0.12)
        let catRig = CatRigSolver.solve(pose, proportion: .classic, species: .cat)
        let frenchieRig = CatRigSolver.solve(pose, proportion: .classic, species: .frenchie)

        XCTAssertEqual(frenchieRig.tail.count, CatRigSpec.tailN + 1)
        let catTailSpan = (catRig.tail.last! - catRig.tail.first!).length
        let frenchieTailSpan = (frenchieRig.tail.last! - frenchieRig.tail.first!).length
        XCTAssertLessThan(frenchieTailSpan, catTailSpan * 0.35, "Frenchie should have a short nub tail")

        let size = 180
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: size * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return XCTFail("Failed to allocate bitmap context")
        }

        for coat in FrenchieCoat.allCases {
            for clip in [CatClip.sit, .walk, .run, .meow, .purrAndTurn, .sleep, .spinAndFall] {
                let p = CatAnimations.evaluate(clip: clip, progress: 0.40)
                ctx.clear(CGRect(x: 0, y: 0, width: size, height: size))
                CatRenderer.draw(
                    in: ctx,
                    rect: CGRect(x: 0, y: 0, width: size, height: size),
                    pose: p,
                    yaw: -0.6,
                    pixelsPerUnit: 56,
                    options: CatRenderer.RenderOptions(species: .frenchie, frenchieCoat: coat)
                )
            }
        }
        XCTAssertNotNil(ctx.makeImage())
    }

    @MainActor
    func testPuppySelectionPersistsAndKeepsCustomCatAvailable() {
        let suite = "NekoCursor-puppy-" + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(suite + ".json")
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: file)
        }
        let cat = CustomCatProfile(id: "cat", name: "猫咪", furHex: "#555555")
        CustomCoatStore.saveDocument(.init(activeCustomId: cat.id, profiles: [cat]), to: file)
        let app = AppSettings(defaults: defaults, customCoatsURL: file)
        app.isEnabled = false
        app.selectBuiltInFrenchieCoat(.puppy)
        let reopened = AppSettings(defaults: defaults, customCoatsURL: file)
        XCTAssertEqual(reopened.species, .frenchie)
        XCTAssertEqual(reopened.frenchieCoat, .puppy)
        XCTAssertEqual(reopened.activeCoatDisplayName, "小法斗")
        XCTAssertNil(reopened.activeCustomCoatID)
        XCTAssertFalse(reopened.isEnabled)
        reopened.selectCustomCoat(cat.id)
        XCTAssertEqual(reopened.species, .cat)
        XCTAssertEqual(reopened.activeCustomCoat?.id, cat.id)
    }

    func testPuppyRoundFaceAndCompactEarsAcrossProportions() {
        for proportion in CatProportion.allCases {
            let m = CatRigSpec.ProportionMetrics.metrics(for: proportion, species: .frenchie)
            let skull = m.skullRadii(puppy: true)
            XCTAssertGreaterThan(skull.1 / skull.0, 0.92)
            XCTAssertLessThan(skull.1 / skull.0, 1.02)

            func slice(_ t: Double) -> EarSlice {
                CatRigSolver.earSlice(side: 1, ear: .init(), depth: t * m.earH,
                    proportion: proportion, species: .frenchie, puppy: true)
            }
            let tip = slice(0)
            XCTAssertGreaterThan(tip.y, skull.1 * 1.2)
            XCTAssertLessThan(tip.y, skull.1 * 1.45)
            let root = slice(1)
            let tiltDegrees = atan2(tip.x - root.x, tip.y - root.y) * 180 / .pi
            XCTAssertGreaterThan(tiltDegrees, 20)
            XCTAssertLessThan(tiltDegrees, 28)
            XCTAssertLessThan(tip.x, skull.0 * 1.02)
            for i in 0...10 {
                XCTAssertLessThan(slice(Double(i) / 10).hw, skull.0 * 0.30)
            }
        }
    }

    @MainActor
    func testFrenchieCoatsAndSavedSelections() {
        XCTAssertEqual(FrenchieCoat.allCases, [.puppy, .white, .black])
        XCTAssertEqual(FrenchieCoat.allCases.map { $0.next }, [.white, .black, .puppy])
        let suite = "NekoCursor-frenchie-" + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(suite + ".json")
        let oldCoats: [String: FrenchieCoat] = [
            "cream": .white, "pied": .white, "brindle": .black, "black": .black, "fawn": .puppy
        ]
        for (old, expected) in oldCoats {
            defaults.set(old, forKey: "catcursor.frenchieCoat")
            let app = AppSettings(defaults: defaults, customCoatsURL: file)
            XCTAssertEqual(app.frenchieCoat, expected)
            XCTAssertEqual(defaults.string(forKey: "catcursor.frenchieCoat"), expected.rawValue)
        }
        for coat in FrenchieCoat.allCases {
            let app = AppSettings(defaults: defaults, customCoatsURL: file)
            app.selectBuiltInFrenchieCoat(coat)
            let reopened = AppSettings(defaults: defaults, customCoatsURL: file)
            XCTAssertEqual(reopened.species, .frenchie)
            XCTAssertEqual(reopened.frenchieCoat, coat)
        }
    }

    func testAllBuiltInFrenchiesUseTheSamePoseAndOutline() throws {
        let size = 180
        let ctx = try XCTUnwrap(CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
            bytesPerRow: size * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
        let pixels = try XCTUnwrap(ctx.data).assumingMemoryBound(to: UInt8.self)
        let rect = CGRect(x: 0, y: 0, width: size, height: size)
        for clip in CatClip.allCases {
            let pose = CatAnimations.evaluate(clip: clip, progress: 0.35, yaw: 0.7)
            var outlines = Set<Data>()
            var colors = Set<Data>()
            for coat in FrenchieCoat.allCases {
                ctx.clear(rect)
                CatRenderer.draw(in: ctx, rect: rect, pose: pose, yaw: 0.7, pixelsPerUnit: 65,
                    options: .init(species: .frenchie, frenchieCoat: coat, proportion: .round, showShadow: false))
                let alpha = stride(from: 3, to: size * size * 4, by: 4).map { pixels[$0] }
                outlines.insert(Data(alpha))
                colors.insert(Data(bytes: pixels, count: size * size * 4))
            }
            XCTAssertEqual(outlines.count, 1, clip.rawValue)
            XCTAssertEqual(colors.count, 3, clip.rawValue)
        }
    }

    func testOnlySeatedPuppyTurnsTowardViewerOnDesktop() {
        let machine = CatStateMachine(initialPosition: CGPoint(x: 400, y: 300))
        machine.config.species = .frenchie
        machine.config.idleSleepEnabled = false
        let dogs = FrenchieCoat.allCases.map { CatRenderer.RenderOptions(species: .frenchie, frenchieCoat: $0) }
        let cat = CatRenderer.RenderOptions(species: .cat)
        var settled = false
        for _ in 0..<240 {
            let frame = machine.tick(dt: 1.0 / 60)
            XCTAssertEqual(cat.desktopYaw(for: frame), frame.yaw)
            for dog in dogs {
                if frame.pose.seatedWeight == 0 {
                    XCTAssertEqual(dog.desktopYaw(for: frame), frame.yaw)
                } else if frame.pose.seatedWeight == 1 {
                    XCTAssertEqual(frame.clip, .sit)
                    XCTAssertEqual(dog.desktopYaw(for: frame), 0)
                    settled = true
                }
            }
        }
        XCTAssertTrue(settled)
    }

    func testSeatedPuppyStickerEarsPawsTailAndBlink() throws {
        let width = 600
        let ctx = try XCTUnwrap(CGContext(data: nil, width: width, height: width, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
        let pixels = try XCTUnwrap(ctx.data).assumingMemoryBound(to: UInt8.self)
        let bounds = CGRect(x: 0, y: 0, width: width, height: width)
        func render(_ yaw: Double, _ phase: Double = 0) {
            ctx.clear(bounds)
            CatRenderer.draw(in: ctx, rect: bounds, pose: CatAnimations.evaluate(clip: .sit, progress: phase),
                yaw: yaw, pixelsPerUnit: 270, options: .init(species: .frenchie, frenchieCoat: .puppy,
                    proportion: .round, face: .round, showShadow: false))
        }
        // Local coordinates measured from the center of the ground plane.
        func red(_ x: Int, _ y: Int) -> UInt8 { pixels[((451 + y) * width + 300 + x) * 4] }
        render(0)
        for sign in [-1, 1] {
            XCTAssertGreaterThan(red(116 * sign, -379), 240) // cream inside the splayed ears
            XCTAssertLessThan(red(67 * sign, -247), 70)      // dark pupils
            XCTAssertGreaterThan(red(62 * sign, 6), 210)     // front paws
        }
        XCTAssertLessThan(red(0, -422), 10) // space between ears
        render(0, 0.4)
        XCTAssertGreaterThan(red(67, -260), 170)
        render(.pi / 2)
        XCTAssertGreaterThan(red(-186, -67), 170) // tail
        XCTAssertLessThan(red(180, -247), 80)     // nose
        render(.pi)
        XCTAssertGreaterThan(red(0, -247), 210) // uninterrupted back of head
        XCTAssertGreaterThan(red(113, -49), 210)
    }

    func testPuppyStickerPersistsThroughClipsAndStandUp() throws {
        let size = 240
        let ctx = try XCTUnwrap(CGContext(data: nil, width: size, height: size,
            bitsPerComponent: 8, bytesPerRow: size * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
        let pixels = try XCTUnwrap(ctx.data).assumingMemoryBound(to: UInt8.self)
        let rect = CGRect(x: 0, y: 0, width: size, height: size)
        let options = CatRenderer.RenderOptions(species: .frenchie, frenchieCoat: .puppy,
                                                 proportion: .round, face: .round, showShadow: false)
        // Compare the distinctive ear lining, short muzzle and nose in a common view.
        func check(_ pose: CatPose, _ label: String, yaw: Double = 0) {
            ctx.clear(rect)
            CatRenderer.draw(in: ctx, rect: rect, pose: pose, yaw: yaw,
                             pixelsPerUnit: 95, options: options)
            var ear = 0, muzzle = 0, nose = 0
            for k in stride(from: 0, to: size * size * 4, by: 4) where pixels[k+3] == 255 {
                switch (pixels[k], pixels[k+1], pixels[k+2]) {
                case (246...250, 228...232, 204...208): ear += 1
                case (146...150, 97...101, 59...63): muzzle += 1
                case (50...54, 35...39, 26...30): nose += 1
                default: break
                }
            }
            XCTAssertGreaterThan(ear, 80, label)
            XCTAssertGreaterThan(muzzle, 100, label)
            XCTAssertGreaterThan(nose, 12, label)
        }
        for clip in CatClip.allCases {
            let pose = CatAnimations.evaluate(clip: clip, progress: 0.35, yaw: 0)
            check(pose, clip.rawValue, yaw: -pose.root.yaw - pose.head.yaw + 0.47 * pose.seatedWeight)
        }
        let sit = CatAnimations.evaluate(clip: .sit, progress: 0)
        for gait in [CatClip.walk, .run] {
            var pawFrames = Set<Data>()
            for i in 0..<12 {
                let phase = Double(i) / 12
                let pose = CatAnimations.evaluate(clip: gait, progress: phase)
                for yaw in [Double.pi / 2, -Double.pi / 2, 0] {
                    check(pose, gait.rawValue, yaw: yaw)
                    if yaw == .pi / 2 {
                        // The feet must still stride below the belly in profile.
                        let ground = Int(rect.midY + 95 * CatProjection.renderAnchorYFactor)
                        pawFrames.insert(Data(bytes: pixels + (ground - 6) * size * 4, count: 12 * size * 4))
                    }
                }
                check(CatPose.lerp(sit, pose, t: phase), gait.rawValue)
            }
            XCTAssertGreaterThan(pawFrames.count, 6, gait.rawValue)
        }
    }

    func testPuppyMuzzleVisibleInProfileAndHiddenFromBehind() throws {
        let side = 192
        let ctx = try XCTUnwrap(CGContext(data: nil, width: side, height: side,
            bitsPerComponent: 8, bytesPerRow: side * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
        let rect = CGRect(x: 0, y: 0, width: side, height: side)
        let pixels = try XCTUnwrap(ctx.data).assumingMemoryBound(to: UInt8.self)
        for yaw in [0.0, .pi / 2, -.pi / 2, .pi] {
            ctx.clear(rect)
            CatRenderer.draw(in: ctx, rect: rect, pose: CatAnimations.evaluate(clip: .sit, progress: 0),
                yaw: yaw, pixelsPerUnit: 72, options: .init(species: .frenchie, frenchieCoat: .puppy,
                proportion: .round, showShadow: false))
            var muzzle = 0, fur = 0
            for k in stride(from: 0, to: side * side * 4, by: 4) where pixels[k + 3] == 255 {
                if abs(Int(pixels[k]) - 148) < 3 && abs(Int(pixels[k + 1]) - 98) < 3 { muzzle += 1 }
                if abs(Int(pixels[k]) - 228) < 3 && abs(Int(pixels[k + 1]) - 156) < 3 { fur += 1 }
            }
            XCTAssertGreaterThan(fur, 500)
            if yaw == .pi { XCTAssertEqual(muzzle, 0) }
            else { XCTAssertGreaterThan(muzzle, 30) }
        }
    }

    func testFrenchieStateMachineSkipsCatLoafAndGrooming() {
        let sm = CatStateMachine(initialPosition: CGPoint(x: 300, y: 300))
        sm.config.species = .frenchie
        sm.config.personality = .lively
        sm.config.idleSleepEnabled = true
        // Let Frenchie settle and idle for 6 seconds; should sit/drowsy-sit, never cat loaf/wash/lick
        var seenClips: Set<CatClip> = []
        for _ in 0..<(6 * 60) {
            let snap = sm.tick(dt: 1.0 / 60.0)
            seenClips.insert(snap.clip)
        }
        XCTAssertFalse(seenClips.contains(.loaf), "Frenchie should skip cat-only loaf clip")
        XCTAssertFalse(seenClips.contains(.wash), "Frenchie should skip cat-only face wash clip")
        XCTAssertFalse(seenClips.contains(.lick), "Frenchie should skip cat-only paw lick clip")
    }
}

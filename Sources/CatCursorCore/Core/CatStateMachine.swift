import Foundation
import CoreGraphics

/// Configuration knobs passed into `CatStateMachine` from `AppSettings`.
public struct CatBehaviorConfig: Equatable, Sendable {
    public var reactToVolume: Bool
    public var reactToShake: Bool
    public var reactToScroll: Bool
    public var species: PetSpecies = .cat
    public var personality: CatPersonality = .gentle
    public var proportion: CatProportion = .round
    public var idleSleepEnabled: Bool

    public init(
        reactToVolume: Bool = true,
        reactToShake: Bool = true,
        reactToScroll: Bool = true,
        idleSleepEnabled: Bool = true
    ) {
        self.reactToVolume = reactToVolume
        self.reactToShake = reactToShake
        self.reactToScroll = reactToScroll
        self.idleSleepEnabled = idleSleepEnabled
    }
}

/// Output snapshot produced each tick for the renderer and overlay window.
public struct CatFrameSnapshot: Sendable {
    public let position: CGPoint
    public let yaw: Double
    public let clip: CatClip
    public let progress: Double
    public let pose: CatPose
    public let soundCues: [CatSoundCue]

    public init(
        position: CGPoint,
        yaw: Double,
        clip: CatClip,
        progress: Double,
        pose: CatPose,
        soundCues: [CatSoundCue]
    ) {
        self.position = position
        self.yaw = yaw
        self.clip = clip
        self.progress = progress
        self.pose = pose
        self.soundCues = soundCues
    }
}

/// Real-time behavioral brain translating desktop cursor events, drags, teasing/shakes,
/// scroll physics, system volume, and idle durations into smooth 17-clip animations and sound cues.
public final class CatStateMachine: @unchecked Sendable {
    private struct MotionSample {
        let time: Double
        let position: CGPoint
        let speed: Double
    }

    private static let maxLungeSpeed = 1650.0

    private struct PendingClick {
        let clip: CatClip
        let tapIntensity: Float
    }

    private enum PerchState: Equatable {
        case none
        case dwell(Double)
        case walkingToPerch
        case settled
    }

    private enum RollStage {
        case inactive
        case rolling
        case settling
        case uncurling
    }

    /// Canonical resting facing angle (radians): matches `cat-cursor-xi.vercel.app` (`DA = -π/4`),
    /// perched upper-right of the dot facing down-left 3/4 toward both the dot and the viewer.
    public static let canonicalRestYaw: Double = -.pi / 4.0

    /// Cat render-box center in macOS screen coordinates.
    public private(set) var position: CGPoint
    /// Raw macOS pointer hotspot in screen coordinates.
    public private(set) var pointerPosition: CGPoint
    /// Computed target body center after applying paw-hotspot alignment & follow-mode offset.
    public private(set) var targetPosition: CGPoint

    public enum HeldMouseButton: Equatable, Sendable {
        case left
        case right
    }

    public private(set) var yaw: Double = CatStateMachine.canonicalRestYaw
    public private(set) var targetYaw: Double = CatStateMachine.canonicalRestYaw
    public private(set) var currentClip: CatClip = .idle
    public private(set) var clipTime: Double = 0.0
    public private(set) var idleDuration: Double = 0.0
    public private(set) var isDragging: Bool = false
    /// Currently held mouse button (left or right), if any.
    public private(set) var heldButton: HeldMouseButton? = nil
    /// True while the cat is pinning a target under its left/right paw (stationary hold or active drag).
    public var isHoldingTarget: Bool { isHoldingInPlace || isDragging }

    /// True while the cat is planted in place turning its head left-right tracking an oscillating cursor.
    public private(set) var isFascinatedTracking: Bool = false
    /// True during the explosive dash immediately after cursor teasing stops.
    public private(set) var isPouncing: Bool = false
    /// True once the cat has finished circling around to the canonical upper-right perch.
    public var isSettledAtCanonicalPerch: Bool { perchState == .settled }
    /// True during the intermediate flat-lidded drowsy sitting phase right before lying down.
    public private(set) var isDrowsySitting: Bool = false

    /// Fast-attack / soft-release pointer velocity (`pt/s`) driving crisp Walk vs Run distinction.
    public private(set) var smoothedPointerSpeed: Double = 0.0
    /// Continuous 3D roll angle (radians) driven directly by scroll wheel / trackpad inertia.
    public private(set) var rollAngle: Double = 0.0
    public private(set) var rollAngularVelocity: Double = 0.0
    /// Smooth curl-in / uncurl-out envelope (`0` = standing, `1` = full 3D rolling ball).
    public private(set) var rollCurl: Double = 0.0

    public var config: CatBehaviorConfig
    public var editing = false
    private var brakeDeadline = 0.0
    private var lastReaction = -10.0
    private var didGroom = false
    private var nextGroom: CatClip = .lick
    private var edgeVisited = false
    private var automatic: CatClip?
    private var peekYaw = 0.0

    /// Screen bounds inset by the body extent.
    public var allowedBounds: CGRect? = nil

    private var followMode: CursorFollowMode = .onPointer
    private var pixelsPerUnit: Double = 34.0
    private var clock: Double = 0.0
    private var previousPointerPosition: CGPoint

    private var previousPose: CatPose = .neutralStanding()
    private var lastEvaluatedPose: CatPose = .neutralStanding()
    private var blendProgress: Double = 1.0
    private var activeBlendDuration: Double = 0.10

    private var activeOneShot: CatClip?
    private var isSystemBusy: Bool = false
    private var isRunningMode: Bool = false
    private var runMomentumHold: Double = 0.0
    private var runBankRoll: Double = 0.0
    private var currentChaseSpeed: Double = 0.0

    // Canonical perch & idle lifecycle state
    private var perchState: PerchState = .settled
    private var sleepAnchorPointer: CGPoint = .zero
    private var sitAnchorPointer: CGPoint = .zero
    private var standUpAnticTimer: Double = 0.0

    // Pending click-on-arrival lunge when clicking while cat is far behind cursor
    private var pendingClick: PendingClick?

    // Fascinated laser head-tracking state
    private var fascinatedHeadYaw: Double = 0.0
    private var fascinatedHeadRoll: Double = 0.0
    private var fascinatedStillTimer: Double = 0.0
    private var fascinatedNoReverseTimer: Double = 0.0

    // Left & right button press-hold & Scheme A drag tracking
    private var heldDownPointer: CGPoint = .zero
    private var isHoldingInPlace: Bool = false
    private var holdTime: Double = 0.0
    private var dragSide: Double = 1.0
    private var dragSpeed: Double = 0.0
    private var dragFastBlend: Double = 0.0
    private var dragEffort: Double = 0.0

    // Physics-based 3-stage 3D scroll roll state
    private var rollStage: RollStage = .inactive
    private var rollLandingBounce: Double = 0.0
    private var lastScrollWasPrecise: Bool = false
    private var scrollIdleTimer: Double = 0.0
    private var scrollSoundCooldown: Double = 0.0
    private var scrollDirX: Double = 0.0
    private var scrollDirY: Double = 1.0

    // Oscillation / shake detection state
    private var motionSamples: [MotionSample] = []
    private var shakeCooldown: Double = 0.0
    private var volumeMeowCooldown: Double = 0.0
    private var pendingCues: [CatSoundCue] = []

    public init(
        initialPosition: CGPoint = .zero,
        config: CatBehaviorConfig = CatBehaviorConfig(),
        followMode: CursorFollowMode = .onPointer,
        pixelsPerUnit: Double = 34.0
    ) {
        self.pointerPosition = initialPosition
        self.previousPointerPosition = initialPosition
        self.sleepAnchorPointer = initialPosition
        self.sitAnchorPointer = initialPosition
        self.followMode = followMode
        self.pixelsPerUnit = pixelsPerUnit
        self.config = config
        let aligned = Self.computeAlignedBodyCenter(
            pointer: initialPosition,
            clip: .idle,
            yaw: Self.canonicalRestYaw,
            followMode: followMode,
            pixelsPerUnit: pixelsPerUnit
        )
        self.position = aligned
        self.targetPosition = aligned
    }

    // MARK: - External Event Inputs

    /// Updates the raw macOS pointer position along with current cursor mode and render scale.
    public func updatePointer(
        _ pointer: CGPoint,
        followMode: CursorFollowMode = .onPointer,
        pixelsPerUnit: Double = 34.0
    ) {
        self.pointerPosition = pointer
        self.followMode = followMode
        self.pixelsPerUnit = pixelsPerUnit
    }

    /// Convenience alias keeping compatibility with simpler callers/tests.
    public func updatePointerTarget(_ newTarget: CGPoint) {
        updatePointer(newTarget, followMode: followMode, pixelsPerUnit: pixelsPerUnit)
    }

    public func handleLeftClick(at point: CGPoint? = nil) {
        if let point { pointerPosition = point }
        beginButtonHold(.left, at: pointerPosition, clip: .leftPaw, intensity: 0.72)
    }

    public func handleLeftDrag(to point: CGPoint) {
        handleButtonDrag(.left, to: point)
    }

    public func handleLeftUp() {
        releaseButtonHold(.left)
    }

    public func handleRightClick(at point: CGPoint? = nil) {
        if let point { pointerPosition = point }
        beginButtonHold(.right, at: pointerPosition, clip: .rightPaw, intensity: 0.88)
    }

    public func handleRightDrag(to point: CGPoint) {
        handleButtonDrag(.right, to: point)
    }

    public func handleRightUp() {
        releaseButtonHold(.right)
    }

    private func beginButtonHold(_ button: HeldMouseButton, at point: CGPoint, clip: CatClip, intensity: Float) {
        heldButton = button
        heldDownPointer = point
        isDragging = false
        isHoldingInPlace = false
        holdTime = 0.0
        dragSide = (button == .left) ? 1.0 : -1.0
        dragFastBlend = 0.0
        dragEffort = 0.0
        triggerClickAction(clip: clip, intensity: intensity)
    }

    private func handleButtonDrag(_ button: HeldMouseButton, to point: CGPoint) {
        pointerPosition = point
        idleDuration = 0
        isDrowsySitting = false
        isFascinatedTracking = false
        isPouncing = false
        perchState = .none

        if heldButton != button {
            heldButton = button
            heldDownPointer = point
            dragSide = (button == .left) ? 1.0 : -1.0
        }

        let dragDist = hypot(Double(point.x - heldDownPointer.x), Double(point.y - heldDownPointer.y))
        if !isDragging && dragDist >= 5.0 {
            pendingClick = nil
            isDragging = true
            isHoldingInPlace = false
            activeOneShot = nil
            stopRollImmediately()
            dragSide = (button == .left) ? 1.0 : -1.0
            dragFastBlend = 0.0
            switchClip(to: .drag, blendDuration: 0.07)
        }
    }

    private func releaseButtonHold(_ button: HeldMouseButton) {
        guard heldButton == button || (button == .left && isDragging && dragSide > 0) || (button == .right && isDragging && dragSide < 0) else {
            return
        }
        heldButton = nil

        if isDragging {
            isDragging = false
            dragSpeed = 0
            dragFastBlend = 0
            dragEffort = 0
            perchState = .none
            if currentClip == .drag {
                switchClip(to: .idle, blendDuration: 0.14)
            }
            return
        }

        if isHoldingInPlace {
            isHoldingInPlace = false
            holdTime = 0.0
            if let oneShot = activeOneShot, oneShot == .leftPaw || oneShot == .rightPaw {
                // Smoothly resume from the paw-lift phase (`0.55 -> 1.00`) so the cat visibly lets go!
                previousPose = lastEvaluatedPose
                blendProgress = 0.0
                activeBlendDuration = 0.06
                clipTime = max(clipTime, 0.55 * oneShot.duration)
            }
        }
    }

    public func handleMiddleClick() {
        triggerClickAction(clip: .bothPaws, intensity: 1.0)
    }

    /// Feeds macOS trackpad (precise 2D pixel) or stepped mouse-wheel deltas into smooth 360° directional 3D rolling.
    /// In AppKit `NSEvent`: `+deltaX` moves content right on screen, `+deltaY` moves content down on screen,
    /// matching `targetYaw = atan2(dirRight, dirDown)` (`0` = down, `±π` = up, `+π/2` = right, `-π/2` = left).
    public func handleScroll(
        deltaX: Double,
        deltaY: Double,
        isPrecise: Bool = false,
        isMomentum: Bool = false
    ) {
        guard config.reactToScroll else { return }
        guard !isDragging else { return }
        let mag = hypot(deltaX, deltaY)
        guard mag > (isPrecise ? 0.45 : 0.08) else { return }

        idleDuration = 0
        isDrowsySitting = false
        isFascinatedTracking = false
        isPouncing = false
        pendingClick = nil
        perchState = .none
        scrollIdleTimer = 0.0
        lastScrollWasPrecise = isPrecise

        // Update 360° roll heading from the actual 2D scroll vector (up/down/left/right/diagonal)
        if !isMomentum || rollStage == .inactive {
            let nx = deltaX / mag
            let ny = deltaY / mag
            let dot = nx * scrollDirX + ny * scrollDirY
            if rollStage == .inactive || dot < 0.0 {
                // Fresh roll or sharp direction reversal: snap vector immediately so there is zero lag
                scrollDirX = nx
                scrollDirY = ny
            } else {
                // Smooth micro-jitter along trackpad diagonal while preserving crisp 360° steering
                let bx = scrollDirX * 0.55 + nx * 0.45
                let by = scrollDirY * 0.55 + ny * 0.45
                let bLen = hypot(bx, by)
                if bLen > 1e-4 {
                    scrollDirX = bx / bLen
                    scrollDirY = by / bLen
                }
            }
            targetYaw = atan2(scrollDirX, scrollDirY)
        }

        // Always somersault FORWARD (`+`) along `targetYaw` so the cat physically rolls in the exact swipe direction!
        if isPrecise {
            let deltaRad = mag * 0.054
            rollAngle += deltaRad
            let instVel = min(15.0, deltaRad * 60.0)
            rollAngularVelocity = rollAngularVelocity * 0.45 + instVel * 0.55
        } else {
            let stepImpulse = min(12.5, max(6.8, mag * 3.4))
            rollAngularVelocity = min(15.5, rollAngularVelocity * 0.45 + stepImpulse)
        }

        if activeOneShot != .spinAndFall && activeOneShot != .meow {
            activeOneShot = nil
            if rollStage == .inactive {
                rollStage = .rolling
                rollCurl = 0.0
                rollLandingBounce = 0.0
                if !isPrecise {
                    rollAngle = 0.0
                }
                switchClip(to: .roll)
            } else {
                rollStage = .rolling
                rollLandingBounce = 0.0
                if currentClip != .roll {
                    switchClip(to: .roll)
                }
            }
        }

        if scrollSoundCooldown <= 0 && !isMomentum {
            pendingCues.append(.rollWhoosh)
            scrollSoundCooldown = 0.55
        }
    }

    public func handleVolumeChange(volume: Float, muted: Bool) {
        guard config.reactToVolume else { return }
        idleDuration = 0
        isDrowsySitting = false
        isFascinatedTracking = false
        isPouncing = false
        pendingClick = nil
        if volumeMeowCooldown <= 0 {
            stopRollImmediately()
            if abs(Self.shortestAngleDelta(from: yaw, to: 0)) > 1.7 {
                targetYaw = yaw >= 0 ? 0.45 : -0.45
            }
            triggerOneShot(.meow, interruptible: true)
            let clamped = min(max(volume, 0.0), 1.0)
            let pitch: Float = muted ? 0.76 : (0.82 + clamped * 0.46)
            pendingCues.append(.meow(pitch: pitch))
            volumeMeowCooldown = 0.36
        }
    }

    public func setSystemBusy(_ busy: Bool) {
        isSystemBusy = busy
    }

    /// Manually triggers any clip (used by Menu Bar quick-action bar).
    public func triggerManualClip(_ clip: CatClip) {
        automatic = nil
        idleDuration = 0
        isDrowsySitting = false
        isDragging = false
        isFascinatedTracking = false
        isPouncing = false
        pendingClick = nil
        stopRollImmediately()
        switch clip {
        case .meow:
            triggerOneShot(.meow, interruptible: true)
            pendingCues.append(.meow(pitch: 1.05))
        case .purrAndTurn:
            triggerOneShot(.purrAndTurn, interruptible: true)
            pendingCues.append(.purr)
        case .spinAndFall:
            triggerOneShot(.spinAndFall, interruptible: true)
            pendingCues.append(.spinDizzy)
        case .leftPaw:
            triggerOneShot(.leftPaw, interruptible: true, blendDuration: 0.035)
            pendingCues.append(.pawTap(intensity: 0.75))
        case .rightPaw:
            triggerOneShot(.rightPaw, interruptible: true, blendDuration: 0.035)
            pendingCues.append(.pawTap(intensity: 0.85))
        case .bothPaws:
            triggerOneShot(.bothPaws, interruptible: true, blendDuration: 0.035)
            pendingCues.append(.pawTap(intensity: 1.0))
        case .stretch:
            triggerOneShot(.stretch, interruptible: true)
            pendingCues.append(.wakeStretch)
        case .roll:
            rollStage = .rolling
            rollCurl = 0.0
            rollLandingBounce = 0.0
            scrollIdleTimer = 0
            lastScrollWasPrecise = false
            rollAngle = 0
            rollAngularVelocity = 10.5
            activeOneShot = nil
            switchClip(to: .roll)
            pendingCues.append(.rollWhoosh)
        case .loaf:
            activeOneShot = nil
            perchState = .settled
            sitAnchorPointer = pointerPosition
            idleDuration = 2.4
            isDrowsySitting = false
            switchClip(to: .loaf, blendDuration: 0.22)
        case .sleep:
            activeOneShot = nil
            perchState = .settled
            idleDuration = 8.0
            sleepAnchorPointer = pointerPosition
            switchClip(to: .sleep)
        case .loading:
            activeOneShot = nil
            switchClip(to: .loading)
        case .drag:
            isDragging = true
            activeOneShot = nil
            switchClip(to: .drag)
        default:
            activeOneShot = clip.loops ? nil : clip
            switchClip(to: clip)
        }
    }

    // MARK: - Per-Frame Tick

    public func tick(dt rawDt: Double) -> CatFrameSnapshot {
        let dt = min(max(rawDt, 1.0 / 240.0), 0.05)
        clock += dt
        shakeCooldown = max(0, shakeCooldown - dt)
        volumeMeowCooldown = max(0, volumeMeowCooldown - dt)
        scrollSoundCooldown = max(0, scrollSoundCooldown - dt)
        runMomentumHold = max(0, runMomentumHold - dt)
        standUpAnticTimer = max(0, standUpAnticTimer - dt)

        // 1. Measure RAW pointer displacement & velocity
        let rawDx = Double(pointerPosition.x - previousPointerPosition.x)
        let rawDy = Double(pointerPosition.y - previousPointerPosition.y)
        let rawStepDist = hypot(rawDx, rawDy)
        let rawPointerSpeed = rawStepDist / dt
        previousPointerPosition = pointerPosition

        // Asymmetric deadzones: sleeping ignores tiny <=8.5pt desk bumps; sitting ignores <=3pt micro-noise!
        let isRestingAsleep = (currentClip == .sleep || currentClip == .lieDown) && activeOneShot == nil && !isDragging && rollStage == .inactive
        let sleepDrift = hypot(Double(pointerPosition.x - sleepAnchorPointer.x), Double(pointerPosition.y - sleepAnchorPointer.y))
        let suppressedBySleepDeadzone = isRestingAsleep && sleepDrift < 8.5

        let isRestingSitting = (currentClip == .sit || currentClip == .loaf) && activeOneShot == nil && !isDragging && rollStage == .inactive
        let sitDrift = hypot(Double(pointerPosition.x - sitAnchorPointer.x), Double(pointerPosition.y - sitAnchorPointer.y))
        let suppressedBySitDeadzone = isRestingSitting && sitDrift < 3.0

        let effectivePointerSpeed = (suppressedBySleepDeadzone || suppressedBySitDeadzone) ? 0.0 : rawPointerSpeed
        let effectiveStepDist = (suppressedBySleepDeadzone || suppressedBySitDeadzone) ? 0.0 : rawStepDist

        let velRate = effectivePointerSpeed > smoothedPointerSpeed ? 22.0 : 8.5
        smoothedPointerSpeed += (effectivePointerSpeed - smoothedPointerSpeed) * (1.0 - exp(-velRate * dt))
        if smoothedPointerSpeed < 2.0 { smoothedPointerSpeed = 0 }

        if effectiveStepDist > 2 || heldButton != nil {
            didGroom = false
        }
        if let clip = automatic, activeOneShot == clip,
           effectiveStepDist > 2 || heldButton != nil || editing || config.personality == .calm {
            activeOneShot = nil
            automatic = nil
            switchClip(to: .idle, blendDuration: 0.06)
        }
        if activeOneShot != automatic { automatic = nil }

        // 2. Oscillation / teasing / shake detection on raw pointer history
        if !isDragging && !suppressedBySleepDeadzone && rollStage == .inactive {
            recordMotionSample(position: pointerPosition, speed: rawPointerSpeed)
            analyzeOscillationAndShake(dt: dt, rawPointerSpeed: rawPointerSpeed)
        } else {
            motionSamples.removeAll(keepingCapacity: true)
            if suppressedBySleepDeadzone {
                isFascinatedTracking = false
            }
        }

        // 3. Handle Sleep wake-up (gentle nudge-and-stop 8.5..26pt -> full open-eyes + deep stretch; >26pt -> immediate chase!)
        if isRestingAsleep && !suppressedBySleepDeadzone && sleepDrift >= 8.5 {
            idleDuration = 0
            isDrowsySitting = false
            perchState = .none
            if sleepDrift > 26.0 {
                // Cursor moved far away: skip lazy stretch and jump directly into pursuit!
                activeOneShot = nil
                isRunningMode = smoothedPointerSpeed > 320.0 || sleepDrift > 65.0
                runMomentumHold = isRunningMode ? 0.22 : 0.0
                switchClip(to: isRunningMode ? .run : .walk, blendDuration: 0.06)
            } else {
                // Gentle small nudge-and-stop (`e1a_s5_16px`, `e1c_s5_10px`): wake in place -> blissful play-bow stretch!
                triggerOneShot(.wakeUp, interruptible: true, blendDuration: 0.08)
                pendingCues.append(.wakeStretch)
            }
        }

        // If user keeps pulling the cursor away (>32pt) DURING the lazy wake-up stretch, abort stretch immediately into chase!
        if activeOneShot == .wakeUp {
            if sleepDrift > 32.0 {
                activeOneShot = nil
                perchState = .none
                isRunningMode = smoothedPointerSpeed > 320.0 || sleepDrift > 68.0
                runMomentumHold = isRunningMode ? 0.20 : 0.0
                switchClip(to: isRunningMode ? .run : .walk, blendDuration: 0.07)
            }
        }

        // 4. Handle Sit micro-move perk-up (`d2_sit4px`, `d2_sit_start`): even a 4pt twitch springs cat onto all fours!
        if isRestingSitting && !suppressedBySitDeadzone && sitDrift >= 3.0 {
            idleDuration = 0
            isDrowsySitting = false
            perchState = .none
            standUpAnticTimer = 0.16
            if rawPointerSpeed > 340.0 {
                isRunningMode = true
                runMomentumHold = 0.20
                switchClip(to: .run, blendDuration: 0.06)
            } else if sitDrift >= 12.0 || rawPointerSpeed > 40.0 {
                switchClip(to: .walk, blendDuration: 0.07)
            } else {
                // Tiny 3..11pt twitch: stand up alertly with flaring tail, then settle again if nothing moves!
                switchClip(to: .idle, blendDuration: 0.06)
            }
        }

        // 5. Advance 3-stage 3D Scroll Roll
        let isRollActive = (rollStage != .inactive)
        if isRollActive {
            advanceScrollRoll(dt: dt)
        }
        let isRollingNow = (rollStage != .inactive)

        // 6. Determine movement intent & perch state
        let isPointerActivelyMoving = effectivePointerSpeed > 22.0 || smoothedPointerSpeed > 24.0
        if isPointerActivelyMoving && activeOneShot != .wakeUp && !isFascinatedTracking {
            perchState = .none
            idleDuration = 0
            isDrowsySitting = false
        }

        // 7. Compute desired yaw & body position across modes:
        //    (a) Fascinated Head-Tracking (planted in place, head swivels tracking dot!)
        //    (b) Pending Far-Click Lunge (high-speed dash to dot, firing slap on arrival!)
        //    (c) Walking along outer arc to Canonical Perch (upper-right, facing down-left 3/4)
        //    (d) Normal velocity-clamped elastic chase / action-pinned click & drag
        let prevYaw = yaw
        let scaleFactor = Double(pixelsPerUnit / 34.0)
        let activeClickPin = isDragging || activeOneShot == .leftPaw || activeOneShot == .rightPaw || activeOneShot == .bothPaws

        if let pending = pendingClick {
            // Sprint straight toward the dot to execute the click right on top of it (`e3_farclick`)!
            let clickAnchorCenter = clampToBounds(Self.computeAlignedBodyCenter(
                pointer: pointerPosition,
                clip: pending.clip,
                yaw: yaw,
                followMode: followMode,
                pixelsPerUnit: pixelsPerUnit
            ))
            let dx = Double(clickAnchorCenter.x - position.x)
            let dy = Double(clickAnchorCenter.y - position.y)
            let dist = hypot(dx, dy)
            if dist > 2.0 {
                targetYaw = atan2(dx, -dy)
            }
            let lungeSpeed = max(920.0, min(Self.maxLungeSpeed, dist * 16.0))
            let step = min(dist, lungeSpeed * dt)
            if dist > 0.1 {
                position = CGPoint(
                    x: position.x + CGFloat((dx / dist) * step),
                    y: position.y + CGFloat((dy / dist) * step)
                )
            }
            targetPosition = clickAnchorCenter
            // Never snap to the target on a timer. Even the final step must fit
            // the frame's travel budget when the user clicks across the screen.
            if dist <= step {
                pendingClick = nil
                position = clickAnchorCenter
                triggerOneShot(pending.clip, interruptible: true, blendDuration: 0.03)
                pendingCues.append(.pawTap(intensity: pending.tapIntensity))
            } else {
                isRunningMode = true
                if currentClip != .run {
                    switchClip(to: .run, blendDuration: 0.05)
                }
            }
        } else if isFascinatedTracking {
            // Planted in place! Brake body velocity smoothly to 0 and swivel HEAD to track cursor!
            currentChaseSpeed *= exp(-22.0 * dt)
            targetPosition = position
            let toCursorX = Double(pointerPosition.x - position.x)
            let toCursorY = Double(pointerPosition.y - position.y)
            let toCursorDist = hypot(toCursorX, toCursorY)
            if toCursorDist > 6.0 {
                let cursorBearing = atan2(toCursorX, -toCursorY)
                let relYaw = Self.shortestAngleDelta(from: yaw, to: cursorBearing)
                let clampedHead = min(0.95, max(-0.95, relYaw))
                fascinatedHeadYaw += (clampedHead - fascinatedHeadYaw) * (1.0 - exp(-24.0 * dt))
                let desiredRoll = min(0.14, max(-0.14, -relYaw * 0.14))
                fascinatedHeadRoll += (desiredRoll - fascinatedHeadRoll) * (1.0 - exp(-18.0 * dt))
                // Gentle body yaw assist only if cursor swings behind our neck limits
                if abs(relYaw) > 1.12 {
                    targetYaw = Self.wrapAngle(yaw + (relYaw > 0 ? 0.35 : -0.35))
                } else {
                    targetYaw = yaw
                }
            }
        } else if perchState == .walkingToPerch && !activeClickPin && !isRollingNow && activeOneShot == nil {
            // Walk smoothly along an outer arc around the pointer dot to the canonical upper-right perch!
            let rawPerchPos = Self.computeAlignedBodyCenter(
                pointer: pointerPosition,
                clip: .idle,
                yaw: Self.canonicalRestYaw,
                followMode: followMode,
                pixelsPerUnit: pixelsPerUnit
            )
            let perchPos = clampToBounds(rawPerchPos)
            let isEdgeClamped = hypot(Double(perchPos.x - rawPerchPos.x), Double(perchPos.y - rawPerchPos.y)) > 0.5
            targetPosition = perchPos
            let directDist = hypot(Double(perchPos.x - position.x), Double(perchPos.y - position.y))

            if isEdgeClamped {
                // Near an outer screen edge, walk directly to the clamped perch instead of orbiting into the wall
                if directDist <= 3.5 {
                    position = perchPos
                    perchState = .settled
                    targetYaw = Self.canonicalRestYaw
                    currentChaseSpeed = 0
                } else {
                    let step = min(directDist, 145.0 * scaleFactor * dt)
                    let dx = Double(perchPos.x - position.x)
                    let dy = Double(perchPos.y - position.y)
                    targetYaw = atan2(dx, -dy)
                    position = clampToBounds(CGPoint(
                        x: position.x + CGFloat((dx / directDist) * step),
                        y: position.y + CGFloat((dy / directDist) * step)
                    ))
                }
            } else {
                let orbitCenter = effectiveOrbitCenter(for: pointerPosition)
                let curVecX = Double(position.x - orbitCenter.x)
                let curVecY = Double(position.y - orbitCenter.y)
                let goalVecX = Double(perchPos.x - orbitCenter.x)
                let goalVecY = Double(perchPos.y - orbitCenter.y)
                let curR = max(6.0, hypot(curVecX, curVecY))
                let goalR = max(14.0 * scaleFactor, hypot(goalVecX, goalVecY))
                let curAngle = atan2(curVecY, curVecX)
                let goalAngle = atan2(goalVecY, goalVecX)
                let angDiff = Self.shortestAngleDelta(from: curAngle, to: goalAngle)

                if directDist <= 3.2 && abs(angDiff) < 0.18 {
                    position = perchPos
                    perchState = .settled
                    targetYaw = Self.canonicalRestYaw
                    currentChaseSpeed = 0
                } else {
                    let orbitR = max(goalR, 18.0 * scaleFactor)
                    let nextR = curR + (orbitR - curR) * (1.0 - exp(-10.0 * dt))
                    let maxAngStep = (135.0 * scaleFactor / max(14.0, nextR)) * dt
                    let angStep = min(abs(angDiff), maxAngStep) * (angDiff >= 0 ? 1.0 : -1.0)
                    let nextAngle = curAngle + angStep
                    let nextPos = clampToBounds(CGPoint(
                        x: orbitCenter.x + CGFloat(cos(nextAngle) * nextR),
                        y: orbitCenter.y + CGFloat(sin(nextAngle) * nextR)
                    ))
                    let stepDx = Double(nextPos.x - position.x)
                    let stepDy = Double(nextPos.y - position.y)
                    if hypot(stepDx, stepDy) > 0.25 {
                        targetYaw = atan2(stepDx, -stepDy)
                    }
                    position = nextPos
                }
            }
        } else {
            // Decay any leftover head-track offsets smoothly back to 0
            fascinatedHeadYaw *= exp(-14.0 * dt)
            fascinatedHeadRoll *= exp(-14.0 * dt)

            // Update facing yaw from travel direction when moving (don't let tiny trackpad jitter override active scroll heading!)
            if !suppressedBySleepDeadzone && !suppressedBySitDeadzone && activeOneShot != .wakeUp {
                if effectiveStepDist > (isRollingNow ? 6.0 : 1.2) {
                    targetYaw = atan2(rawDx, -rawDy)
                } else if perchState == .settled {
                    targetYaw = Self.canonicalRestYaw
                } else {
                    let toPtrX = Double(pointerPosition.x - position.x)
                    let toPtrY = Double(pointerPosition.y - position.y)
                    let toPtrDist = hypot(toPtrX, toPtrY)
                    if toPtrDist > 26.0 * scaleFactor && !isRollingNow {
                        targetYaw = atan2(toPtrX, -toPtrY)
                    }
                }
            }

            let desiredYawForAnchor = (perchState == .settled && !activeClickPin) ? Self.canonicalRestYaw : yaw
            if isRollingNow && effectiveStepDist < 6.0 {
                // Roll cleanly in place without swinging body center sideways when turning 180° to face scroll direction!
                targetPosition = clampToBounds(position)
            } else {
                targetPosition = clampToBounds(Self.computeAlignedBodyCenter(
                    pointer: pointerPosition,
                    clip: currentClip,
                    yaw: desiredYawForAnchor,
                    followMode: followMode,
                    pixelsPerUnit: pixelsPerUnit
                ))
            }

            // Freeze body position during sleep deadzone or in-place wake-up stretch
            if !suppressedBySleepDeadzone && activeOneShot != .wakeUp {
                let bodyDx = Double(targetPosition.x - position.x)
                let bodyDy = Double(targetPosition.y - position.y)
                let bodyDist = hypot(bodyDx, bodyDy)

                if activeClickPin {
                    // Keep drags pinned, but do not teleport a released paw if the
                    // pointer moves across the screen during the strike.
                    let gain = 1.0 - exp(-42.0 * dt)
                    let released = !isDragging && heldButton == nil
                    let alpha = released ? min(gain, Self.maxLungeSpeed * dt / max(bodyDist, 0.2)) : gain
                    if bodyDist < 0.2 {
                        position = targetPosition
                    } else {
                        position = CGPoint(
                            x: position.x + CGFloat(bodyDx * alpha),
                            y: position.y + CGFloat(bodyDy * alpha)
                        )
                    }
                    currentChaseSpeed = released ? bodyDist * alpha / dt : 0
                } else if bodyDist < 0.35 {
                    position = targetPosition
                    currentChaseSpeed = 0
                    if isPouncing { isPouncing = false }
                } else {
                    // Velocity-clamped elastic chase physics (genuinely runs across screen to catch up!)
                    let maxSpeed: Double
                    if isPouncing {
                        maxSpeed = 1080.0 * scaleFactor
                    } else if isRunningMode {
                        maxSpeed = max(680.0, min(980.0, 520.0 + bodyDist * 2.2)) * scaleFactor
                    } else {
                        maxSpeed = max(230.0, min(370.0, 150.0 + bodyDist * 4.5)) * scaleFactor
                    }
                    let arrivalGain = (isRunningMode || isPouncing) ? 11.5 : 10.5
                    let desiredSpeed = min(maxSpeed, bodyDist * arrivalGain)
                    let accelRate = desiredSpeed > currentChaseSpeed ? 18.0 : 22.0
                    currentChaseSpeed += (desiredSpeed - currentChaseSpeed) * (1.0 - exp(-accelRate * dt))
                    let step = min(bodyDist, currentChaseSpeed * dt)
                    position = CGPoint(
                        x: position.x + CGFloat((bodyDx / bodyDist) * step),
                        y: position.y + CGFloat((bodyDy / bodyDist) * step)
                    )
                    if isPouncing && (bodyDist - step) < 12.0 {
                        isPouncing = false
                    }
                }
            }
        }

        // Keep final body position inside outer screen safe bounds so the cat is never clipped off-screen
        position = clampToBounds(position)

        // Smooth 360° yaw tracking (extra snappy while steering into a 360° trackpad scroll roll!)
        let yawDelta = Self.shortestAngleDelta(from: yaw, to: targetYaw)
        let yawRateGain: Double = isRollingNow ? 26.0 : (isDragging ? 13.0 : (isFascinatedTracking ? 4.5 : (perchState == .walkingToPerch ? 11.0 : 15.0)))
        yaw = Self.wrapAngle(yaw + yawDelta * (1.0 - exp(-yawRateGain * dt)))
        let instantYawRate = Self.shortestAngleDelta(from: prevYaw, to: yaw) / dt

        // 8. Recompute body distance & locomotion / perch / idle state arbitration
        let bodyDistAfterStep = hypot(Double(targetPosition.x - position.x), Double(targetPosition.y - position.y))
        let isChasing = !suppressedBySleepDeadzone && !suppressedBySitDeadzone && !isFascinatedTracking && (
            isPointerActivelyMoving || bodyDistAfterStep > 4.2 || isPouncing
        )

        if isDragging {
            dragSpeed += (rawPointerSpeed - dragSpeed) * (1.0 - exp(-12.0 * dt))
            // Smoothly plant the second front paw right as dragging starts (always two-paw drag!)
            dragFastBlend += (1.0 - dragFastBlend) * (1.0 - exp(-18.0 * dt))

            // Clearly visible "hauling effort" boost kicking in smoothly around ~180-200 pt/s!
            let targetEffort = min(1.0, max(0.0, (dragSpeed - 90.0) / 115.0))
            let effortRate = targetEffort > dragEffort ? 9.0 : 5.0
            dragEffort += (targetEffort - dragEffort) * (1.0 - exp(-effortRate * dt))
        } else {
            dragFastBlend *= exp(-12.0 * dt)
            dragEffort *= exp(-12.0 * dt)
        }

        // Walk vs Run hysteresis
        if isChasing && !isDragging && !isRollingNow && perchState != .walkingToPerch {
            if isPouncing {
                isRunningMode = true
            } else if !isRunningMode && (smoothedPointerSpeed >= 340.0 || bodyDistAfterStep >= 48.0) {
                isRunningMode = true
                runMomentumHold = 0.22
            } else if isRunningMode && smoothedPointerSpeed < 185.0 && bodyDistAfterStep < 18.0 && runMomentumHold <= 0 {
                isRunningMode = false
            }
        } else if !isChasing && !isPouncing {
            if runMomentumHold <= 0 {
                isRunningMode = false
            }
        }

        // Motion-to-Still Perch state machine (`dwell` -> `walkingToPerch` -> `settled`)
        if !isChasing && !isDragging && !isRollingNow && !isFascinatedTracking && pendingClick == nil && activeOneShot == nil && !isRestingAsleep {
            switch perchState {
            case .none:
                let perchPos = canonicalPerchCenter(for: pointerPosition)
                let distToPerch = hypot(Double(perchPos.x - position.x), Double(perchPos.y - position.y))
                let yawErr = abs(Self.shortestAngleDelta(from: yaw, to: Self.canonicalRestYaw))
                if distToPerch < 6.5 && yawErr < 0.38 {
                    // Already at canonical upper-right perch (e.g. approached from NE -> SW)! Skip walk-around!
                    perchState = .settled
                    targetYaw = Self.canonicalRestYaw
                } else {
                    perchState = .dwell(0.0)
                }
            case .dwell(let elapsed):
                let next = elapsed + dt
                if next >= 0.34 {
                    perchState = .walkingToPerch
                } else {
                    perchState = .dwell(next)
                }
            case .walkingToPerch:
                break
            case .settled:
                idleDuration += dt
            }
        } else if isRestingAsleep && perchState == .settled {
            idleDuration += dt
        }

        // Playback speed scaling
        let playbackRate: Double
        switch currentClip {
        case .walk:
            if perchState == .walkingToPerch {
                playbackRate = 0.96
            } else {
                playbackRate = min(1.55, max(0.75, max(smoothedPointerSpeed, currentChaseSpeed) / 210.0))
            }
        case .run:
            playbackRate = min(2.15, max(1.10, max(smoothedPointerSpeed, currentChaseSpeed) / 520.0))
        case .drag:
            playbackRate = rawStepDist > 0.35 ? min(2.25, max(0.85, dragSpeed / 165.0)) : 0.15
        default:
            playbackRate = 1.0
        }

        clipTime += dt * playbackRate

        // Pause single-paw strike at the exact press-down contact (`q = 0.50`) while left/right mouse button stays held!
        if !isDragging,
           let oneShot = activeOneShot,
           let button = heldButton,
           (oneShot == .leftPaw && button == .left) || (oneShot == .rightPaw && button == .right)
        {
            let holdThreshold = 0.50 * oneShot.duration
            if clipTime >= holdThreshold {
                clipTime = holdThreshold
                if !isHoldingInPlace {
                    isHoldingInPlace = true
                    holdTime = 0.0
                }
                holdTime += dt
            }
        } else if isHoldingInPlace {
            isHoldingInPlace = false
            holdTime = 0.0
        }

        updateReactions(speed: effectivePointerSpeed, distance: bodyDistAfterStep, chasing: isChasing)

        // Priority arbitration: Drag > PendingClick > One-Shot > Scroll Roll > Fascinated Watch > Perch Walk > Busy > Locomotion/Idle
        if isDragging {
            if currentClip != .drag { switchClip(to: .drag) }
        } else if pendingClick != nil {
            if currentClip != .run { switchClip(to: .run, blendDuration: 0.05) }
        } else if let oneShot = activeOneShot {
            if clipTime >= oneShot.duration {
                activeOneShot = nil
                if oneShot == .lieDown {
                    sleepAnchorPointer = pointerPosition
                    switchClip(to: .sleep)
                } else if oneShot == .wakeUp {
                    perchState = .none
                    selectLocomotionOrIdleClip(isMoving: isChasing)
                } else {
                    selectLocomotionOrIdleClip(isMoving: isChasing)
                }
            }
        } else if isRollingNow {
            if currentClip != .roll { switchClip(to: .roll) }
        } else if isFascinatedTracking {
            if currentClip != .idle { switchClip(to: .idle, blendDuration: 0.07) }
        } else if perchState == .walkingToPerch {
            if currentClip != .walk { switchClip(to: .walk, blendDuration: 0.08) }
        } else if isSystemBusy && !isChasing {
            if currentClip != .loading { switchClip(to: .loading) }
        } else {
            selectLocomotionOrIdleClip(isMoving: isChasing)
        }

        // 9. Evaluate 3D pose & layer expressive micro-behaviors
        let progress: Double
        var rawPose: CatPose
        if currentClip == .roll && isRollingNow {
            let tau = .pi * 2.0
            let norm = (rollAngle / tau).truncatingRemainder(dividingBy: 1.0)
            progress = norm < 0 ? norm + 1.0 : norm
            rawPose = CatAnimations.evaluateRoll(
                angle: rollAngle,
                curl: rollCurl,
                landingBounce: rollLandingBounce
            )
        } else if isHoldingInPlace && (currentClip == .leftPaw || currentClip == .rightPaw) {
            progress = 0.50
            let side: Double = (currentClip == .leftPaw) ? 1.0 : -1.0
            let strikePose = CatAnimations.evaluate(clip: currentClip, progress: 0.50, yaw: yaw, ambientTime: clock)
            let holdPose = CatAnimations.evaluatePawHold(side: side, yaw: yaw, ambientTime: clock)
            rawPose = CatAnimations.blend(strikePose, holdPose, weight: min(1.0, holdTime / 0.12))
        } else if currentClip == .drag {
            progress = clipTime / max(0.01, currentClip.duration)
            rawPose = CatAnimations.evaluateSchemeADrag(
                progress: progress,
                yaw: yaw,
                side: dragSide,
                fastBlend: dragFastBlend,
                pullEffort: dragEffort,
                ambientTime: clock
            )
        } else {
            progress = clipTime / max(0.01, currentClip.duration)
            rawPose = CatAnimations.evaluate(clip: currentClip, progress: progress, yaw: yaw, ambientTime: clock)
        }

        if currentClip == .brake {
            rawPose.root.z *= 1 + 0.55 * config.proportion.softness
        }
        if currentClip == .peek, automatic == .peek {
            rawPose.root.yaw += Self.shortestAngleDelta(from: yaw, to: peekYaw) * sin(.pi * progress)
        }

        // Layer 1: Drowsy half-lidded expression during final ~1.5s of 农民揣 (Loaf) right before sleeping
        if (currentClip == .sit || currentClip == .loaf) && isDrowsySitting {
            rawPose.eyes.open = min(rawPose.eyes.open, 0.42)
            rawPose.head.pitch += 4.0 * CatPose.deg
        }

        // Layer 2: Sit -> Stand-up spring anticipation
        if standUpAnticTimer > 0 && (currentClip == .idle || currentClip == .walk) {
            let w = sin((standUpAnticTimer / 0.16) * .pi)
            let antic = CatAnimations.evaluateSitStandUpAnticipation(weight: w)
            rawPose = CatAnimations.blend(rawPose, antic, weight: w * 0.78)
        }

        // Layer 3: Fascinated laser head-tracking (planted alert stance + lively swiveling head & gaze)
        if abs(fascinatedHeadYaw) > 0.01 || isFascinatedTracking {
            let trackBlend = isFascinatedTracking ? 1.0 : min(1.0, abs(fascinatedHeadYaw) * 2.5)
            rawPose.head.yaw += fascinatedHeadYaw
            rawPose.head.roll += fascinatedHeadRoll
            rawPose.eyes.lookX = min(1.0, max(-1.0, rawPose.eyes.lookX + fascinatedHeadYaw * 1.1))
            if isFascinatedTracking {
                rawPose.chest.y -= 2.2 * trackBlend
                rawPose.head.y -= 1.8 * trackBlend
                rawPose.head.pitch += 3.5 * CatPose.deg * trackBlend
                rawPose.eyes.open = 1.0
                rawPose.tail.side += 18.0 * CatPose.deg * sin(clock * 6.5) * trackBlend
                rawPose.tail.curlSide += 28.0 * CatPose.deg * sin(clock * 6.5 - 0.8) * trackBlend
            }
        }

        // Layer 4: Subtle banking lean into turns when sprinting
        let targetBank = (currentClip == .run) ? min(0.20, max(-0.20, -instantYawRate * 0.028)) : 0.0
        runBankRoll += (targetBank - runBankRoll) * (1.0 - exp(-12.0 * dt))
        if abs(runBankRoll) > 0.002 {
            rawPose.root.roll += runBankRoll
        }

        if blendProgress < 1.0 {
            blendProgress = min(1.0, blendProgress + dt / max(0.02, activeBlendDuration))
        }
        let easedBlend = blendProgress * blendProgress * (3.0 - 2.0 * blendProgress)
        let finalPose = CatAnimations.blend(previousPose, rawPose, weight: easedBlend)
        lastEvaluatedPose = finalPose

        let emitted = pendingCues
        pendingCues.removeAll(keepingCapacity: true)

        return CatFrameSnapshot(
            position: position,
            yaw: yaw,
            clip: currentClip,
            progress: currentClip.loops
                ? ((progress.truncatingRemainder(dividingBy: 1.0)) + 1.0).truncatingRemainder(dividingBy: 1.0)
                : min(max(progress, 0.0), 1.0),
            pose: finalPose,
            soundCues: emitted
        )
    }

    // MARK: - Helpers

    /// Computes the render-box center that places the cat's front paw contact zone directly on `pointer`.
    public static func computeAlignedBodyCenter(
        pointer: CGPoint,
        clip: CatClip,
        yaw: Double,
        followMode: CursorFollowMode,
        pixelsPerUnit: Double
    ) -> CGPoint {
        let anchor3D = CatProjection.pawContactAnchor(for: clip)
        let pawOffset = CatProjection.screenOffsetFromCenter(
            localPoint: anchor3D,
            yaw: yaw,
            pixelsPerUnit: pixelsPerUnit
        )
        let extra = followMode.offsetPoints
        let scaleFactor = CGFloat(pixelsPerUnit / 34.0)
        return CGPoint(
            x: pointer.x - pawOffset.x + extra.x * scaleFactor,
            y: pointer.y - pawOffset.y + extra.y * scaleFactor
        )
    }

    /// Returns the canonical upper-right resting body center for `pointer` (clamped inside `allowedBounds`).
    public func canonicalPerchCenter(for pointer: CGPoint) -> CGPoint {
        clampToBounds(Self.computeAlignedBodyCenter(
            pointer: pointer,
            clip: .idle,
            yaw: Self.canonicalRestYaw,
            followMode: followMode,
            pixelsPerUnit: pixelsPerUnit
        ))
    }

    private func clampToBounds(_ pt: CGPoint) -> CGPoint {
        guard let b = allowedBounds else { return pt }
        return CGPoint(
            x: min(max(pt.x, b.minX), b.maxX),
            y: min(max(pt.y, b.minY), b.maxY)
        )
    }

    private func effectiveOrbitCenter(for pointer: CGPoint) -> CGPoint {
        let extra = followMode.offsetPoints
        let scaleFactor = CGFloat(pixelsPerUnit / 34.0)
        return CGPoint(x: pointer.x + extra.x * scaleFactor, y: pointer.y + extra.y * scaleFactor)
    }

    private func triggerClickAction(clip: CatClip, intensity: Float) {
        idleDuration = 0
        isDrowsySitting = false
        isFascinatedTracking = false
        isPouncing = false
        perchState = .none
        stopRollImmediately()

        let clickCenter = clampToBounds(Self.computeAlignedBodyCenter(
            pointer: pointerPosition,
            clip: clip,
            yaw: yaw,
            followMode: followMode,
            pixelsPerUnit: pixelsPerUnit
        ))
        let dist = hypot(Double(clickCenter.x - position.x), Double(clickCenter.y - position.y))
        if dist > 42.0 {
            // Far-away click (`e3_farclick`): dash straight to the dot and strike on arrival!
            activeOneShot = nil
            pendingClick = PendingClick(clip: clip, tapIntensity: intensity)
            isRunningMode = true
            switchClip(to: .run, blendDuration: 0.04)
        } else {
            // Immediate snappy slap (even from deep sleep — 20ms startle snap `d1_lc_sleep`!)
            pendingClick = nil
            triggerOneShot(clip, interruptible: true, blendDuration: 0.03)
            pendingCues.append(.pawTap(intensity: intensity))
        }
    }

    private func advanceScrollRoll(dt: Double) {
        scrollIdleTimer += dt
        switch rollStage {
        case .rolling:
            rollCurl = min(1.0, rollCurl + dt / 0.11)
            if !lastScrollWasPrecise {
                rollAngle += rollAngularVelocity * dt
                let damping = scrollIdleTimer > 0.06 ? 5.2 : 2.2
                rollAngularVelocity *= exp(-damping * dt)
            } else {
                if scrollIdleTimer > 0.025 {
                    rollAngle += rollAngularVelocity * dt * 0.45
                    rollAngularVelocity *= exp(-9.5 * dt)
                }
            }
            let idleCutoff = lastScrollWasPrecise ? 0.12 : 0.14
            if scrollIdleTimer > idleCutoff && abs(rollAngularVelocity) < 2.2 {
                rollStage = .settling
            }

        case .settling:
            rollCurl = min(1.0, rollCurl + dt / 0.11)
            let tau = .pi * 2.0
            let nearestUpright = (rollAngle / tau).rounded() * tau
            let err = nearestUpright - rollAngle
            rollAngle += err * (1.0 - exp(-15.0 * dt))
            rollAngularVelocity *= exp(-12.0 * dt)
            if abs(err) < 0.10 {
                rollAngle = nearestUpright
                rollAngularVelocity = 0
                rollStage = .uncurling
                rollLandingBounce = 0.0
            }

        case .uncurling:
            rollCurl = max(0.0, rollCurl - dt / 0.17)
            rollLandingBounce = min(1.0, rollLandingBounce + dt / 0.17)
            if rollCurl <= 0.001 {
                rollStage = .inactive
                rollAngle = 0
                rollAngularVelocity = 0
                rollLandingBounce = 0
            }

        case .inactive:
            break
        }
    }

    // Reactions are interruptible. A click, drag, scroll or a wake transition always wins.
    private func updateReactions(speed: Double, distance: Double, chasing: Bool) {
        let lively = config.personality == .lively
        var edge: Double?
        if let bounds = allowedBounds {
            let p = pointerPosition
            if p.x <= bounds.minX { edge = -.pi / 2 }
            else if p.x >= bounds.maxX { edge = .pi / 2 }
            else if p.y <= bounds.minY { edge = 0 }
            else if p.y >= bounds.maxY { edge = .pi }
        }
        if edge == nil { edgeVisited = false }
        guard config.personality != .calm, !editing, !isDragging, heldButton == nil,
              rollStage == .inactive, activeOneShot == nil, pendingClick == nil,
              !isFascinatedTracking, !isPouncing, !isSystemBusy,
              currentClip != .sleep, currentClip != .lieDown else {
            brakeDeadline = 0
            return
        }
        if speed > (lively ? 560 : 900), currentClip == .run { brakeDeadline = clock + 0.38 }
        guard speed < 18, clock - lastReaction > (lively ? 1.45 : 2.6) else { return }
        let reaction: CatClip
        if clock < brakeDeadline && distance < 22 {
            reaction = .brake
            brakeDeadline = 0
        } else if let edge, !edgeVisited, !chasing, idleDuration > 0.15 {
            edgeVisited = true
            peekYaw = edge
            reaction = .peek
        } else if config.species == .cat, !didGroom, !chasing, perchState == .settled,
                  idleDuration > (lively ? 1.35 : 2.65), idleDuration < 5.5 {
            didGroom = true
            reaction = nextGroom
            nextGroom = reaction == .lick ? .wash : .lick
        } else {
            return
        }
        lastReaction = clock
        automatic = reaction
        triggerOneShot(reaction, interruptible: true, blendDuration: reaction == .brake ? 0.05 : 0.18)
    }

    private func selectLocomotionOrIdleClip(isMoving: Bool) {
        if isMoving {
            isDrowsySitting = false
            let desired: CatClip = isRunningMode ? .run : .walk
            if currentClip != desired {
                switchClip(to: desired)
            }
            return
        }

        if perchState == .settled {
            if currentClip == .sleep {
                isDrowsySitting = false
                return
            }
            // Wait 5 full seconds in 农民揣 (2.4s -> 7.4s) with no mouse movement before curling into sleep!
            if config.idleSleepEnabled && idleDuration >= 7.4 {
                isDrowsySitting = false
                sleepAnchorPointer = pointerPosition
                triggerOneShot(.lieDown, interruptible: true, blendDuration: 0.16)
                return
            }
            if idleDuration >= 2.4 {
                if config.species == .frenchie {
                    // Frenchies sit comfortably until drowsy -> lie down (skip cat-only 农民揣 loaf)
                    isDrowsySitting = config.idleSleepEnabled && idleDuration >= 5.0
                    if currentClip != .sit {
                        sitAnchorPointer = pointerPosition
                        switchClip(to: .sit, blendDuration: 0.14)
                    }
                    return
                }
                isDrowsySitting = config.idleSleepEnabled && idleDuration >= 5.9
                if currentClip != .loaf {
                    sitAnchorPointer = pointerPosition
                    switchClip(to: .loaf, blendDuration: 0.26)
                }
                return
            }
            if idleDuration >= 1.0 {
                isDrowsySitting = false
                if currentClip != .sit {
                    sitAnchorPointer = pointerPosition
                    switchClip(to: .sit, blendDuration: 0.14)
                }
                return
            }
        }

        isDrowsySitting = false
        if currentClip != .idle {
            switchClip(to: .idle)
        }
    }

    private func stopRollImmediately() {
        rollStage = .inactive
        rollCurl = 0
        rollAngle = 0
        rollAngularVelocity = 0
        rollLandingBounce = 0
        scrollIdleTimer = 0
    }

    private func triggerOneShot(_ clip: CatClip, interruptible: Bool, blendDuration: Double = 0.10) {
        if !interruptible && activeOneShot != nil { return }
        activeOneShot = clip
        switchClip(to: clip, blendDuration: blendDuration)
    }

    private func switchClip(to newClip: CatClip, blendDuration: Double = 0.10) {
        previousPose = lastEvaluatedPose
        blendProgress = 0.0
        activeBlendDuration = blendDuration
        currentClip = newClip
        clipTime = 0.0
    }

    private func recordMotionSample(position: CGPoint, speed: Double) {
        motionSamples.append(MotionSample(time: clock, position: position, speed: speed))
        let cutoff = clock - 0.62
        while let first = motionSamples.first, first.time < cutoff {
            motionSamples.removeFirst()
        }
    }

    /// 3-tier back-and-forth oscillation analyzer:
    /// 1. Frantic high-speed shake -> `Spin and fall` (dizzy stars)
    /// 2. Tight gentle rub over cat -> `Purr and turn` (hearts & purring)
    /// 3. Wide medium-fast left-right teasing -> `Fascinated Head-Tracking` (planted body + head tracks cursor -> pounces on stop!)
    private func analyzeOscillationAndShake(dt: Double, rawPointerSpeed: Double) {
        // Check exit condition first if already in fascinated head-tracking mode!
        if isFascinatedTracking {
            if rawPointerSpeed < 48.0 {
                fascinatedStillTimer += dt
            } else {
                fascinatedStillTimer = 0
            }

            let distToCursor = hypot(Double(pointerPosition.x - position.x), Double(pointerPosition.y - position.y))
            // Exit immediately into explosive pounce once cursor stops waving (or leaves far without reversing)!
            if fascinatedStillTimer >= 0.085 || (distToCursor > 360.0 && fascinatedNoReverseTimer > 0.30) {
                isFascinatedTracking = false
                fascinatedStillTimer = 0
                fascinatedNoReverseTimer = 0
                motionSamples.removeAll(keepingCapacity: true)
                perchState = .none
                if distToCursor >= 24.0 {
                    isPouncing = true
                    isRunningMode = true
                    runMomentumHold = 0.28
                    switchClip(to: .run, blendDuration: 0.05)
                }
                return
            }
        }

        guard activeOneShot != .spinAndFall && activeOneShot != .purrAndTurn else { return }
        guard motionSamples.count >= 6 else { return }

        var reversals = 0
        var lastDir: CGVector?
        var totalPath: Double = 0
        var lastStrokeStart = motionSamples[0].position
        var minX = Double(motionSamples[0].position.x)
        var maxX = minX
        var minY = Double(motionSamples[0].position.y)
        var maxY = minY

        for i in 1..<motionSamples.count {
            let prev = motionSamples[i - 1]
            let curr = motionSamples[i]
            let cx = Double(curr.position.x)
            let cy = Double(curr.position.y)
            minX = min(minX, cx); maxX = max(maxX, cx)
            minY = min(minY, cy); maxY = max(maxY, cy)

            let segX = cx - Double(prev.position.x)
            let segY = cy - Double(prev.position.y)
            totalPath += hypot(segX, segY)

            let strokeX = cx - Double(lastStrokeStart.x)
            let strokeY = cy - Double(lastStrokeStart.y)
            let strokeLen = hypot(strokeX, strokeY)
            if strokeLen >= 16.0 {
                let dir = CGVector(dx: strokeX / strokeLen, dy: strokeY / strokeLen)
                if let prevDir = lastDir {
                    let dot = Double(prevDir.dx * dir.dx + prevDir.dy * dir.dy)
                    if dot < -0.45 {
                        reversals += 1
                    }
                }
                lastDir = dir
                lastStrokeStart = curr.position
            }
        }

        if isFascinatedTracking {
            if reversals >= 1 {
                fascinatedNoReverseTimer = 0
            } else {
                fascinatedNoReverseTimer += dt
            }
        }

        let span = max(0.15, motionSamples.last!.time - motionSamples.first!.time)
        let avgSpeed = totalPath / span
        let oscSpan = hypot(maxX - minX, maxY - minY)

        // Tier 3: Vigorous frantic shake -> Spin and fall (can upgrade even out of fascinated watch!)
        if config.reactToShake && shakeCooldown <= 0 && reversals >= 4 && totalPath >= 520.0 && avgSpeed >= 1350.0 {
            shakeCooldown = 2.2
            isFascinatedTracking = false
            isPouncing = false
            stopRollImmediately()
            motionSamples.removeAll(keepingCapacity: true)
            triggerOneShot(.spinAndFall, interruptible: true)
            pendingCues.append(.spinDizzy)
            return
        }

        // Tier 1: Tight small rub over the cat -> Purr and turn
        if config.reactToShake && shakeCooldown <= 0 && !isFascinatedTracking &&
            reversals >= 3 && oscSpan <= 80.0 && totalPath >= 120.0 && totalPath < 520.0 && avgSpeed >= 220.0 {
            shakeCooldown = 2.0
            stopRollImmediately()
            motionSamples.removeAll(keepingCapacity: true)
            triggerOneShot(.purrAndTurn, interruptible: true)
            pendingCues.append(.purr)
            return
        }

        // Tier 2: Wider medium-fast left-right teasing -> Planted Fascinated Head-Tracking (`sheet_G` row 1!)
        if !isFascinatedTracking && shakeCooldown <= 0 && activeOneShot == nil &&
            reversals >= 2 && oscSpan >= 85.0 && avgSpeed >= 360.0 && avgSpeed < 1450.0 {
            isFascinatedTracking = true
            isPouncing = false
            isRunningMode = false
            perchState = .none
            idleDuration = 0
            isDrowsySitting = false
            fascinatedStillTimer = 0
            fascinatedNoReverseTimer = 0
            // Bias planted stance toward viewer-front 3/4 so both golden eyes clearly track left & right!
            if abs(Self.shortestAngleDelta(from: yaw, to: 0)) > 1.35 {
                targetYaw = yaw >= 0 ? 0.35 : -0.35
            }
            switchClip(to: .idle, blendDuration: 0.08)
        }
    }

    // MARK: - Angle Utilities

    public static func wrapAngle(_ angle: Double) -> Double {
        var a = angle.truncatingRemainder(dividingBy: .pi * 2.0)
        if a > .pi { a -= .pi * 2.0 }
        if a < -.pi { a += .pi * 2.0 }
        return a
    }

    public static func shortestAngleDelta(from: Double, to: Double) -> Double {
        wrapAngle(to - from)
    }
}

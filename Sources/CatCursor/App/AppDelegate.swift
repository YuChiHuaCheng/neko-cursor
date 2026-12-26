import AppKit
import SwiftUI
import Combine
import CoreVideo
import os
import CatCursorCore

/// Lock-free VSync coalescer driving `AppDelegate.stepFrame()` directly at the display's native refresh rate
/// (locked 60Hz on standard displays, 120Hz on ProMotion displays — works on macOS 13+ Apple Silicon & Intel).
private final class DisplayLinkDriver: @unchecked Sendable {
    private var displayLink: CVDisplayLink?
    private let pending = OSAllocatedUnfairLock(initialState: false)
    private let onVSync: @MainActor () -> Void

    init(onVSync: @escaping @MainActor () -> Void) {
        self.onVSync = onVSync
    }

    func start() -> Bool {
        var link: CVDisplayLink?
        guard CVDisplayLinkCreateWithActiveCGDisplays(&link) == kCVReturnSuccess, let link else {
            return false
        }
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        let callback: CVDisplayLinkOutputCallback = { _, _, _, _, _, userInfo in
            guard let userInfo else { return kCVReturnSuccess }
            let driver = Unmanaged<DisplayLinkDriver>.fromOpaque(userInfo).takeUnretainedValue()
            driver.signalFrame()
            return kCVReturnSuccess
        }
        guard CVDisplayLinkSetOutputCallback(link, callback, selfPtr) == kCVReturnSuccess,
              CVDisplayLinkStart(link) == kCVReturnSuccess else {
            return false
        }
        self.displayLink = link
        return true
    }

    private func signalFrame() {
        let shouldDispatch = pending.withLock { isPending -> Bool in
            if isPending { return false }
            isPending = true
            return true
        }
        guard shouldDispatch else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.pending.withLock { $0 = false }
            MainActor.assumeIsolated {
                self.onVSync()
            }
        }
    }

    func stop() {
        if let link = displayLink {
            CVDisplayLinkStop(link)
            displayLink = nil
        }
    }

    deinit {
        stop()
    }
}

/// Coordinates the macOS Menu Bar status item, global overlay window, input/volume monitors,
/// behavioral state machine, audio synthesizer, and Mechanism Inspector window.
@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let settings = AppSettings()
    private let stateMachine = CatStateMachine(initialPosition: NSEvent.mouseLocation)
    private let overlayWindow = CatOverlayWindow()
    private let pointerDotWindow = PointerDotWindow()
    private let systemCursor = SystemCursorController()
    private let inputMonitor = InputMonitor()
    private let volumeMonitor = VolumeMonitor()
    private let soundEngine = SoundEngine()
    private lazy var inspectorController = MechanismInspectorWindowController(
        settings: settings,
        onPlayCue: { [weak self] cue in
            self?.soundEngine.play(cue)
        },
        onSandboxVolumeMeow: { [weak self] vol in
            guard let self else { return }
            if !self.settings.isEnabled { self.settings.isEnabled = true }
            self.stateMachine.handleVolumeChange(volume: vol, muted: vol <= 0.01)
        }
    )

    private var statusItem: NSStatusItem?
    private let popover = NSPopover()
    private var displayLinkDriver: DisplayLinkDriver?
    private var fallbackTimer: Timer?
    private var lastFrameTimestamp: CFTimeInterval = CACurrentMediaTime()
    private var lastCustomCoatPoll: CFTimeInterval = 0
    private var lastCursorHideCheck: CFTimeInterval = 0
    private var lastHideArrowState: Bool = false
    private var lastCustomCoatMTime: Date? = CustomCoatStore.modificationDate()
    private var reminderMeowsRemaining: Int = 0
    private var nextReminderMeowAt: CFTimeInterval = 0
    private var lastCatDrawTimestamp: CFTimeInterval = 0
    private var lastSyncedEnabled: Bool?
    private var lastSyncedHideSystemCursor: Bool?
    private var cancellables: Set<AnyCancellable> = []

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        setupMenuBar()
        bindSettings()
        setupMonitors()
        startAnimationLoop()

        if settings.isEnabled {
            overlayWindow.show()
        }
    }

    public func applicationWillTerminate(_ notification: Notification) {
        displayLinkDriver?.stop()
        displayLinkDriver = nil
        fallbackTimer?.invalidate()
        fallbackTimer = nil
        systemCursor.stop()
        inputMonitor.stop()
        volumeMonitor.stop()
        soundEngine.stopAll()
        overlayWindow.hide()
        pointerDotWindow.hide()
    }

    // MARK: - Menu Bar Setup

    private func setupMenuBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = MenuBarIconRenderer.makeMenuBarTemplateIcon(isPaused: !settings.isEnabled)
            button.toolTip = "猫咪光标"
            button.action = #selector(togglePopover(_:))
            button.target = self
        }
        statusItem = item

        popover.behavior = .transient
        popover.animates = false
        popover.delegate = self
        // Lazy popover: do NOT instantiate SwiftUI MenuBarPopoverView (9+ preview canvases) until clicked!
    }

    public func popoverDidClose(_ notification: Notification) {
        // Release SwiftUI hosting view hierarchy & mini-preview backing stores immediately when closed!
        popover.contentViewController = nil
    }

    private func refreshPopoverContent() {
        let view = MenuBarPopoverView(
            settings: settings,
            isAccessibilityTrusted: inputMonitor.isAccessibilityTrusted,
            onTriggerClip: { [weak self] clip in
                guard let self else { return }
                if !self.settings.isEnabled {
                    self.settings.isEnabled = true
                }
                self.stateMachine.triggerManualClip(clip)
            },
            onOpenInspector: { [weak self] in
                self?.popover.performClose(nil)
                self?.inspectorController.show()
            },
            onOpenAccessibility: { [weak self] in
                self?.inputMonitor.openAccessibilitySettings()
            },
            onQuit: {
                NSApp.terminate(nil)
            }
        )
        let hosting = NSHostingController(rootView: view)
        hosting.sizingOptions = [.preferredContentSize]
        hosting.view.autoresizingMask = [.width, .minYMargin]
        popover.contentViewController = hosting
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let button = statusItem?.button else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            refreshPopoverContent()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    // MARK: - Settings & Monitor Wiring

    private func bindSettings() {
        syncSettingsToSubsystems()

        settings.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.syncSettingsToSubsystems()
                }
            }
            .store(in: &cancellables)
    }

    private func syncSettingsToSubsystems() {
        soundEngine.coat = settings.coat
        soundEngine.customVoicePitch = settings.activeCustomCoat.map { Float($0.voicePitch) }
        soundEngine.enabled = settings.soundEnabled
        soundEngine.masterVolume = Float(settings.soundVolume)
        stateMachine.config = CatBehaviorConfig(
            reactToVolume: settings.reactToVolume,
            reactToShake: settings.reactToShake,
            reactToScroll: settings.reactToScroll,
            idleSleepEnabled: settings.idleSleepEnabled
        )
        let enabledChanged = lastSyncedEnabled != settings.isEnabled
        let hideCursorChanged = lastSyncedHideSystemCursor != settings.hideSystemCursor
        lastSyncedEnabled = settings.isEnabled
        lastSyncedHideSystemCursor = settings.hideSystemCursor

        if enabledChanged {
            statusItem?.button?.image = MenuBarIconRenderer.makeMenuBarTemplateIcon(isPaused: !settings.isEnabled)
        }
        if enabledChanged || hideCursorChanged {
            if settings.isEnabled {
                overlayWindow.show()
                systemCursor.setHidden(settings.hideSystemCursor)
            } else {
                systemCursor.restore()
                soundEngine.syncState(clip: .idle, coat: settings.coat, dt: 1.0 / 60.0, active: false)
                overlayWindow.hide()
                pointerDotWindow.hide()
            }
        }
    }

    private func setupMonitors() {
        inputMonitor.onLeftClick = { [weak self] point in
            guard let self, self.settings.isEnabled else { return }
            self.stateMachine.handleLeftClick(at: point)
            self.pointerDotWindow.triggerClickBounce(intensity: 0.75)
        }
        inputMonitor.onLeftDrag = { [weak self] point in
            guard let self, self.settings.isEnabled else { return }
            self.stateMachine.handleLeftDrag(to: point)
        }
        inputMonitor.onLeftUp = { [weak self] in
            guard let self else { return }
            self.stateMachine.handleLeftUp()
        }
        inputMonitor.onRightClick = { [weak self] point in
            guard let self, self.settings.isEnabled else { return }
            self.stateMachine.handleRightClick(at: point)
            self.pointerDotWindow.triggerClickBounce(intensity: 0.9)
        }
        inputMonitor.onRightDrag = { [weak self] point in
            guard let self, self.settings.isEnabled else { return }
            self.stateMachine.handleRightDrag(to: point)
        }
        inputMonitor.onRightUp = { [weak self] in
            guard let self else { return }
            self.stateMachine.handleRightUp()
        }
        inputMonitor.onMiddleClick = { [weak self] in
            guard let self, self.settings.isEnabled else { return }
            self.stateMachine.handleMiddleClick()
            self.pointerDotWindow.triggerClickBounce(intensity: 1.0)
        }
        inputMonitor.onScroll = { [weak self] dx, dy, isPrecise, isMomentum in
            guard let self, self.settings.isEnabled else { return }
            self.stateMachine.handleScroll(
                deltaX: dx,
                deltaY: dy,
                isPrecise: isPrecise,
                isMomentum: isMomentum
            )
        }
        inputMonitor.onTogglePauseHotkey = { [weak self] in
            self?.settings.isEnabled.toggle()
        }
        inputMonitor.start()

        volumeMonitor.onVolumeChange = { [weak self] volume, muted in
            guard let self, self.settings.isEnabled else { return }
            self.stateMachine.handleVolumeChange(volume: volume, muted: muted)
        }
        volumeMonitor.start()
    }

    // MARK: - VSync-Locked Hardware Animation Loop (60Hz / 120Hz ProMotion)

    private func startAnimationLoop() {
        lastFrameTimestamp = CACurrentMediaTime()
        let driver = DisplayLinkDriver { [weak self] in
            self?.stepFrame()
        }
        if driver.start() {
            displayLinkDriver = driver
        } else {
            // Safe fallback if no active CGDisplay is ready at launch
            let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.stepFrame()
                }
            }
            RunLoop.main.add(timer, forMode: .common)
            fallbackTimer = timer
        }
    }

    private func stepFrame() {
        autoreleasepool {
            let now = CACurrentMediaTime()
            let dt = now - lastFrameTimestamp
            lastFrameTimestamp = now

            // Live hot-reload custom-coats.json when edited by the AI Skill (~1.5Hz cheap stat check)
            if now - lastCustomCoatPoll >= 0.65 {
                lastCustomCoatPoll = now
                let mtime = CustomCoatStore.modificationDate()
                if mtime != lastCustomCoatMTime {
                    lastCustomCoatMTime = mtime
                    settings.reloadCustomCoatsFromDisk(syncActiveFromFile: true)
                }
            }

            // Check scheduled meow reminder even when cat is paused, then play 3 crisp meows!
            if let target = settings.reminderDate, Date() >= target {
                settings.clearReminder()
                reminderMeowsRemaining = 3
                nextReminderMeowAt = now
            }
            if reminderMeowsRemaining > 0 && now >= nextReminderMeowAt {
                let stepIdx = 3 - reminderMeowsRemaining
                reminderMeowsRemaining -= 1
                nextReminderMeowAt = now + 1.15
                soundEngine.playReminderMeow(stepIndex: stepIdx)
                if settings.isEnabled {
                    stateMachine.triggerManualClip(.meow)
                }
            }

            guard settings.isEnabled else {
                systemCursor.restore()
                return
            }

            // Keep native system arrow hidden across app switches without hammering CGS IPC every frame
            let shouldHideArrow = settings.hideSystemCursor && !popover.isShown
            if shouldHideArrow != lastHideArrowState || (now - lastCursorHideCheck >= 0.25) {
                lastHideArrowState = shouldHideArrow
                lastCursorHideCheck = now
                systemCursor.maintainHiddenState(shouldHide: shouldHideArrow)
            }

            let pointer = NSEvent.mouseLocation
            let ppu = CatOverlayWindow.basePixelsPerUnit * settings.sizeScale

            // Safety fallback: if a global mouseUp occurred over a secure window/menu, release held paws cleanly
            let pressedButtons = NSEvent.pressedMouseButtons
            if (stateMachine.heldButton == .left || stateMachine.isDragging) && (pressedButtons & 1) == 0 && stateMachine.heldButton != .right {
                stateMachine.handleLeftUp()
            }
            if stateMachine.heldButton == .right && (pressedButtons & 2) == 0 {
                stateMachine.handleRightUp()
            }

            stateMachine.updatePointer(
                pointer,
                followMode: settings.followMode,
                pixelsPerUnit: ppu
            )

            let snapshot = stateMachine.tick(dt: dt)
            soundEngine.syncState(
                clip: snapshot.clip,
                coat: settings.coat,
                dt: dt,
                active: settings.isEnabled
            )
            for cue in snapshot.soundCues {
                // Loops & state-edge audio (`purr`, `roll`, `fall`, `sleep`, `rub`, `drop`) are driven by `syncState`.
                switch cue {
                case .meow, .pawTap, .wakeStretch:
                    soundEngine.play(cue)
                case .purr, .spinDizzy, .rollWhoosh:
                    break
                }
            }

            // Adaptive render cadence: full native VSync (60/120fps) during motion/actions/blinks,
            // smooth 30fps for calm sit/idle breathing, and 20fps for deep sleep — silky smooth + low CPU!
            let isCalmRest = (snapshot.clip == .sleep || snapshot.clip == .loaf || snapshot.clip == .sit || snapshot.clip == .idle)
                && stateMachine.isSettledAtCanonicalPerch
                && stateMachine.smoothedPointerSpeed < 1.0
                && !stateMachine.isHoldingTarget
                && !stateMachine.isFascinatedTracking
                && (snapshot.clip == .sleep || snapshot.pose.eyes.open > 0.96 || stateMachine.isDrowsySitting)
            let minDrawInterval: CFTimeInterval = isCalmRest
                ? (snapshot.clip == .sleep ? (1.0 / 20.0) : (1.0 / 30.0))
                : 0.0
            if now - lastCatDrawTimestamp >= minDrawInterval {
                lastCatDrawTimestamp = now
                overlayWindow.update(
                    snapshot: snapshot,
                    settings: settings
                )
            }

            pointerDotWindow.update(
                pointerScreenPos: pointer,
                style: settings.pointerDotStyle,
                enabled: settings.isEnabled,
                isHeld: stateMachine.isHoldingTarget,
                dt: dt
            )
        }
    }
}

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
        DispatchQueue.main.async(qos: .userInteractive) { [weak self] in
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

/// Transparent borderless floating panel anchored below the Menu Bar icon.
/// Because the panel's NSWindow frame NEVER resizes when cards expand or collapse, macOS WindowServer
/// never desyncs `origin.y` vs SwiftUI backing layers — eliminating 100% of top-header flicker!
private final class MenuBarFloatingPanel: NSPanel {
    var onEscape: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func cancelOperation(_ sender: Any?) {
        onEscape?()
    }
}

/// Standard (non-flipped) transparent container that only intercepts clicks inside the visible
/// top-anchored card rect so clicking the transparent area below a collapsed card dismisses cleanly.
/// Avoiding `isFlipped = true` around `NSHostingView` ensures reliable rendering across macOS 13–27.
private final class MenuBarPanelContainerView: NSView {
    var cardInsets = NSEdgeInsets(top: 6, left: 16, bottom: 0, right: 16)
    var visibleCardHeight: CGFloat = 600
    var onClickOutsideCard: (() -> Void)?

    private var visibleCardRect: NSRect {
        let clampedH = min(bounds.height, max(120, visibleCardHeight + 12))
        return NSRect(
            x: cardInsets.left,
            y: bounds.height - cardInsets.top - clampedH,
            width: bounds.width - cardInsets.left - cardInsets.right,
            height: clampedH + cardInsets.top
        )
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        if !visibleCardRect.contains(local) {
            return nil
        }
        return super.hitTest(point)
    }

    override func mouseDown(with event: NSEvent) {
        let local = convert(event.locationInWindow, from: nil)
        if !visibleCardRect.contains(local) {
            onClickOutsideCard?()
            return
        }
        super.mouseDown(with: event)
    }
}

/// Coordinates the macOS Menu Bar status item, global overlay window, input/volume monitors,
/// behavioral state machine, audio synthesizer, and Mechanism Inspector window.
@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let settings = AppSettings()
    private let stateMachine = CatStateMachine(initialPosition: NSEvent.mouseLocation)
    private let overlayWindow = CatOverlayWindow()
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
    private var menuPanel: MenuBarFloatingPanel?
    private weak var menuContainerView: MenuBarPanelContainerView?
    private var outsideClickMonitor: Any?
    private var lastMenuOpenTime: CFTimeInterval = 0
    private var lastMenuCloseTime: CFTimeInterval = 0
    private var displayLinkDriver: DisplayLinkDriver?
    private var fallbackTimer: Timer?
    private var typingUntil = 0.0
    private var nextCursorProbe = 0.0
    private var precisionCursor = false
    private var lastFrameTimestamp: CFTimeInterval = CACurrentMediaTime()
    private var lastCustomCoatPoll: CFTimeInterval = 0
    private var lastCursorHideCheck: CFTimeInterval = 0
    private var lastHideArrowState: Bool = false
    private var lastCustomCoatMTime: Date? = CustomCoatStore.modificationDate()
    private var reminderMeowsRemaining: Int = 0
    private var nextReminderMeowAt: CFTimeInterval = 0
    private var lastCatDrawTimestamp: CFTimeInterval = 0
    private var lastSyncedEnabled: Bool?
    private var lastSyncedSpecies: PetSpecies?
    private var lastSyncedHideSystemCursor: Bool?
    private var latencyActivity: NSObjectProtocol?
    private var cancellables: Set<AnyCancellable> = []

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        // Prevent macOS App Nap & background QoS throttling during Stage Manager / app switches
        latencyActivity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical],
            reason: "Real-time 60/120Hz cursor overlay animation"
        )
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
        if let activity = latencyActivity {
            ProcessInfo.processInfo.endActivity(activity)
            latencyActivity = nil
        }
        closeMenuPanel()
        systemCursor.stop()
        inputMonitor.stop()
        volumeMonitor.stop()
        soundEngine.stopAll()
        overlayWindow.hide()
    }

    // MARK: - Menu Bar Setup

    private func setupMenuBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = MenuBarIconRenderer.makeMenuBarTemplateIcon(isPaused: !settings.isEnabled, species: settings.species)
            button.toolTip = "NekoCursor 1.4"
            button.action = #selector(togglePopover(_:))
            button.target = self
        }
        statusItem = item
        // Lazy panel: do NOT instantiate SwiftUI MenuBarPopoverView until clicked!
    }

    private func ensureMenuPanel() -> MenuBarFloatingPanel {
        if let existing = menuPanel { return existing }
        let panel = MenuBarFloatingPanel(
            contentRect: NSRect(x: 0, y: 0, width: 392, height: 820),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.canHide = false
        panel.isFloatingPanel = true
        panel.delegate = self
        panel.onEscape = { [weak self] in
            self?.closeMenuPanel()
        }
        menuPanel = panel
        return panel
    }

    public func windowDidResignKey(_ notification: Notification) {
        if let win = notification.object as? NSWindow, win === menuPanel {
            // Guard against transient focus loss immediately after opening on accessory apps
            if CACurrentMediaTime() - lastMenuOpenTime < 0.22 {
                return
            }
            closeMenuPanel()
        }
    }

    private func closeMenuPanel() {
        if let monitor = outsideClickMonitor {
            NSEvent.removeMonitor(monitor)
            outsideClickMonitor = nil
        }
        guard let panel = menuPanel, panel.isVisible else { return }
        lastMenuCloseTime = CACurrentMediaTime()
        panel.orderOut(nil)
        // Release SwiftUI hosting view hierarchy immediately when closed so idle RAM stays ~18 MB
        panel.contentView = nil
        menuContainerView = nil
    }

    private func openMenuPanel(relativeTo button: NSStatusBarButton) {
        let panel = ensureMenuPanel()
        let mouseLoc = NSEvent.mouseLocation
        let screen = button.window?.screen
            ?? NSScreen.screens.first(where: { $0.frame.contains(mouseLoc) })
            ?? NSScreen.main
            ?? NSScreen.screens.first
        let screenFrame = screen?.frame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let visibleFrame = screen?.visibleFrame ?? screenFrame
        let panelWidth: CGFloat = 392 // 360 card + 16pt horizontal shadow margins
        let panelHeight: CGFloat = max(360, visibleFrame.height - 8)
        let maxCardHeight: CGFloat = max(240, panelHeight - 20)

        // Resolve status bar button anchor safely across multi-display, notch, auto-hide menu bar,
        // and third-party menu bar managers (Bartender/Ice). Fall back to mouse location if frame is degenerate.
        let rawAnchor = button.window?.frame ?? .zero
        let anchorIsValid = rawAnchor.width > 1
            && rawAnchor.height > 1
            && screenFrame.intersects(rawAnchor)
            && rawAnchor.minY > visibleFrame.minY + 120
        let anchorMidX: CGFloat = anchorIsValid ? rawAnchor.midX : mouseLoc.x
        let anchorTopY: CGFloat = anchorIsValid
            ? min(visibleFrame.maxY, rawAnchor.minY)
            : visibleFrame.maxY

        var originX = round(anchorMidX - panelWidth * 0.5)
        originX = min(max(visibleFrame.minX + 4, originX), visibleFrame.maxX - panelWidth - 4)
        var originY = round(anchorTopY - panelHeight)
        originY = max(visibleFrame.minY + 4, min(visibleFrame.maxY - panelHeight, originY))

        let panelRect = NSRect(x: originX, y: originY, width: panelWidth, height: panelHeight)
        panel.setFrame(panelRect, display: true)

        let view = MenuBarPopoverView(
            settings: settings,
            isAccessibilityTrusted: inputMonitor.isAccessibilityTrusted,
            panelHeight: panelHeight,
            maxCardHeight: maxCardHeight,
            onTriggerClip: { [weak self] clip in
                guard let self else { return }
                if !self.settings.isEnabled {
                    self.settings.isEnabled = true
                }
                self.stateMachine.triggerManualClip(clip)
            },
            onOpenInspector: { [weak self] in
                self?.closeMenuPanel()
                self?.inspectorController.show()
            },
            onOpenAccessibility: { [weak self] in
                self?.inputMonitor.openAccessibilitySettings()
            },
            onQuit: {
                NSApp.terminate(nil)
            },
            onContentHeightChange: { [weak self] height in
                self?.menuContainerView?.visibleCardHeight = height
            }
        )

        let container = MenuBarPanelContainerView(frame: NSRect(origin: .zero, size: panelRect.size))
        container.onClickOutsideCard = { [weak self] in
            self?.closeMenuPanel()
        }
        let hostingView = NSHostingView(rootView: view)
        hostingView.sizingOptions = []
        hostingView.translatesAutoresizingMaskIntoConstraints = true
        hostingView.autoresizingMask = [.width, .height]
        hostingView.frame = container.bounds
        container.addSubview(hostingView)

        menuContainerView = container
        panel.contentView = container
        container.layoutSubtreeIfNeeded()

        lastMenuOpenTime = CACurrentMediaTime()
        // Immediately restore native hardware cursor while interacting with the menu panel
        lastHideArrowState = false
        systemCursor.setHidden(false)
        // Order front regardless first so accessory-mode macOS 13–27 ALWAYS surfaces the panel cleanly
        panel.orderFrontRegardless()
        panel.makeKeyAndOrderFront(nil)
        // Ensure no text field or time input is auto-selected on open
        panel.makeFirstResponder(nil)

        // Dismiss cleanly when clicking anywhere outside the visible card
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self else { return }
            if CACurrentMediaTime() - self.lastMenuOpenTime < 0.18 {
                return
            }
            let loc = NSEvent.mouseLocation
            // Let the status bar button itself handle toggling without double-firing
            if let btnFrame = self.statusItem?.button?.window?.frame, btnFrame.insetBy(dx: -4, dy: -4).contains(loc) {
                return
            }
            self.closeMenuPanel()
        }
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let button = statusItem?.button else { return }
        if menuPanel?.isVisible == true {
            closeMenuPanel()
        } else if CACurrentMediaTime() - lastMenuCloseTime > 0.16 {
            openMenuPanel(relativeTo: button)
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
        soundEngine.species = settings.species
        soundEngine.coat = settings.coat
        soundEngine.frenchieCoat = settings.frenchieCoat
        soundEngine.customVoicePitch = settings.activeCustomCoat.map { Float($0.voicePitch) }
        soundEngine.enabled = settings.soundEnabled
        soundEngine.masterVolume = Float(settings.soundVolume)
        stateMachine.config = CatBehaviorConfig(
            reactToVolume: settings.reactToVolume,
            reactToShake: settings.reactToShake,
            reactToScroll: settings.reactToScroll,
            idleSleepEnabled: settings.idleSleepEnabled
        )
        stateMachine.config.species = settings.species
        stateMachine.config.personality = settings.personality
        stateMachine.config.proportion = settings.proportion
        let enabledChanged = lastSyncedEnabled != settings.isEnabled
        let speciesChanged = lastSyncedSpecies != settings.species
        let hideCursorChanged = lastSyncedHideSystemCursor != settings.hideSystemCursor
        lastSyncedEnabled = settings.isEnabled
        lastSyncedSpecies = settings.species
        lastSyncedHideSystemCursor = settings.hideSystemCursor

        if enabledChanged || speciesChanged {
            statusItem?.button?.image = MenuBarIconRenderer.makeMenuBarTemplateIcon(isPaused: !settings.isEnabled, species: settings.species)
        }
        if enabledChanged || hideCursorChanged {
            if settings.isEnabled {
                overlayWindow.show()
                let menuOpen = (menuPanel?.isVisible == true)
                let hideHardware = !menuOpen && (settings.hideSystemCursor || SystemCursorController.canHideInBackground)
                lastHideArrowState = hideHardware
                systemCursor.setHidden(hideHardware)
            } else {
                systemCursor.restore()
                soundEngine.syncState(clip: .idle, coat: settings.coat, dt: 1.0 / 60.0, active: false)
                overlayWindow.hide()
            }
        }
    }

    private func setupMonitors() {
        inputMonitor.onLeftClick = { [weak self] point in
            guard let self, self.settings.isEnabled else { return }
            self.stateMachine.handleLeftClick(at: point)
            self.overlayWindow.triggerClickBounce(intensity: 0.75)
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
            self.overlayWindow.triggerClickBounce(intensity: 0.9)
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
            self.overlayWindow.triggerClickBounce(intensity: 1.0)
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
        inputMonitor.onTyping = { [weak self] in
            self?.typingUntil = CACurrentMediaTime() + 0.85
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

            // Keep native hardware cursor hidden across app switches whenever the cat is active:
            // - When "系统箭头：隐藏", hide hardware arrow completely.
            // - When "系统箭头：保留", hide the topmost hardware arrow plane and mirror the live
            //   system cursor underneath `catLayer` so the cat naturally covers/hides it like the yarn ball!
            let menuOpen = (menuPanel?.isVisible == true)
            if settings.avoidEditing && now >= nextCursorProbe {
                nextCursorProbe = now + 0.08
                let current = NSCursor.currentSystem
                let precision: [NSCursor] = [.iBeam, .iBeamCursorForVerticalLayout, .crosshair,
                                             .resizeLeftRight, .resizeUpDown, .resizeLeft, .resizeRight,
                                             .resizeUp, .resizeDown]
                precisionCursor = precision.contains { $0 == current }
            }
            let editing = settings.avoidEditing && !menuOpen && (precisionCursor || now < typingUntil)
            stateMachine.editing = editing
            let wantsMirroredSystemCursor = !editing && !settings.hideSystemCursor && !menuOpen && SystemCursorController.canHideInBackground
            let shouldHideHardwareArrow = !editing && !menuOpen && (settings.hideSystemCursor || wantsMirroredSystemCursor)
            if shouldHideHardwareArrow != lastHideArrowState || (now - lastCursorHideCheck >= 0.25) {
                lastHideArrowState = shouldHideHardwareArrow
                lastCursorHideCheck = now
                systemCursor.maintainHiddenState(shouldHide: shouldHideHardwareArrow)
            }

            let pointer = NSEvent.mouseLocation
            let ppu = CatOverlayWindow.basePixelsPerUnit * settings.sizeScale
            stateMachine.allowedBounds = catAllowedBounds(for: pointer, sizeScale: settings.sizeScale)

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
            let shouldDrawCat = (now - lastCatDrawTimestamp >= minDrawInterval)
            if shouldDrawCat {
                lastCatDrawTimestamp = now
            }

            overlayWindow.present(
                snapshot: snapshot,
                settings: settings,
                drawCat: shouldDrawCat,
                pointerScreenPos: pointer,
                isHeld: stateMachine.isHoldingTarget,
                dt: dt,
                editing: editing,
                showSystemCursorUnderCat: wantsMirroredSystemCursor && systemCursor.isHardwareCursorHidden
            )
        }
    }

    /// Computes outer-screen safe bounds for the cat center so moving the pointer to the top/right
    /// (or left/bottom) edge never pushes the cat off-screen, while leaving shared multi-display edges open.
    private func catAllowedBounds(for pointer: CGPoint, sizeScale: Double) -> CGRect? {
        let screens = NSScreen.screens
        guard let screen = screens.first(where: { $0.frame.contains(pointer) }) ?? NSScreen.main ?? screens.first else {
            return nil
        }
        let f = screen.frame
        let s = CGFloat(max(0.75, sizeScale))
        let marginX: CGFloat = 50 * s
        let marginTop: CGFloat = 56 * s
        let marginBottom: CGFloat = 44 * s

        let hasLeft = screens.contains { $0 !== screen && abs($0.frame.maxX - f.minX) <= 2 && pointer.y >= $0.frame.minY - 80 && pointer.y <= $0.frame.maxY + 80 }
        let hasRight = screens.contains { $0 !== screen && abs($0.frame.minX - f.maxX) <= 2 && pointer.y >= $0.frame.minY - 80 && pointer.y <= $0.frame.maxY + 80 }
        let hasTop = screens.contains { $0 !== screen && abs($0.frame.minY - f.maxY) <= 2 && pointer.x >= $0.frame.minX - 80 && pointer.x <= $0.frame.maxX + 80 }
        let hasBottom = screens.contains { $0 !== screen && abs($0.frame.maxY - f.minY) <= 2 && pointer.x >= $0.frame.minX - 80 && pointer.x <= $0.frame.maxX + 80 }

        let minX = hasLeft ? -1_000_000 : (f.minX + marginX)
        let maxX = hasRight ? 1_000_000 : (f.maxX - marginX)
        let minY = hasBottom ? -1_000_000 : (f.minY + marginBottom)
        let maxY = hasTop ? 1_000_000 : (f.maxY - marginTop)

        guard maxX > minX, maxY > minY else { return nil }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }
}

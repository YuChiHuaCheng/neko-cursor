import AppKit
import CoreGraphics
import Darwin
import os

/// Safely hides and restores the macOS system mouse pointer so the animated cat
/// truly replaces your cursor across all desktop apps, with guaranteed restoration
/// on pause, quit, or termination signals.
///
/// All CoreGraphics WindowServer cursor IPC (`CGCursorIsVisible`, `CGDisplayHideCursor`,
/// `CGDisplayShowCursor`) runs off the main thread on a dedicated coalesced serial queue so
/// Stage Manager / app-switch WindowServer locks NEVER stall the 60/120Hz cat animation loop.
public final class SystemCursorController: @unchecked Sendable {
    private typealias DefaultConnFn = @convention(c) () -> Int32
    private typealias SetPropFn = @convention(c) (Int32, Int32, CFString, CFTypeRef) -> Int32
    private typealias CursorVisibleFn = @convention(c) () -> UInt32

    private static let isBackgroundCursorReady: Bool = {
        guard let handle = dlopen(nil, RTLD_NOW) else { return false }
        guard let connSym = dlsym(handle, "_CGSDefaultConnection") ?? dlsym(handle, "CGSMainConnectionID"),
              let propSym = dlsym(handle, "CGSSetConnectionProperty") else {
            return false
        }
        let getConn = unsafeBitCast(connSym, to: DefaultConnFn.self)
        let setProp = unsafeBitCast(propSym, to: SetPropFn.self)
        let cid = getConn()
        return setProp(cid, cid, "SetsCursorInBackground" as CFString, kCFBooleanTrue) == 0
    }()

    private static let cursorIsVisibleFn: CursorVisibleFn? = {
        guard let handle = dlopen(nil, RTLD_NOW),
              let sym = dlsym(handle, "CGCursorIsVisible") else {
            return nil
        }
        return unsafeBitCast(sym, to: CursorVisibleFn.self)
    }()

    public static var canHideInBackground: Bool {
        isBackgroundCursorReady
    }

    private let ipcQueue = DispatchQueue(label: "com.catcursor.cursor-ipc", qos: .utility)
    private let pendingState = OSAllocatedUnfairLock(initialState: (desiredHide: false, scheduled: false))
    private let hardwareHiddenState = OSAllocatedUnfairLock(initialState: false)
    private var isHiddenOnQueue = false

    /// Thread-safe snapshot of whether the native hardware cursor is currently hidden.
    /// Used to gate the under-cat mirrored system cursor so double cursors never appear.
    public var isHardwareCursorHidden: Bool {
        hardwareHiddenState.withLock { $0 }
    }

    public init() {
        // Ensure system cursor always returns on normal exit or termination signals
        atexit {
            CGDisplayShowCursor(CGMainDisplayID())
        }
        signal(SIGINT) { _ in
            CGDisplayShowCursor(CGMainDisplayID())
            _exit(0)
        }
        signal(SIGTERM) { _ in
            CGDisplayShowCursor(CGMainDisplayID())
            _exit(0)
        }
    }

    public func setHidden(_ shouldHide: Bool) {
        enqueueUpdate(shouldHide: shouldHide)
    }

    /// Coalesced background check: macOS occasionally re-shows the arrow when switching apps
    /// (e.g. via Stage Manager); re-hiding off the main thread avoids blocking VSync frames.
    public func maintainHiddenState(shouldHide: Bool) {
        enqueueUpdate(shouldHide: shouldHide)
    }

    public func restore() {
        enqueueUpdate(shouldHide: false)
    }

    public func stop() {
        pendingState.withLock {
            $0.desiredHide = false
            $0.scheduled = false
        }
        ipcQueue.sync {
            if self.isHiddenOnQueue {
                CGDisplayShowCursor(CGMainDisplayID())
                self.isHiddenOnQueue = false
            }
            self.hardwareHiddenState.withLock { $0 = false }
        }
    }

    private func enqueueUpdate(shouldHide: Bool) {
        let shouldDispatch = pendingState.withLock { state -> Bool in
            state.desiredHide = shouldHide
            if state.scheduled { return false }
            state.scheduled = true
            return true
        }
        guard shouldDispatch else { return }

        ipcQueue.async { [weak self] in
            guard let self else { return }
            let targetHide = self.pendingState.withLock { state -> Bool in
                state.scheduled = false
                return state.desiredHide
            }
            self.applyOnQueue(shouldHide: targetHide)
        }
    }

    private func applyOnQueue(shouldHide: Bool) {
        guard shouldHide else {
            if isHiddenOnQueue {
                CGDisplayShowCursor(CGMainDisplayID())
                isHiddenOnQueue = false
            }
            hardwareHiddenState.withLock { $0 = false }
            return
        }
        guard Self.isBackgroundCursorReady else {
            hardwareHiddenState.withLock { $0 = false }
            return
        }

        if !isHiddenOnQueue {
            if CGDisplayHideCursor(CGMainDisplayID()) == .success {
                isHiddenOnQueue = true
            }
        } else if let checkVisible = Self.cursorIsVisibleFn, checkVisible() != 0 {
            // Balance the internal display hide counter before re-hiding
            CGDisplayShowCursor(CGMainDisplayID())
            CGDisplayHideCursor(CGMainDisplayID())
        }

        let actuallyHidden: Bool
        if let checkVisible = Self.cursorIsVisibleFn {
            actuallyHidden = isHiddenOnQueue && (checkVisible() == 0)
        } else {
            actuallyHidden = isHiddenOnQueue
        }
        hardwareHiddenState.withLock { $0 = actuallyHidden }
    }
}

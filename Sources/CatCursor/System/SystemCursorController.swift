import AppKit
import CoreGraphics
import Darwin

/// Safely hides and restores the macOS system mouse pointer so the animated cat
/// truly replaces your cursor across all desktop apps, with guaranteed restoration
/// on pause, quit, or termination signals.
@MainActor
public final class SystemCursorController {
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

    private var isHidden = false
    private var appActivationObserver: NSObjectProtocol?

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
        if shouldHide {
            hideIfNeeded()
        } else {
            restore()
        }
    }

    /// Called at 60Hz when active: macOS occasionally re-shows the arrow when switching apps;
    /// if the system arrow became visible again while we want it hidden, cleanly re-hide it.
    public func maintainHiddenState(shouldHide: Bool) {
        guard shouldHide else {
            if isHidden { restore() }
            return
        }
        guard Self.isBackgroundCursorReady else { return }

        if !isHidden {
            hideIfNeeded()
        } else if let checkVisible = Self.cursorIsVisibleFn, checkVisible() != 0 {
            // Balance the internal display hide counter before re-hiding
            CGDisplayShowCursor(CGMainDisplayID())
            CGDisplayHideCursor(CGMainDisplayID())
        }
    }

    private func hideIfNeeded() {
        guard Self.isBackgroundCursorReady else { return }
        if !isHidden {
            if CGDisplayHideCursor(CGMainDisplayID()) == .success {
                isHidden = true
            }
        }
    }

    public func restore() {
        guard isHidden else { return }
        CGDisplayShowCursor(CGMainDisplayID())
        isHidden = false
    }

    public func stop() {
        if let observer = appActivationObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
            appActivationObserver = nil
        }
        restore()
    }
}

import SwiftUI
import AppKit
import CatCursorCore

/// Editorial Cat cursor design palette tokens matching the visual identity.
public enum CatTheme {
    public static let ground = Color(red: 0.918, green: 0.918, blue: 0.918)     // #eaeaea
    public static let paper = Color(red: 0.965, green: 0.965, blue: 0.953)      // #f6f6f3
    public static let dim = Color(red: 0.863, green: 0.863, blue: 0.851)        // #dcdcd9
    public static let line = Color(red: 0.831, green: 0.831, blue: 0.820)       // #d4d4d1
    public static let ink = Color(red: 0.020, green: 0.020, blue: 0.020)        // #050505
    public static let text = Color(red: 0.298, green: 0.298, blue: 0.290)       // #4c4c4a
    public static let amber = Color(red: 0.914, green: 0.710, blue: 0.227)      // #e9b53a
}

/// Live CoreGraphics cat/frenchie portrait view embedded inside SwiftUI coat swatches and cards.
public struct CatMiniPreview: NSViewRepresentable {
    public var species: PetSpecies = .cat
    public var coat: CatCoat
    public var frenchieCoat: FrenchieCoat = .puppy
    public var customCoat: CustomCatProfile?
    public var face: CatFace = .natural
    public var proportion: CatProportion
    public var furLength: CatFurLength
    public var clip: CatClip
    public var progress: Double
    public var yaw: Double
    public var ppuRatio: Double
    public var showBones: Bool
    public var showPlatform: Bool
    public var activeDirection: Int?

    public init(
        species: PetSpecies = .cat,
        coat: CatCoat,
        frenchieCoat: FrenchieCoat = .puppy,
        customCoat: CustomCatProfile? = nil,
        proportion: CatProportion = .classic,
        face: CatFace = .natural,
        furLength: CatFurLength = .short,
        clip: CatClip = .sit,
        progress: Double = 0.0,
        yaw: Double = -.pi / 4.0,
        ppuRatio: Double = 0.48,
        showBones: Bool = false,
        showPlatform: Bool = false,
        activeDirection: Int? = nil
    ) {
        self.species = species
        self.coat = coat
        self.frenchieCoat = frenchieCoat
        self.customCoat = customCoat
        self.face = face
        self.proportion = proportion
        self.furLength = furLength
        self.clip = clip
        self.progress = progress
        self.yaw = yaw
        self.ppuRatio = ppuRatio
        self.showBones = showBones
        self.showPlatform = showPlatform
        self.activeDirection = activeDirection
    }

    public func makeNSView(context: Context) -> CatStaticCanvasView {
        CatStaticCanvasView()
    }

    public func updateNSView(_ nsView: CatStaticCanvasView, context: Context) {
        let changed =
            nsView.species != species ||
            nsView.coat != coat ||
            nsView.frenchieCoat != frenchieCoat ||
            nsView.customCoat != customCoat ||
            nsView.face != face ||
            nsView.proportion != proportion ||
            nsView.furLength != furLength ||
            nsView.clip != clip ||
            abs(nsView.progress - progress) > 1e-4 ||
            abs(nsView.yaw - yaw) > 1e-4 ||
            abs(nsView.ppuRatio - ppuRatio) > 1e-4 ||
            nsView.showBones != showBones ||
            nsView.showPlatform != showPlatform ||
            nsView.activeDirection != activeDirection

        guard changed else { return }
        nsView.species = species
        nsView.coat = coat
        nsView.frenchieCoat = frenchieCoat
        nsView.customCoat = customCoat
        nsView.face = face
        nsView.proportion = proportion
        nsView.furLength = furLength
        nsView.clip = clip
        nsView.progress = progress
        nsView.yaw = yaw
        nsView.ppuRatio = ppuRatio
        nsView.showBones = showBones
        nsView.showPlatform = showPlatform
        nsView.activeDirection = activeDirection
        nsView.invalidateRenderCache()
    }
}

public final class CatStaticCanvasView: NSView {
    private struct RenderKey: Hashable {
        let species: PetSpecies
        let coat: CatCoat
        let frenchieCoat: FrenchieCoat
        let customCoat: CustomCatProfile?
        let proportion: CatProportion
        let face: CatFace
        let furLength: CatFurLength
        let clip: CatClip
        let progressQ: Int
        let yawQ: Int
        let ppuQ: Int
        let showBones: Bool
        let showPlatform: Bool
        let activeDirection: Int?
        let pw: Int
        let ph: Int
    }

    private static var sharedThumbnailCache: [RenderKey: CGImage] = [:]
    private static var sharedCacheOrder: [RenderKey] = []
    private static let maxCachedThumbnails = 64

    public var species: PetSpecies = .cat
    public var coat: CatCoat = .black
    public var frenchieCoat: FrenchieCoat = .puppy
    public var customCoat: CustomCatProfile? = nil
    public var face: CatFace = .natural
    public var proportion: CatProportion = .classic
    public var furLength: CatFurLength = .short
    public var clip: CatClip = .sit
    public var progress: Double = 0.0
    public var yaw: Double = -.pi / 4.0
    public var ppuRatio: Double = 0.48
    public var showBones: Bool = false
    public var showPlatform: Bool = false
    public var activeDirection: Int?

    private var cachedImage: CGImage?
    private var cachedKey: RenderKey?

    public override var isOpaque: Bool { false }

    public func invalidateRenderCache() {
        cachedImage = nil
        cachedKey = nil
        needsDisplay = true
    }

    private func makeRenderKey(pw: Int, ph: Int) -> RenderKey {
        RenderKey(
            species: species,
            coat: coat,
            frenchieCoat: frenchieCoat,
            customCoat: customCoat,
            proportion: proportion, face: face,
            furLength: furLength,
            clip: clip,
            progressQ: Int((progress * 1000.0).rounded()),
            yawQ: Int((yaw * 1000.0).rounded()),
            ppuQ: Int((ppuRatio * 1000.0).rounded()),
            showBones: showBones,
            showPlatform: showPlatform,
            activeDirection: activeDirection,
            pw: pw,
            ph: ph
        )
    }

    public override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clear(bounds)
        let scale = max(1.0, window?.backingScaleFactor ?? 2.0)
        let pw = max(1, Int(ceil(bounds.width * scale)))
        let ph = max(1, Int(ceil(bounds.height * scale)))
        let key = makeRenderKey(pw: pw, ph: ph)

        if cachedImage == nil || cachedKey != key {
            if let hit = Self.sharedThumbnailCache[key] {
                cachedImage = hit
                cachedKey = key
            } else {
                let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
                if let bctx = CGContext(
                    data: nil,
                    width: pw,
                    height: ph,
                    bitsPerComponent: 8,
                    bytesPerRow: pw * 4,
                    space: cs,
                    bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
                ) {
                    bctx.scaleBy(x: scale, y: scale)
                    let pose = CatAnimations.evaluate(clip: clip, progress: progress, yaw: yaw)
                    let side = Double(min(bounds.width, bounds.height))
                    CatRenderer.draw(
                        in: bctx,
                        rect: bounds,
                        pose: pose,
                        yaw: yaw,
                        pixelsPerUnit: side * ppuRatio,
                        options: CatRenderer.RenderOptions(
                            species: species,
                            coat: coat,
                            frenchieCoat: frenchieCoat,
                            customCoat: customCoat,
                            proportion: proportion, face: face,
                            furLength: furLength,
                            showBones: showBones,
                            showShadow: true,
                            showPlatform: showPlatform,
                            platformActiveDirection: activeDirection
                        )
                    )
                    if let img = bctx.makeImage() {
                        cachedImage = img
                        cachedKey = key
                        // Only cache small menu-bar thumbnails (not large Mechanism Inspector canvases)
                        if pw <= 160 && ph <= 160 {
                            if Self.sharedThumbnailCache[key] == nil {
                                Self.sharedCacheOrder.append(key)
                            }
                            Self.sharedThumbnailCache[key] = img
                            while Self.sharedCacheOrder.count > Self.maxCachedThumbnails {
                                let oldest = Self.sharedCacheOrder.removeFirst()
                                Self.sharedThumbnailCache.removeValue(forKey: oldest)
                            }
                        }
                    }
                }
            }
        }

        if let img = cachedImage {
            ctx.draw(img, in: bounds)
        }
    }
}

private struct MenuCardContentHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        let next = nextValue()
        if next > 0 { value = next }
    }
}

/// Click-to-edit numeric 2-digit field used inside the split Hour / Minute rounded boxes.
/// Only mounted while actively clicked so opening the menu NEVER auto-selects any time box!
private struct InlineTimeDigitField: NSViewRepresentable {
    let initialValue: Int
    let range: ClosedRange<Int>
    let onLiveChange: (Int) -> Void
    let onCommit: (Int, Bool) -> Void // (clampedValue, moveNext)

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSTextField {
        let tf = NSTextField(string: String(format: "%02d", initialValue))
        tf.isBordered = false
        tf.isBezeled = false
        tf.drawsBackground = false
        tf.backgroundColor = .clear
        tf.focusRingType = .none
        tf.alignment = .center
        tf.font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
        tf.textColor = NSColor(srgbRed: 0.02, green: 0.02, blue: 0.02, alpha: 1.0)
        tf.delegate = context.coordinator
        context.coordinator.currentValue = initialValue
        DispatchQueue.main.async {
            guard let win = tf.window else { return }
            win.makeFirstResponder(tf)
            tf.selectText(nil)
        }
        return tf
    }

    func updateNSView(_ nsView: NSTextField, context: Context) {
        context.coordinator.parent = self
    }

    @MainActor
    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: InlineTimeDigitField
        var currentValue: Int = 0
        private var hasCommitted = false

        init(_ parent: InlineTimeDigitField) {
            self.parent = parent
            self.currentValue = parent.initialValue
        }

        func controlTextDidChange(_ obj: Notification) {
            guard let tf = obj.object as? NSTextField else { return }
            let digits = String(tf.stringValue.filter(\.isNumber).prefix(2))
            if digits != tf.stringValue {
                tf.stringValue = digits
            }
            if let v = Int(digits) {
                let clamped = min(max(v, parent.range.lowerBound), parent.range.upperBound)
                currentValue = clamped
                parent.onLiveChange(clamped)
            }
        }

        func controlTextDidEndEditing(_ obj: Notification) {
            guard !hasCommitted else { return }
            hasCommitted = true
            if let tf = obj.object as? NSTextField, let v = Int(tf.stringValue) {
                currentValue = min(max(v, parent.range.lowerBound), parent.range.upperBound)
            }
            parent.onCommit(currentValue, false)
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            let span = parent.range.upperBound - parent.range.lowerBound + 1
            if commandSelector == #selector(NSResponder.moveUp(_:)) {
                let next = parent.range.lowerBound + ((currentValue - parent.range.lowerBound + 1) % span)
                currentValue = next
                control.stringValue = String(format: "%02d", next)
                textView.selectAll(nil)
                parent.onLiveChange(next)
                return true
            }
            if commandSelector == #selector(NSResponder.moveDown(_:)) {
                let next = parent.range.lowerBound + ((currentValue - parent.range.lowerBound - 1 + span) % span)
                currentValue = next
                control.stringValue = String(format: "%02d", next)
                textView.selectAll(nil)
                parent.onLiveChange(next)
                return true
            }
            if commandSelector == #selector(NSResponder.insertTab(_:)) {
                guard !hasCommitted else { return true }
                hasCommitted = true
                if let v = Int(control.stringValue) {
                    currentValue = min(max(v, parent.range.lowerBound), parent.range.upperBound)
                }
                parent.onCommit(currentValue, true)
                return true
            }
            if commandSelector == #selector(NSResponder.insertNewline(_:))
                || commandSelector == #selector(NSResponder.cancelOperation(_:)) {
                guard !hasCommitted else { return true }
                hasCommitted = true
                if commandSelector == #selector(NSResponder.insertNewline(_:)),
                   let v = Int(control.stringValue) {
                    currentValue = min(max(v, parent.range.lowerBound), parent.range.upperBound)
                }
                parent.onCommit(currentValue, false)
                return true
            }
            return false
        }
    }
}

/// Ephemeral per-open UI state for `MenuBarPopoverView` (uses `ObservableObject` so CommandLineTools
/// builds cleanly without requiring Xcode's SwiftUIMacros plugin).
@MainActor
public final class MenuBarPopoverUIState: ObservableObject {
    public enum TimeEditField: Equatable {
        case hour
        case minute
    }

    @Published public var measuredContentHeight: CGFloat = 0
    @Published public var activeTimeField: TimeEditField? = nil

    public init() {}
}

/// Primary macOS Menu Bar control panel for Cat cursor.
public struct MenuBarPopoverView: View {
    @ObservedObject public var settings: AppSettings
    @ObservedObject public var uiState: MenuBarPopoverUIState
    public let isAccessibilityTrusted: Bool
    public var panelHeight: CGFloat = 840
    public var maxCardHeight: CGFloat = 820
    public let onTriggerClip: (CatClip) -> Void
    public let onOpenInspector: () -> Void
    public let onOpenAccessibility: () -> Void
    public let onQuit: () -> Void
    public var onContentHeightChange: ((CGFloat) -> Void)? = nil

    public init(
        settings: AppSettings,
        uiState: MenuBarPopoverUIState = MenuBarPopoverUIState(),
        isAccessibilityTrusted: Bool,
        panelHeight: CGFloat = 840,
        maxCardHeight: CGFloat = 820,
        onTriggerClip: @escaping (CatClip) -> Void,
        onOpenInspector: @escaping () -> Void,
        onOpenAccessibility: @escaping () -> Void,
        onQuit: @escaping () -> Void,
        onContentHeightChange: ((CGFloat) -> Void)? = nil
    ) {
        self.settings = settings
        self.uiState = uiState
        self.isAccessibilityTrusted = isAccessibilityTrusted
        self.panelHeight = panelHeight
        self.maxCardHeight = maxCardHeight
        self.onTriggerClip = onTriggerClip
        self.onOpenInspector = onOpenInspector
        self.onOpenAccessibility = onOpenAccessibility
        self.onQuit = onQuit
        self.onContentHeightChange = onContentHeightChange
    }

    private var quickTriggers: [(label: String, icon: String, clip: CatClip)] {
        if settings.species == .frenchie {
            return [
                ("汪汪", "waveform", .meow),
                ("转圈", "heart.fill", .purrAndTurn),
                ("伸懒腰", "arrow.up.left.and.arrow.down.right", .stretch),
                ("打滚", "arrow.2.circlepath", .roll),
                ("睡觉", "moon.zzz.fill", .sleep),
                ("急刹车", "stop.circle", .brake),
                ("探头", "eye.fill", .peek)
            ]
        }
        return [
            ("喵呜", "waveform", .meow),
            ("呼噜", "heart.fill", .purrAndTurn),
            ("伸懒腰", "arrow.up.left.and.arrow.down.right", .stretch),
            ("打滚", "arrow.2.circlepath", .roll),
            ("农民揣", "pawprint.fill", .loaf),
            ("睡觉", "moon.zzz.fill", .sleep),
            ("洗脸", "drop.fill", .wash),
            ("舔爪", "pawprint.fill", .lick),
            ("急刹车", "stop.circle", .brake),
            ("探头", "eye.fill", .peek)
        ]
    }

    private var estimatedInitialHeight: CGFloat {
        var h: CGFloat = 338
        if settings.showCoatSection { h += settings.customCoats.isEmpty ? 185 : 265 }
        if settings.showSizeSection { h += 165 }
        if settings.showAudioSection { h += 125 }
        if settings.showReminderSection { h += 78 }
        if settings.showQuickActionsSection { h += 82 }
        return min(h, maxCardHeight)
    }

    private var visibleCardHeight: CGFloat {
        let natural = uiState.measuredContentHeight > 1 ? uiState.measuredContentHeight : estimatedInitialHeight
        return min(natural, maxCardHeight)
    }

    public var body: some View {
        VStack(spacing: 0) {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 8) {
                    headerSection
                    coatSection
                    sizeAndModeSection
                    behaviorAndAudioSection
                    reminderSection
                    quickActionsSection
                    footerSection
                }
                .padding(14)
                .frame(width: 360, alignment: .top)
                .background(
                    GeometryReader { geo in
                        Color.clear
                            .preference(key: MenuCardContentHeightKey.self, value: geo.size.height)
                    }
                )
            }
            .frame(width: 360, height: visibleCardHeight, alignment: .top)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(CatTheme.ground)
                    .shadow(color: Color.black.opacity(0.22), radius: 14, x: 0, y: 6)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.black.opacity(0.08), lineWidth: 0.8)
            )
            .onPreferenceChange(MenuCardContentHeightKey.self) { newHeight in
                guard newHeight > 1 else { return }
                if abs(uiState.measuredContentHeight - newHeight) > 0.5 {
                    uiState.measuredContentHeight = newHeight
                }
                onContentHeightChange?(min(newHeight, maxCardHeight))
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .frame(width: 392, height: panelHeight, alignment: .top)
        .foregroundStyle(CatTheme.ink)
    }

    // MARK: - Header

    private var headerSection: some View {
        HStack(spacing: 10) {
            CatMiniPreview(
                species: settings.species,
                coat: settings.coat,
                frenchieCoat: settings.frenchieCoat,
                customCoat: settings.activeCustomCoat,
                proportion: settings.proportion,
                face: settings.species == .frenchie ? .natural : settings.face,
                furLength: settings.furLength,
                clip: settings.isEnabled ? .idle : .sleep,
                progress: 0.15,
                yaw: -.pi / 4.0,
                ppuRatio: 0.50
            )
                .frame(width: 38, height: 38)
                .background(CatTheme.paper, in: Circle())
                .overlay(Circle().stroke(CatTheme.line, lineWidth: 1))

            VStack(alignment: .leading, spacing: 1) {
                Text("NekoCursor 1.4")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(CatTheme.ink)
                HStack(spacing: 5) {
                    Circle()
                        .fill(settings.isEnabled ? CatTheme.amber : CatTheme.text.opacity(0.45))
                        .frame(width: 6, height: 6)
                    Text(settings.isEnabled ? "桌面运行中" : "已暂停（⌘⌥P 恢复）")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(CatTheme.text)
                }
            }

            Spacer()

            Button {
                settings.isEnabled.toggle()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: settings.isEnabled ? "pause.fill" : "play.fill")
                        .font(.system(size: 10, weight: .bold))
                    Text(settings.isEnabled ? "暂停" : "唤醒")
                        .font(.system(size: 12, weight: .semibold))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(settings.isEnabled ? CatTheme.paper : CatTheme.amber, in: Capsule())
                .overlay(Capsule().stroke(settings.isEnabled ? CatTheme.line : Color.clear, lineWidth: 1))
                .foregroundStyle(CatTheme.ink)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Collapsible Card Header Helper

    private func collapsibleHeader(
        title: String,
        icon: String,
        summary: String,
        isExpanded: Binding<Bool>
    ) -> some View {
        Button {
            withAnimation(.easeOut(duration: 0.16)) {
                isExpanded.wrappedValue.toggle()
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(CatTheme.text)
                Text(title)
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(CatTheme.ink)
                Spacer()
                Text(summary)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(CatTheme.text)
                    .lineLimit(1)
                Image(systemName: "chevron.right")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(CatTheme.text.opacity(0.75))
                    .rotationEffect(.degrees(isExpanded.wrappedValue ? 90 : 0))
                    .frame(width: 12)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Coat Palette

    private var coatSection: some View {
        let matchingCustomCoats = settings.customCoats.filter { $0.resolvedSpecies == settings.species }
        let coatSummary: String = {
            if settings.species == .frenchie {
                return "法斗 · \(settings.activeCoatDisplayName) · \(settings.proportion.displayName)"
            }
            return "\(settings.activeCoatDisplayName) · \(settings.proportion.displayName) · \(settings.furLength.displayName)"
        }()
        return VStack(alignment: .leading, spacing: settings.showCoatSection ? 8 : 0) {
            collapsibleHeader(
                title: "毛色与体型",
                icon: "pawprint.fill",
                summary: coatSummary,
                isExpanded: $settings.showCoatSection
            )

            if settings.showCoatSection {
            choice("品种", PetSpecies.allCases, Binding(
                get: { settings.species },
                set: { settings.selectSpecies($0) }
            )) { $0.displayName }

            if settings.species == .frenchie {
                HStack(spacing: 4) {
                    ForEach(FrenchieCoat.allCases) { fCoat in
                        let selected = (settings.activeCustomCoatID == nil) && (settings.frenchieCoat == fCoat)
                        Button {
                            settings.selectBuiltInFrenchieCoat(fCoat)
                        } label: {
                            VStack(spacing: 4) {
                                CatMiniPreview(
                                    species: .frenchie,
                                    coat: .black,
                                    frenchieCoat: fCoat,
                                    proportion: settings.proportion,
                                    face: .natural,
                                    furLength: .short,
                                    clip: .sit,
                                    progress: 0.0,
                                    yaw: 0,
                                    ppuRatio: 0.39
                                )
                                    .frame(width: 42, height: 42)
                                    .background(selected ? CatTheme.paper : CatTheme.ground.opacity(0.75), in: Circle())
                                    .overlay(
                                        Circle()
                                            .stroke(selected ? CatTheme.amber : CatTheme.line, lineWidth: selected ? 2.5 : 1)
                                    )
                                Text(fCoat.displayName)
                                    .font(.system(size: 9.5, weight: selected ? .bold : .medium))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                    .foregroundStyle(selected ? CatTheme.ink : CatTheme.text)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else {
                HStack(spacing: 4) {
                    ForEach(CatCoat.allCases) { coat in
                        let selected = (settings.activeCustomCoatID == nil) && (settings.coat == coat)
                        Button {
                            settings.selectBuiltInCoat(coat)
                        } label: {
                            VStack(spacing: 4) {
                                CatMiniPreview(species: .cat, coat: coat, proportion: settings.proportion, face: settings.face, furLength: settings.furLength, clip: .sit, progress: 0.0, yaw: -.pi / 4.0, ppuRatio: 0.50)
                                    .frame(width: 42, height: 42)
                                    .background(selected ? CatTheme.paper : CatTheme.ground.opacity(0.75), in: Circle())
                                    .overlay(
                                        Circle()
                                            .stroke(selected ? CatTheme.amber : CatTheme.line, lineWidth: selected ? 2.5 : 1)
                                    )
                                Text(coat.displayName)
                                    .font(.system(size: 9.5, weight: selected ? .bold : .medium))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                    .foregroundStyle(selected ? CatTheme.ink : CatTheme.text)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !matchingCustomCoats.isEmpty {
                Divider().overlay(CatTheme.line)
                HStack(spacing: 6) {
                    Text(settings.species == .frenchie ? "我的自定义法斗" : "我的自定义小猫")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(CatTheme.text)
                    Spacer()
                    Button {
                        CustomCoatStore.ensureDirectoryExists()
                        NSWorkspace.shared.open(CustomCoatStore.fileURL.deletingLastPathComponent())
                    } label: {
                        Image(systemName: "folder")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(CatTheme.text)
                    }
                    .buttonStyle(.plain)
                    .help("打开自定义毛色目录")
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(matchingCustomCoats) { custom in
                            let selected = settings.activeCustomCoatID == custom.id
                            Button {
                                settings.selectCustomCoat(custom.id)
                            } label: {
                                VStack(spacing: 3) {
                                    CatMiniPreview(
                                        species: custom.resolvedSpecies,
                                        coat: .black,
                                        frenchieCoat: settings.frenchieCoat,
                                        customCoat: custom,
                                        proportion: custom.resolvedProportion ?? settings.proportion,
                                        face: custom.faceShape.flatMap(CatFace.init) ?? settings.face,
                                        furLength: custom.furLength.flatMap(CatFurLength.init) ?? settings.furLength, clip: .sit, progress: 0.0, yaw: -.pi / 4.0, ppuRatio: 0.50)
                                        .frame(width: 42, height: 42)
                                        .background(selected ? CatTheme.paper : CatTheme.ground.opacity(0.75), in: Circle())
                                        .overlay(
                                            Circle()
                                                .stroke(selected ? CatTheme.amber : CatTheme.line, lineWidth: selected ? 2.5 : 1)
                                        )
                                    Text(custom.name)
                                        .font(.system(size: 9.5, weight: selected ? .bold : .medium))
                                        .lineLimit(1)
                                        .foregroundStyle(selected ? CatTheme.ink : CatTheme.text)
                                }
                                .frame(width: 52)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(height: 60)
            }

            Divider().overlay(CatTheme.line)

            choice("体型", CatProportion.allCases, $settings.proportion) { $0.displayName }
            if settings.species == .cat {
                choice("脸型", CatFace.allCases, $settings.face) { $0.displayName }
                choice("毛长", CatFurLength.allCases, $settings.furLength) { $0.displayName }
            }
            choice("性格", CatPersonality.allCases, $settings.personality) { $0.displayName }
                .help(settings.species == .frenchie
                    ? "安静关闭自主动作，温顺偶尔互动，活泼更容易急刹和探头。"
                    : "安静关闭自主动作，温顺偶尔理毛，活泼更容易急刹和探头。")
            } // end if showCoatSection
        }
        .padding(11)
        .background(CatTheme.paper, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .clipped()
    }

    private func choice<T: Hashable>(_ label: String, _ items: [T], _ selection: Binding<T>,
                                      title: @escaping (T) -> String) -> some View {
        HStack(spacing: 6) {
            Text(label).font(.system(size: 11, weight: .semibold)).foregroundStyle(CatTheme.text)
            Picker(label, selection: selection) {
                ForEach(items, id: \.self) { item in Text(title(item)).tag(item) }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .controlSize(.small)
        }
    }

    // MARK: - Size & Pointer Mode

    private var sizeAndModeSection: some View {
        VStack(spacing: settings.showSizeSection ? 10 : 0) {
            collapsibleHeader(
                title: "尺寸与指针",
                icon: "cursorarrow",
                summary: "\(Int(round(settings.sizeScale * 100)))% · \(settings.followMode.displayName) · \(settings.pointerDotStyle.displayName)",
                isExpanded: $settings.showSizeSection
            )

            if settings.showSizeSection {
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Label(settings.species == .frenchie ? "法斗尺寸" : "小猫尺寸", systemImage: "arrow.up.left.and.down.right.magnifyingglass")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(CatTheme.ink)
                    Spacer()
                    Text("\(Int(round(settings.sizeScale * 100)))%")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(CatTheme.text)
                    if abs(settings.sizeScale - 1.0) > 0.03 {
                        Button("重置") {
                            settings.sizeScale = 1.0
                        }
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(CatTheme.ink)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(CatTheme.dim, in: Capsule())
                        .buttonStyle(.plain)
                    }
                }
                Slider(value: $settings.sizeScale, in: 0.6...1.6, step: 0.05)
                    .tint(CatTheme.amber)
            }

            Divider().overlay(CatTheme.line)

            Toggle("输入文字或调整窗口时自动避让", isOn: $settings.avoidEditing)
                .font(.system(size: 11)).toggleStyle(.switch).controlSize(.small)
            HStack(spacing: 8) {
                ForEach(CursorFollowMode.allCases) { mode in
                    let active = settings.followMode == mode
                    Button {
                        settings.followMode = mode
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: mode == .onPointer ? "cursorarrow" : "cursorarrow.motionlines")
                                .font(.system(size: 11, weight: .semibold))
                            Text(mode.displayName)
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(active ? CatTheme.amber : CatTheme.ground, in: Capsule())
                        .foregroundStyle(CatTheme.ink)
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 4) {
                Text("指针样式")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(CatTheme.text)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 4)
                ForEach(PointerDotStyle.allCases) { style in
                    let active = settings.pointerDotStyle == style
                    Button {
                        settings.pointerDotStyle = style
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: {
                                switch style {
                                case .off: return "circle.slash"
                                case .classic: return "circle.inset.filled"
                                case .yarn: return "tennisball.fill"
                                case .laser: return "scope"
                                }
                            }())
                                .font(.system(size: 9.5, weight: .bold))
                            Text(style.displayName)
                                .font(.system(size: 10.5, weight: .semibold))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 5)
                        .background(
                            active
                                ? (style == .laser ? Color(red: 0.94, green: 0.24, blue: 0.24) : (style == .yarn ? CatTheme.amber : CatTheme.ink))
                                : CatTheme.ground,
                            in: Capsule()
                        )
                        .foregroundStyle(active ? (style == .yarn ? CatTheme.ink : Color.white) : CatTheme.text)
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 6) {
                Text("系统箭头")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(CatTheme.text)
                Spacer()
                ForEach([(true, "隐藏", "eye.slash.fill"), (false, "保留", "cursorarrow")], id: \.0) { hideValue, label, icon in
                    let active = settings.hideSystemCursor == hideValue
                    Button {
                        settings.hideSystemCursor = hideValue
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: icon)
                                .font(.system(size: 10, weight: .bold))
                            Text(label)
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(active ? CatTheme.ink : CatTheme.ground, in: Capsule())
                        .foregroundStyle(active ? Color.white : CatTheme.text)
                    }
                    .buttonStyle(.plain)
                }
            }
            } // end if showSizeSection
        }
        .padding(11)
        .background(CatTheme.paper, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .clipped()
    }

    // MARK: - Audio & Reactions

    private var behaviorAndAudioSection: some View {
        VStack(spacing: settings.showAudioSection ? 10 : 0) {
            collapsibleHeader(
                title: "音效与互动",
                icon: settings.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill",
                summary: settings.soundEnabled ? "音量 \(Int(round(settings.soundVolume * 100)))%" : "已静音",
                isExpanded: $settings.showAudioSection
            )

            if settings.showAudioSection {
            HStack(spacing: 8) {
                Button {
                    settings.soundEnabled.toggle()
                } label: {
                    Image(systemName: settings.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(width: 28, height: 28)
                        .background(settings.soundEnabled ? CatTheme.amber : CatTheme.dim, in: Circle())
                        .foregroundStyle(CatTheme.ink)
                }
                .buttonStyle(.plain)

                Slider(value: $settings.soundVolume, in: 0.0...1.0)
                    .tint(CatTheme.amber)
                    .disabled(!settings.soundEnabled)
                    .opacity(settings.soundEnabled ? 1.0 : 0.45)

                Text("\(Int(round(settings.soundVolume * 100)))%")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(CatTheme.text)
                    .frame(width: 34, alignment: .trailing)
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                reactionChip(title: settings.species == .frenchie ? "音量汪叫" : "音量喵叫", icon: "speaker.wave.3", isOn: $settings.reactToVolume)
                reactionChip(title: "晃动互动", icon: "hand.wave", isOn: $settings.reactToShake)
                reactionChip(title: "滚轮翻滚", icon: "computermouse", isOn: $settings.reactToScroll)
                reactionChip(title: "静止打盹", icon: "moon.zzz", isOn: $settings.idleSleepEnabled)
            }
            } // end if showAudioSection
        }
        .padding(11)
        .background(CatTheme.paper, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .clipped()
    }

    private func reactionChip(title: String, icon: String, isOn: Binding<Bool>) -> some View {
        Button {
            isOn.wrappedValue.toggle()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                Spacer()
                Circle()
                    .fill(isOn.wrappedValue ? CatTheme.amber : CatTheme.line)
                    .frame(width: 8, height: 8)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(CatTheme.ground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .foregroundStyle(isOn.wrappedValue ? CatTheme.ink : CatTheme.text)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Scheduled Meow Reminder (3 Meows)

    private var reminderSection: some View {
        VStack(alignment: .leading, spacing: settings.showReminderSection ? 8 : 0) {
            HStack(spacing: 6) {
                Button {
                    withAnimation(.easeOut(duration: 0.16)) {
                        settings.showReminderSection.toggle()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "bell.badge.fill")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(CatTheme.text)
                        Text(settings.species == .frenchie ? "汪汪提醒" : "喵喵提醒")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(CatTheme.ink)
                        Spacer()
                        if let target = settings.reminderDate {
                            TimelineView(.periodic(from: .now, by: 1.0)) { context in
                                HStack(spacing: 4) {
                                    Circle()
                                        .fill(CatTheme.amber)
                                        .frame(width: 6, height: 6)
                                    Text("\(Self.formatClockTime(target)) · 剩 \(Self.formatRemaining(until: target, now: context.date))")
                                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(CatTheme.ink)
                                }
                            }
                        } else {
                            Text(settings.species == .frenchie ? "到点汪 3 声" : "到点喵 3 声")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(CatTheme.text)
                        }
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(CatTheme.text.opacity(0.75))
                            .rotationEffect(.degrees(settings.showReminderSection ? 90 : 0))
                            .frame(width: 12)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if settings.reminderDate != nil {
                    Button("取消") {
                        settings.clearReminder()
                    }
                    .font(.system(size: 10, weight: .bold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(CatTheme.dim, in: Capsule())
                    .foregroundStyle(CatTheme.ink)
                    .buttonStyle(.plain)
                }
            }

            if settings.showReminderSection {
                HStack(spacing: 6) {
                    ForEach([(5, "5分钟"), (15, "15分钟"), (30, "30分钟"), (60, "1小时")], id: \.0) { mins, label in
                        Button {
                            uiState.activeTimeField = nil
                            settings.setReminder(minutesFromNow: mins)
                        } label: {
                            Text(label)
                                .font(.system(size: 10.5, weight: .semibold))
                                .lineLimit(1)
                                .frame(maxWidth: .infinity)
                                .frame(height: 23)
                                .background(CatTheme.ground, in: Capsule())
                                .foregroundStyle(CatTheme.ink)
                        }
                        .buttonStyle(.plain)
                    }
                }

                HStack(spacing: 8) {
                    Text("指定时间")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(CatTheme.text)

                    HStack(spacing: 5) {
                        timePartBox(
                            field: .hour,
                            value: pickerHour,
                            range: 0...23,
                            onChange: { updatePickerClock(hour: $0, minute: pickerMinute) }
                        )
                        Text(":")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(CatTheme.ink)
                            .fixedSize()
                            .offset(y: -0.5)
                        timePartBox(
                            field: .minute,
                            value: pickerMinute,
                            range: 0...59,
                            onChange: { updatePickerClock(hour: pickerHour, minute: $0) }
                        )
                    }

                    Spacer()

                    Button {
                        uiState.activeTimeField = nil
                        settings.setReminder(clockTime: settings.reminderPickerDate)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "alarm.fill")
                                .font(.system(size: 10, weight: .bold))
                            Text(settings.reminderDate == nil ? "设定提醒" : "更新提醒")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .padding(.horizontal, 11)
                        .frame(height: 23)
                        .background(CatTheme.amber, in: Capsule())
                        .foregroundStyle(CatTheme.ink)
                    }
                    .buttonStyle(.plain)
                }
            } // end if showReminderSection
        }
        .padding(11)
        .background(CatTheme.paper, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .clipped()
    }

    private var pickerHour: Int {
        Calendar.current.component(.hour, from: settings.reminderPickerDate)
    }

    private var pickerMinute: Int {
        Calendar.current.component(.minute, from: settings.reminderPickerDate)
    }

    private func updatePickerClock(hour: Int, minute: Int) {
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day], from: settings.reminderPickerDate)
        comps.hour = min(max(hour, 0), 23)
        comps.minute = min(max(minute, 0), 59)
        comps.second = 0
        if let updated = cal.date(from: comps) {
            settings.reminderPickerDate = updated
        }
    }

    @ViewBuilder
    private func timePartBox(
        field: MenuBarPopoverUIState.TimeEditField,
        value: Int,
        range: ClosedRange<Int>,
        onChange: @escaping (Int) -> Void
    ) -> some View {
        let isEditing = (uiState.activeTimeField == field)
        ZStack {
            if isEditing {
                InlineTimeDigitField(
                    initialValue: value,
                    range: range,
                    onLiveChange: { onChange($0) },
                    onCommit: { finalVal, moveNext in
                        onChange(finalVal)
                        if moveNext && field == .hour {
                            uiState.activeTimeField = .minute
                        } else if uiState.activeTimeField == field {
                            uiState.activeTimeField = nil
                        }
                    }
                )
                .frame(width: 32, height: 15)
            } else {
                Text(String(format: "%02d", value))
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(CatTheme.ink)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        uiState.activeTimeField = field
                    }
            }
        }
        .frame(width: 42, height: 23)
        .background(
            RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                .fill(isEditing ? CatTheme.paper : CatTheme.ground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                .stroke(isEditing ? CatTheme.amber : Color.clear, lineWidth: 1.5)
        )
    }

    private static func formatClockTime(_ date: Date) -> String {
        let cal = Calendar.current
        let h = cal.component(.hour, from: date)
        let m = cal.component(.minute, from: date)
        return String(format: "%02d:%02d", h, m)
    }

    private static func formatRemaining(until target: Date, now: Date) -> String {
        let secs = max(0, Int(ceil(target.timeIntervalSince(now))))
        let h = secs / 3600
        let m = (secs % 3600) / 60
        let s = secs % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%02d:%02d", m, s)
    }

    // MARK: - Quick Triggers

    private var quickActionsSection: some View {
        VStack(alignment: .leading, spacing: settings.showQuickActionsSection ? 7 : 0) {
            collapsibleHeader(
                title: "互动彩蛋",
                icon: "sparkles",
                summary: "\(quickTriggers.count) 个动作",
                isExpanded: $settings.showQuickActionsSection
            )

            if settings.showQuickActionsSection {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                ForEach(quickTriggers, id: \.label) { item in
                    Button {
                        onTriggerClip(item.clip)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: item.icon)
                                .font(.system(size: 10, weight: .bold))
                            Text(item.label)
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(CatTheme.ground, in: Capsule())
                        .foregroundStyle(CatTheme.ink)
                    }
                    .buttonStyle(.plain)
                }
            }
            } // end if showQuickActionsSection
        }
        .padding(11)
        .background(CatTheme.paper, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .clipped()
    }

    // MARK: - Footer

    private var footerSection: some View {
        HStack(spacing: 8) {
            Button {
                onOpenInspector()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "figure.walk.motion")
                        .font(.system(size: 12, weight: .semibold))
                    Text("动作实验室")
                        .font(.system(size: 12, weight: .semibold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(CatTheme.ink, in: Capsule())
                .foregroundStyle(Color.white)
            }
            .buttonStyle(.plain)

            Button {
                onQuit()
            } label: {
                Text("退出")
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(CatTheme.paper, in: Capsule())
                    .overlay(Capsule().stroke(CatTheme.line, lineWidth: 1))
                    .foregroundStyle(CatTheme.text)
            }
            .buttonStyle(.plain)
        }
    }
}

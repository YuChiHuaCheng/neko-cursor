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

/// Live CoreGraphics cat portrait view embedded inside SwiftUI coat swatches and cards.
public struct CatMiniPreview: NSViewRepresentable {
    public var coat: CatCoat
    public var customCoat: CustomCatProfile?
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
        coat: CatCoat,
        customCoat: CustomCatProfile? = nil,
        proportion: CatProportion = .classic,
        furLength: CatFurLength = .short,
        clip: CatClip = .sit,
        progress: Double = 0.0,
        yaw: Double = -.pi / 4.0,
        ppuRatio: Double = 0.48,
        showBones: Bool = false,
        showPlatform: Bool = false,
        activeDirection: Int? = nil
    ) {
        self.coat = coat
        self.customCoat = customCoat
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
            nsView.coat != coat ||
            nsView.customCoat != customCoat ||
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
        nsView.coat = coat
        nsView.customCoat = customCoat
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
        let coat: CatCoat
        let customCoat: CustomCatProfile?
        let proportion: CatProportion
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

    public var coat: CatCoat = .black
    public var customCoat: CustomCatProfile? = nil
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
            coat: coat,
            customCoat: customCoat,
            proportion: proportion,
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
                            coat: coat,
                            customCoat: customCoat,
                            proportion: proportion,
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

/// Primary macOS Menu Bar control panel for Cat cursor.
public struct MenuBarPopoverView: View {
    @ObservedObject public var settings: AppSettings
    public let isAccessibilityTrusted: Bool
    public let onTriggerClip: (CatClip) -> Void
    public let onOpenInspector: () -> Void
    public let onOpenAccessibility: () -> Void
    public let onQuit: () -> Void
    public var onContentHeightChange: ((CGFloat) -> Void)? = nil

    private let quickTriggers: [(label: String, icon: String, clip: CatClip)] = [
        ("喵呜", "waveform", .meow),
        ("呼噜", "heart.fill", .purrAndTurn),
        ("伸懒腰", "arrow.up.left.and.arrow.down.right", .stretch),
        ("打滚", "arrow.2.circlepath", .roll),
        ("农民揣", "pawprint.fill", .loaf),
        ("睡觉", "moon.zzz.fill", .sleep)
    ]

    public var body: some View {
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
        .fixedSize(horizontal: true, vertical: true)
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { onContentHeightChange?(geo.size.height) }
                    .onChange(of: geo.size.height) { newHeight in
                        onContentHeightChange?(newHeight)
                    }
            }
        )
        .frame(minWidth: 360, maxWidth: 360, maxHeight: .infinity, alignment: .top)
        .background(CatTheme.ground)
        .foregroundStyle(CatTheme.ink)
    }

    // MARK: - Header

    private var headerSection: some View {
        HStack(spacing: 10) {
            CatMiniPreview(
                coat: settings.coat,
                customCoat: settings.activeCustomCoat,
                proportion: settings.proportion,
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
                Text("猫咪光标")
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
        VStack(alignment: .leading, spacing: settings.showCoatSection ? 8 : 0) {
            collapsibleHeader(
                title: "毛色与体型",
                icon: "pawprint.fill",
                summary: "\(settings.activeCoatDisplayName) · \(settings.proportion.displayName) · \(settings.furLength.displayName)",
                isExpanded: $settings.showCoatSection
            )

            if settings.showCoatSection {
            HStack(spacing: 4) {
                ForEach(CatCoat.allCases) { coat in
                    let selected = (settings.activeCustomCoatID == nil) && (settings.coat == coat)
                    Button {
                        settings.selectBuiltInCoat(coat)
                    } label: {
                        VStack(spacing: 4) {
                            CatMiniPreview(coat: coat, proportion: settings.proportion, furLength: settings.furLength, clip: .sit, progress: 0.0, yaw: -.pi / 4.0, ppuRatio: 0.50)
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

            if !settings.customCoats.isEmpty {
                Divider().overlay(CatTheme.line)
                HStack(spacing: 6) {
                    Text("我的自定义小猫")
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
                        ForEach(settings.customCoats) { custom in
                            let selected = settings.activeCustomCoatID == custom.id
                            Button {
                                settings.selectCustomCoat(custom.id)
                            } label: {
                                VStack(spacing: 3) {
                                    CatMiniPreview(coat: .black, customCoat: custom, proportion: settings.proportion, furLength: settings.furLength, clip: .sit, progress: 0.0, yaw: -.pi / 4.0, ppuRatio: 0.50)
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
            }

            Divider().overlay(CatTheme.line)

            // Body Proportion Switcher (经典修长 vs 圆润团子)
            HStack(spacing: 8) {
                ForEach(CatProportion.allCases) { prop in
                    let selected = settings.proportion == prop
                    Button {
                        settings.proportion = prop
                    } label: {
                        HStack(spacing: 7) {
                            CatMiniPreview(
                                coat: settings.coat,
                                customCoat: settings.activeCustomCoat,
                                proportion: prop,
                                furLength: settings.furLength,
                                clip: .sit,
                                progress: 0.1,
                                yaw: -.pi / 4.0,
                                ppuRatio: 0.50
                            )
                            .frame(width: 28, height: 28)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(prop.displayName)
                                    .font(.system(size: 11.5, weight: selected ? .bold : .semibold))
                                    .foregroundStyle(CatTheme.ink)
                                Text(prop.subtitle)
                                    .font(.system(size: 9.5, weight: .medium))
                                    .foregroundStyle(CatTheme.text)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(selected ? CatTheme.amber.opacity(0.24) : CatTheme.ground.opacity(0.65), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .stroke(selected ? CatTheme.amber : CatTheme.line, lineWidth: selected ? 1.8 : 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            // Fur Length Switcher (短毛 vs 长毛)
            HStack(spacing: 8) {
                ForEach(CatFurLength.allCases) { fl in
                    let selected = settings.furLength == fl
                    Button {
                        settings.furLength = fl
                    } label: {
                        HStack(spacing: 7) {
                            CatMiniPreview(
                                coat: settings.coat,
                                customCoat: settings.activeCustomCoat,
                                proportion: settings.proportion,
                                furLength: fl,
                                clip: .walk,
                                progress: 0.25,
                                yaw: -.pi / 3.0,
                                ppuRatio: 0.46
                            )
                            .frame(width: 28, height: 28)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(fl.displayName)
                                    .font(.system(size: 11.5, weight: selected ? .bold : .semibold))
                                    .foregroundStyle(CatTheme.ink)
                                Text(fl.subtitle)
                                    .font(.system(size: 9.5, weight: .medium))
                                    .foregroundStyle(CatTheme.text)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(selected ? CatTheme.amber.opacity(0.24) : CatTheme.ground.opacity(0.65), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .stroke(selected ? CatTheme.amber : CatTheme.line, lineWidth: selected ? 1.8 : 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            } // end if showCoatSection
        }
        .padding(11)
        .background(CatTheme.paper, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .clipped()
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
                    Label("小猫尺寸", systemImage: "arrow.up.left.and.down.right.magnifyingglass")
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
                reactionChip(title: "音量喵叫", icon: "speaker.wave.3", isOn: $settings.reactToVolume)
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
                        Text("喵喵提醒")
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
                            Text("到点喵 3 声")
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
                            settings.setReminder(minutesFromNow: mins)
                        } label: {
                            Text(label)
                                .font(.system(size: 10.5, weight: .semibold))
                                .lineLimit(1)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 5)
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
                    DatePicker(
                        "",
                        selection: $settings.reminderPickerDate,
                        displayedComponents: .hourAndMinute
                    )
                    .labelsHidden()
                    .datePickerStyle(.field)
                    .frame(width: 82)

                    Spacer()

                    Button {
                        settings.setReminder(clockTime: settings.reminderPickerDate)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "alarm.fill")
                                .font(.system(size: 10, weight: .bold))
                            Text(settings.reminderDate == nil ? "设定提醒" : "更新提醒")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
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

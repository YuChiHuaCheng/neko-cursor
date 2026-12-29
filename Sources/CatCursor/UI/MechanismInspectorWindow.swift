import SwiftUI
import AppKit
import Combine
import CatCursorCore

/// Standalone native macOS window recreating the Mechanism, Sprite sheet,
/// and Try-cursor Playground views with crisp vector styling.
@MainActor
public final class MechanismInspectorWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private let settings: AppSettings
    private let onPlayCue: (CatSoundCue) -> Void
    private let onSandboxVolumeMeow: (Float) -> Void
    private let inspectorVM = InspectorViewModel()
    private let playgroundVM = PlaygroundViewModel()

    public init(
        settings: AppSettings,
        onPlayCue: @escaping (CatSoundCue) -> Void,
        onSandboxVolumeMeow: @escaping (Float) -> Void = { _ in }
    ) {
        self.settings = settings
        self.onPlayCue = onPlayCue
        self.onSandboxVolumeMeow = onSandboxVolumeMeow
        super.init()
    }

    public func show() {
        if let existing = window {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let content = MechanismInspectorRootView(
            settings: settings,
            vm: inspectorVM,
            playgroundVM: playgroundVM,
            onPlayCue: onPlayCue,
            onSandboxVolumeMeow: onSandboxVolumeMeow
        )
        let hosting = NSHostingController(rootView: content)
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 720, height: 760),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.title = "NekoCursor · 动作实验室"
        win.titlebarAppearsTransparent = true
        win.isMovableByWindowBackground = true
        win.backgroundColor = NSColor(red: 0.918, green: 0.918, blue: 0.918, alpha: 1.0)
        win.minSize = NSSize(width: 640, height: 680)
        win.contentViewController = hosting
        win.center()
        win.delegate = self
        win.isReleasedWhenClosed = true
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.window = win
    }

    public func windowWillClose(_ notification: Notification) {
        // Release the SwiftUI inspector window and its 68+ mini-preview backing stores when closed!
        window?.contentViewController = nil
        window = nil
    }
}

private enum InspectorTab: String, CaseIterable, Identifiable {
    case playground = "互动沙盒"
    case spriteSheet = "动作图鉴"
    case mechanism = "骨骼动作"

    var id: String { rawValue }
}

@MainActor
private final class InspectorViewModel: ObservableObject {
    @Published var selectedTab: InspectorTab = .mechanism
    @Published var selectedClip: CatClip = .walk
    @Published var isPlaying: Bool = true
    @Published var speedMultiplier: Double = 1.0
    @Published var frameFloat: Double = 0.0
    @Published var directionIndex: Int = 5
    @Published var customYaw: Double? = nil
    @Published var showBonesLocal: Bool = false
    @Published var inspectedSheetClip: CatClip? = nil
}

@MainActor
private final class PlaygroundViewModel: ObservableObject {
    @Published var yarnPos = CGPoint(x: 420, y: 260)
    @Published var yarnVel = CGVector.zero
    @Published var isDraggingYarn = false
    @Published var volumeLevel: Double = 0.65
    @Published var cursorHiddenBySandbox = false
}

private struct MechanismInspectorRootView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var vm: InspectorViewModel
    @ObservedObject var playgroundVM: PlaygroundViewModel
    let onPlayCue: (CatSoundCue) -> Void
    let onSandboxVolumeMeow: (Float) -> Void

    private let timer = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    private let compassArrows: [(symbol: String, yaw: Double)] = [
        ("arrow.up.left", -3 * .pi / 4),
        ("arrow.up", .pi),
        ("arrow.up.right", 3 * .pi / 4),
        ("arrow.left", -.pi / 2),
        ("arrow.right", .pi / 2),
        ("arrow.down.left", -.pi / 4),
        ("arrow.down", 0.0),
        ("arrow.down.right", .pi / 4)
    ]

    private var activeYaw: Double {
        vm.customYaw ?? compassArrows[vm.directionIndex].yaw
    }

    private var activeClip: CatClip {
        vm.selectedClip.isSupported(for: settings.species) ? vm.selectedClip : .sit
    }

    private var activeFace: CatFace {
        settings.species == .frenchie ? .natural : settings.face
    }

    private var supportedClips: [CatClip] {
        CatClip.allCases.filter { $0.isSupported(for: settings.species) }
    }

    private var currentFrameIndex: Int {
        let count = max(1, activeClip.frameCount)
        let idx = Int(vm.frameFloat.rounded(.down)) % count
        return idx < 0 ? idx + count : idx
    }

    private var currentProgress: Double {
        if activeClip.loops {
            return Double(currentFrameIndex) / Double(max(1, activeClip.frameCount))
        }
        return Double(currentFrameIndex) / Double(max(1, activeClip.frameCount - 1))
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Divider().overlay(CatTheme.line)

            Group {
                switch vm.selectedTab {
                case .playground:
                    PlaygroundSandboxView(
                        settings: settings,
                        vm: playgroundVM,
                        onPlayCue: onPlayCue,
                        onVolumeSlide: onSandboxVolumeMeow
                    )
                case .spriteSheet:
                    spriteSheetView
                case .mechanism:
                    mechanismView
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(CatTheme.ground)
        .onChange(of: settings.species) { newSpecies in
            if !vm.selectedClip.isSupported(for: newSpecies) {
                vm.selectedClip = .sit
                vm.frameFloat = 0
            }
            if let sheetClip = vm.inspectedSheetClip, !sheetClip.isSupported(for: newSpecies) {
                vm.inspectedSheetClip = nil
            }
        }
        .onReceive(timer) { _ in
            guard vm.selectedTab == .mechanism && vm.isPlaying else { return }
            let fps = Double(activeClip.frameCount) / max(0.1, activeClip.duration)
            vm.frameFloat += (fps * vm.speedMultiplier) / 60.0
            if vm.frameFloat >= Double(activeClip.frameCount) {
                vm.frameFloat = vm.frameFloat.truncatingRemainder(dividingBy: Double(activeClip.frameCount))
            }
        }
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                CatMiniPreview(species: settings.species, coat: settings.coat, frenchieCoat: settings.frenchieCoat, customCoat: settings.activeCustomCoat, proportion: settings.proportion, face: activeFace, furLength: settings.furLength, clip: .sit, progress: 0.0, yaw: -.pi / 4.0, ppuRatio: 0.50)
                    .frame(width: 30, height: 30)
                Text("NekoCursor 1.4")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(CatTheme.ink)
            }

            Spacer()

            Button {
                if settings.species == .frenchie {
                    settings.selectBuiltInFrenchieCoat(settings.frenchieCoat.next)
                } else {
                    settings.toggleCoatBlackOrange()
                }
            } label: {
                HStack(spacing: 5) {
                    Circle()
                        .fill(settings.species == .frenchie
                            ? Color(cgColor: CatPalette.palette(for: settings.frenchieCoat.next).fur)
                            : (settings.coat == .black ? Color(red: 0.91, green: 0.52, blue: 0.18) : CatTheme.ink))
                        .frame(width: 10, height: 10)
                    Text(settings.species == .frenchie
                        ? "切换" + settings.frenchieCoat.next.displayName
                        : (settings.coat == .black ? "切换橘猫" : "切换黑猫"))
                        .font(.system(size: 12, weight: .semibold))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(CatTheme.paper, in: Capsule())
                .overlay(Capsule().stroke(CatTheme.line, lineWidth: 1))
                .foregroundStyle(CatTheme.ink)
            }
            .buttonStyle(.plain)

            HStack(spacing: 4) {
                ForEach(InspectorTab.allCases) { tab in
                    let active = vm.selectedTab == tab
                    Button {
                        vm.selectedTab = tab
                    } label: {
                        Text(tab == .mechanism && settings.species == .frenchie ? "动作预览" : tab.rawValue)
                            .font(.system(size: 13, weight: active ? .bold : .medium))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(active ? CatTheme.paper : Color.clear, in: Capsule())
                            .foregroundStyle(active ? CatTheme.ink : CatTheme.text)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(CatTheme.dim, in: Capsule())
        }
        .padding(.horizontal, 22)
        .padding(.top, 34)
        .padding(.bottom, 14)
    }

    // MARK: - Mechanism View

    private var mechanismView: some View {
        VStack(spacing: 18) {
            CatMiniPreview(
                species: settings.species,
                coat: settings.coat,
                frenchieCoat: settings.frenchieCoat,
                customCoat: settings.activeCustomCoat,
                proportion: settings.proportion, face: activeFace,
                furLength: settings.furLength,
                clip: activeClip,
                progress: currentProgress,
                yaw: activeYaw,
                ppuRatio: 0.40,
                showBones: settings.species == .cat && vm.showBonesLocal,
                showPlatform: true,
                activeDirection: vm.customYaw == nil ? vm.directionIndex : nil
            )
            .frame(height: 280)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture()
                    .onChanged { value in
                        let base = compassArrows[vm.directionIndex].yaw
                        vm.customYaw = CatStateMachine.wrapAngle(base + Double(value.translation.width) * 0.015)
                    }
            )

            VStack(spacing: 9) {
                clipRow([.idle, .walk, .run, .sit, .loaf, .loading, .lieDown, .sleep])
                clipRow([.wakeUp, .leftPaw, .rightPaw, .bothPaws, .drag, .brake, .peek])
                clipRow([.spinAndFall, .purrAndTurn, .stretch, .meow, .roll, .wash, .lick])
            }
            .padding(.horizontal, 20)

            HStack(alignment: .center, spacing: 26) {
                compassPad
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 10) {
                        transportButton(icon: "chevron.left") {
                            vm.isPlaying = false
                            vm.frameFloat = Double((currentFrameIndex - 1 + activeClip.frameCount) % activeClip.frameCount)
                        }
                        transportButton(icon: vm.isPlaying ? "pause.fill" : "play.fill") {
                            vm.isPlaying.toggle()
                        }
                        transportButton(icon: "chevron.right") {
                            vm.isPlaying = false
                            vm.frameFloat = Double((currentFrameIndex + 1) % activeClip.frameCount)
                        }

                        Text("第 \(currentFrameIndex + 1) / \(activeClip.frameCount) 帧")
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundStyle(CatTheme.text)
                            .padding(.leading, 6)
                    }

                    Slider(
                        value: Binding(
                            get: { Double(currentFrameIndex) },
                            set: { newVal in
                                vm.isPlaying = false
                                vm.frameFloat = newVal
                            }
                        ),
                        in: 0...Double(max(1, activeClip.frameCount - 1)),
                        step: 1
                    )
                    .tint(CatTheme.ink)

                    HStack(spacing: 8) {
                        ForEach([0.25, 0.5, 1.0], id: \.self) { spd in
                            let active = abs(vm.speedMultiplier - spd) < 0.01
                            Button {
                                vm.speedMultiplier = spd
                            } label: {
                                Text(spd == 1.0 ? "1x" : "\(spd)x")
                                    .font(.system(size: 12, weight: .bold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(active ? CatTheme.amber : CatTheme.paper, in: Capsule())
                                    .foregroundStyle(CatTheme.ink)
                            }
                            .buttonStyle(.plain)
                        }

                        Spacer()

                        if settings.species == .cat {
                            Button {
                                vm.showBonesLocal.toggle()
                            } label: {
                                Text("显示骨骼")
                                    .font(.system(size: 13, weight: .bold))
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 8)
                                    .background(vm.showBonesLocal ? CatTheme.amber : CatTheme.paper, in: Capsule())
                                    .foregroundStyle(CatTheme.ink)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(maxWidth: 380)
            }
            .padding(.horizontal, 28)
            .padding(.top, 6)

            Spacer()
        }
        .padding(.top, 10)
    }

    private func clipRow(_ clips: [CatClip]) -> some View {
        let visible = clips.filter { $0.isSupported(for: settings.species) }
        return HStack(spacing: 8) {
            ForEach(visible) { clip in
                let active = activeClip == clip
                Button {
                    vm.selectedClip = clip
                    vm.frameFloat = 0
                    vm.isPlaying = true
                    if clip == .meow { onPlayCue(.meow(pitch: 1.0)) }
                    if clip == .purrAndTurn { onPlayCue(.purr) }
                    if clip == .spinAndFall { onPlayCue(.spinDizzy) }
                } label: {
                    Text(clip.displayName(for: settings.species))
                        .font(.system(size: 13, weight: active ? .bold : .medium))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(active ? CatTheme.amber : CatTheme.paper, in: Capsule())
                        .foregroundStyle(CatTheme.ink)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var compassPad: some View {
        let gridIndices: [Int?] = [0, 1, 2, 3, nil, 4, 5, 6, 7]
        return LazyVGrid(columns: Array(repeating: GridItem(.fixed(36), spacing: 6), count: 3), spacing: 6) {
            ForEach(0..<9, id: \.self) { slot in
                if let dirIdx = gridIndices[slot] {
                    let active = vm.customYaw == nil && vm.directionIndex == dirIdx
                    Button {
                        vm.customYaw = nil
                        vm.directionIndex = dirIdx
                    } label: {
                        Image(systemName: compassArrows[dirIdx].symbol)
                            .font(.system(size: 13, weight: .bold))
                            .frame(width: 36, height: 36)
                            .background(active ? CatTheme.amber : CatTheme.paper, in: Circle())
                            .foregroundStyle(CatTheme.ink)
                    }
                    .buttonStyle(.plain)
                } else {
                    Circle()
                        .fill(CatTheme.text.opacity(0.35))
                        .frame(width: 7, height: 7)
                        .frame(width: 36, height: 36)
                }
            }
        }
    }

    private func transportButton(icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .frame(width: 34, height: 34)
                .background(CatTheme.paper, in: Circle())
                .foregroundStyle(CatTheme.ink)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Sprite Sheet View

    private var spriteSheetView: some View {
        Group {
            if let clip = vm.inspectedSheetClip, clip.isSupported(for: settings.species) {
                VStack(spacing: 14) {
                    HStack {
                        Text(clip.displayName(for: settings.species))
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundStyle(CatTheme.ink)
                        Spacer()
                        Button {
                            vm.inspectedSheetClip = nil
                        } label: {
                            Text("返回全部动作")
                                .font(.system(size: 13, weight: .semibold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(CatTheme.paper, in: Capsule())
                                .overlay(Capsule().stroke(CatTheme.line, lineWidth: 1))
                                .foregroundStyle(CatTheme.ink)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 16)

                    ScrollView {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 4), spacing: 16) {
                            ForEach(0..<clip.frameCount, id: \.self) { frameIdx in
                                let progress = Double(frameIdx) / Double(max(1, clip.frameCount - 1))
                                VStack(spacing: 4) {
                                    CatMiniPreview(
                                        species: settings.species,
                                        coat: settings.coat,
                                        frenchieCoat: settings.frenchieCoat,
                                        customCoat: settings.activeCustomCoat,
                                        proportion: settings.proportion, face: activeFace,
                                        furLength: settings.furLength,
                                        clip: clip,
                                        progress: progress,
                                        yaw: -.pi / 4,
                                        ppuRatio: 0.42
                                    )
                                    .frame(height: 112)
                                    Text("#\(frameIdx + 1)")
                                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(CatTheme.text)
                                }
                                .padding(6)
                                .background(CatTheme.paper.opacity(0.65), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .onTapGesture {
                                    vm.selectedClip = clip
                                    vm.frameFloat = Double(frameIdx)
                                    vm.isPlaying = false
                                    vm.selectedTab = .mechanism
                                }
                            }
                        }
                        .padding(.horizontal, 24)
                        .padding(.bottom, 22)
                    }
                }
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 16) {
                        ForEach(supportedClips) { clip in
                            Button {
                                vm.inspectedSheetClip = clip
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(clip.displayName(for: settings.species))
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundStyle(CatTheme.ink)
                                        Spacer()
                                        Text("\(clip.frameCount) 帧")
                                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                                            .foregroundStyle(CatTheme.text)
                                    }

                                    HStack(spacing: 4) {
                                        ForEach(0..<4, id: \.self) { sample in
                                            let p = Double(sample) / 3.0 * 0.85 + 0.05
                                            CatMiniPreview(
                                                species: settings.species,
                                                coat: settings.coat,
                                                frenchieCoat: settings.frenchieCoat,
                                                customCoat: settings.activeCustomCoat,
                                                proportion: settings.proportion, face: activeFace,
                                                furLength: settings.furLength,
                                                clip: clip,
                                                progress: p,
                                                yaw: -.pi / 4.0,
                                                ppuRatio: 0.42
                                            )
                                            .frame(maxWidth: .infinity)
                                            .frame(height: 68)
                                        }
                                    }
                                }
                                .padding(12)
                                .background(CatTheme.paper, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(20)
                }
            }
        }
    }
}

/// Interactive desktop sandbox inside the Inspector window with a draggable physics yarn ball
/// and live vertical volume bar.
private struct PlaygroundSandboxView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var vm: PlaygroundViewModel
    let onPlayCue: (CatSoundCue) -> Void
    let onVolumeSlide: (Float) -> Void

    private let physicsTimer = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    var body: some View {
        GeometryReader { geo in
            ZStack {
                CatTheme.paper.opacity(0.6)

                VStack {
                    Text(settings.species == .frenchie
                        ? "试试移动、点击、滚动、晃动鼠标，拨弄毛线球，或拖动左侧音量条听小法斗汪汪叫"
                        : "试试移动、点击、滚动、晃动鼠标，拨弄毛线球，或拖动左侧音量条听小猫喵喵叫")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(CatTheme.text)
                        .padding(.top, 16)
                    Spacer()
                }

                HStack {
                    VStack(spacing: 0) {
                        ZStack(alignment: .bottom) {
                            Capsule()
                                .fill(Color.white.opacity(0.9))
                                .frame(width: 34, height: 184)
                                .shadow(color: .black.opacity(0.08), radius: 8, y: 3)

                            Capsule()
                                .fill(CatTheme.amber)
                                .frame(width: 34, height: max(34, CGFloat(vm.volumeLevel) * 184))

                            Image(systemName: vm.volumeLevel > 0.02 ? "speaker.wave.2.fill" : "speaker.slash.fill")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(CatTheme.ink)
                                .padding(.bottom, 10)
                        }
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    let clamped = 1.0 - min(max(value.location.y / 184.0, 0), 1)
                                    let prev = vm.volumeLevel
                                    vm.volumeLevel = clamped
                                    if abs(clamped - prev) > 0.05 {
                                        onVolumeSlide(Float(clamped))
                                    }
                                }
                        )
                    }
                    .padding(.leading, 26)
                    Spacer()
                }

                YarnBallView()
                    .position(vm.yarnPos)
                    .gesture(
                        DragGesture()
                            .onChanged { value in
                                vm.isDraggingYarn = true
                                let dx = value.location.x - vm.yarnPos.x
                                let dy = value.location.y - vm.yarnPos.y
                                vm.yarnVel = CGVector(dx: dx * 18, dy: dy * 18)
                                vm.yarnPos = value.location
                            }
                            .onEnded { _ in
                                vm.isDraggingYarn = false
                                onPlayCue(.pawTap(intensity: 0.7))
                            }
                    )
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .padding(20)
            .onHover { hovering in
                if hovering && settings.isEnabled && !settings.hideSystemCursor && !vm.cursorHiddenBySandbox {
                    NSCursor.hide()
                    vm.cursorHiddenBySandbox = true
                } else if !hovering && vm.cursorHiddenBySandbox {
                    NSCursor.unhide()
                    vm.cursorHiddenBySandbox = false
                }
            }
            .onDisappear {
                if vm.cursorHiddenBySandbox {
                    NSCursor.unhide()
                    vm.cursorHiddenBySandbox = false
                }
            }
            .onReceive(physicsTimer) { _ in
                guard !vm.isDraggingYarn else { return }
                let dt = 1.0 / 60.0
                var nextX = vm.yarnPos.x + vm.yarnVel.dx * dt
                var nextY = vm.yarnPos.y + vm.yarnVel.dy * dt
                let maxX = max(80, geo.size.width - 70)
                let maxY = max(80, geo.size.height - 70)

                if nextX < 64 { nextX = 64; vm.yarnVel.dx = abs(vm.yarnVel.dx) * 0.72 }
                if nextX > maxX { nextX = maxX; vm.yarnVel.dx = -abs(vm.yarnVel.dx) * 0.72 }
                if nextY < 64 { nextY = 64; vm.yarnVel.dy = abs(vm.yarnVel.dy) * 0.72 }
                if nextY > maxY { nextY = maxY; vm.yarnVel.dy = -abs(vm.yarnVel.dy) * 0.72 }

                vm.yarnPos = CGPoint(x: nextX, y: nextY)
                vm.yarnVel.dx *= 0.94
                vm.yarnVel.dy *= 0.94
                if hypot(vm.yarnVel.dx, vm.yarnVel.dy) < 2 { vm.yarnVel = .zero }
            }
        }
    }
}

/// Golden wound yarn ball drawn purely in SwiftUI vector paths.
private struct YarnBallView: View {
    var body: some View {
        ZStack {
            Path { p in
                p.move(to: CGPoint(x: 34, y: 40))
                p.addCurve(to: CGPoint(x: 68, y: 46), control1: CGPoint(x: 46, y: 50), control2: CGPoint(x: 56, y: 34))
            }
            .stroke(CatTheme.amber, style: StrokeStyle(lineWidth: 3.0, lineCap: .round))

            Circle()
                .fill(CatTheme.amber)
                .frame(width: 44, height: 44)
                .overlay(
                    ZStack {
                        Ellipse().stroke(Color(red: 0.74, green: 0.52, blue: 0.12), lineWidth: 1.6).frame(width: 38, height: 18).rotationEffect(.degrees(28))
                        Ellipse().stroke(Color(red: 0.74, green: 0.52, blue: 0.12), lineWidth: 1.6).frame(width: 38, height: 20).rotationEffect(.degrees(-32))
                        Ellipse().stroke(Color(red: 0.98, green: 0.84, blue: 0.44), lineWidth: 1.4).frame(width: 30, height: 14).rotationEffect(.degrees(6))
                    }
                    .clipShape(Circle())
                )
                .shadow(color: .black.opacity(0.14), radius: 5, y: 3)
        }
        .frame(width: 72, height: 56)
    }
}

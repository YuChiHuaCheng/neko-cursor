import Foundation
import AVFoundation
import QuartzCore
import CatCursorCore

/// Audio engine playing the original cat-cursor-xi.vercel.app MP3 recordings via `AVAudioEngine`,
/// matching the site's exact coat pitch scaling, non-repeating meow/mew selection, loop boundaries,
/// state transition cues (`rub`/`drop`/`fall`), and smooth fade-in / fade-out envelopes.
@MainActor
public final class SoundEngine {
    public enum SoundID: String, CaseIterable, Sendable {
        case meow1, meow2, meow3, meow4
        case mew1, mew2
        case woof1, woof2, woof3, woof4
        case yip1, yip2
        case pat, pats
        case rub, drop, fall
        case roll, purr, sleep

        var fileExtension: String {
            switch self {
            case .woof1, .woof2, .woof3, .woof4, .yip1, .yip2:
                return "m4a"
            default:
                return "mp3"
            }
        }

        /// Exact loop `(startSec, durationSec)` from `JV.loops` in `cat-cursor-xi.vercel.app`.
        var loopWindow: (start: Double, duration: Double)? {
            switch self {
            case .roll: return (0.1, 0.46)
            case .purr: return (0.1, 8.03263)
            case .sleep: return (0.1, 5.37363)
            default: return nil
            }
        }
    }

    private let playback = AudioPlayback()

    public init() {}

    public var enabled = true {
        didSet {
            guard enabled != oldValue else { return }
            playback.queue.async { [playback, enabled] in playback.enabled = enabled }
        }
    }

    public var masterVolume: Float = 0.65 {
        didSet {
            guard masterVolume != oldValue else { return }
            playback.queue.async { [playback, masterVolume] in playback.masterVolume = masterVolume }
        }
    }

    public var species: PetSpecies = .cat {
        didSet {
            guard species != oldValue else { return }
            playback.queue.async { [playback, species] in playback.species = species }
        }
    }

    public var coat: CatCoat = .black {
        didSet {
            guard coat != oldValue else { return }
            playback.queue.async { [playback, coat] in playback.coat = coat }
        }
    }

    public var frenchieCoat: FrenchieCoat = .puppy {
        didSet {
            guard frenchieCoat != oldValue else { return }
            playback.queue.async { [playback, frenchieCoat] in playback.frenchieCoat = frenchieCoat }
        }
    }

    public var customVoicePitch: Float? {
        didSet {
            guard customVoicePitch != oldValue else { return }
            playback.queue.async { [playback, customVoicePitch] in playback.customVoicePitch = customVoicePitch }
        }
    }

    public func play(_ cue: CatSoundCue) {
        playback.queue.async { [playback] in playback.play(cue) }
    }

    public func playReminderMeow(stepIndex: Int) {
        playback.queue.async { [playback] in playback.playReminderMeow(stepIndex: stepIndex) }
    }

    public func syncState(clip: CatClip, coat: CatCoat, dt: Double, active: Bool) {
        playback.queue.async { [playback] in
            playback.syncState(clip: clip, coat: coat, dt: dt, active: active)
        }
    }

    // Only command-line verification and termination need to wait for the audio queue.
    public var loadedAssetCount: Int { playback.queue.sync { playback.loadedAssetCount } }
    public func stopAll() { playback.queue.sync { playback.stopAll() } }
}

/// All mutable playback state and AVFoundation calls are confined to this serial queue.
/// Even a warm player can wait for an audio I/O cycle in stop() or play().
private final class AudioPlayback: @unchecked Sendable {
    typealias SoundID = SoundEngine.SoundID
    let queue = DispatchQueue(label: "com.catcursor.audio-engine", qos: .userInitiated)

    private final class OneShotVoice {
        let player = AVAudioPlayerNode()
        let varispeed = AVAudioUnitVarispeed()
    }

    private final class LoopChannel {
        let sound: SoundID
        let player = AVAudioPlayerNode()
        let varispeed = AVAudioUnitVarispeed()
        var isPlaying = false
        var currentGain: Float = 0
        var targetGain: Float = 0
        var fadeDuration: Double = 0.2

        init(sound: SoundID) {
            self.sound = sound
        }
    }

    var enabled: Bool = true {
        didSet {
            guard enabled != oldValue else { return }
            if !enabled {
                fadeOutAllLoops(immediate: true)
                stopFallVoice()
                // Never kill an actively ringing alarm meow sequence when muted!
                if isEngineStarted && CACurrentMediaTime() >= alarmActiveUntil {
                    isEngineStarted = false
                    engine.stop()
                }
            }
        }
    }

    var masterVolume: Float = 0.65 {
        didSet {
            if isGraphBuilt {
                let targetVol = min(max(masterVolume, 0), 1)
                if CACurrentMediaTime() < alarmActiveUntil {
                    engine.mainMixerNode.outputVolume = max(targetVol, 0.78)
                } else {
                    engine.mainMixerNode.outputVolume = targetVol
                }
            }
        }
    }

    var species: PetSpecies = .cat
    var coat: CatCoat = .black
    var frenchieCoat: FrenchieCoat = .puppy
    var customVoicePitch: Float? = nil

    private let engine = AVAudioEngine()
    // 22.05kHz mono preserves full cat vocal warmth while halving decoded PCM RAM footprint.
    private let sampleRate: Double = 22_050
    private lazy var pcmFormat = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
    private var isGraphBuilt = false
    private var isEngineStarted = false
    private var lastAudioActivityAt: CFTimeInterval = 0
    /// Protects active alarm reminder meows so muting or `settings.clearReminder()` NEVER silences the alarm.
    private var alarmActiveUntil: CFTimeInterval = 0

    // Single lazy-decoded buffer per SoundID (looping sounds store only their trimmed loop slice — no duplicates!)
    private var buffers: [SoundID: AVAudioPCMBuffer] = [:]

    private var oneShotVoices: [OneShotVoice] = []
    private var nextVoiceIndex = 0
    private let fallVoice = OneShotVoice()
    private var loopChannels: [SoundID: LoopChannel] = [:]

    // Original site playback state (`mV` in `ui.js`)
    private var lastGroupPlayTime: [String: CFTimeInterval] = [:]
    private var meowCursor: Int = 0
    private var woofCursor: Int = 0
    private var lastSyncedClip: CatClip?
    private var sleepEnteredAt: CFTimeInterval = -1e9
    private var purrPreviewStopWork: DispatchWorkItem?

    /// Verifies that all 14 bundled MP3 assets exist and decode cleanly (used by `--verify-audio`).
    var loadedAssetCount: Int {
        var count = 0
        for id in SoundID.allCases {
            if buffer(for: id) != nil {
                count += 1
            }
        }
        return count
    }

    private func buildGraphIfNeeded() {
        guard !isGraphBuilt else { return }
        isGraphBuilt = true

        // 3 pooled one-shot voices (down from 6) cuts AVAudioUnitVarispeed DSP memory in half.
        for _ in 0..<3 {
            let voice = OneShotVoice()
            attachVoice(voice)
            oneShotVoices.append(voice)
        }
        attachVoice(fallVoice)

        for loopID in [SoundID.purr, .roll, .sleep] {
            let ch = LoopChannel(sound: loopID)
            engine.attach(ch.player)
            engine.attach(ch.varispeed)
            engine.connect(ch.player, to: ch.varispeed, format: pcmFormat)
            engine.connect(ch.varispeed, to: engine.mainMixerNode, format: pcmFormat)
            ch.player.volume = 0
            loopChannels[loopID] = ch
        }

        engine.mainMixerNode.outputVolume = min(max(masterVolume, 0), 1)
    }

    private func buffer(for id: SoundID) -> AVAudioPCMBuffer? {
        if let cached = buffers[id] {
            return cached
        }
        guard let url = resolveSoundURL(for: id),
              let decoded = decodeMP3(at: url) else {
            return nil
        }
        let finalBuf: AVAudioPCMBuffer
        if let win = id.loopWindow,
           let sliced = sliceBuffer(decoded, startSec: win.start, durationSec: win.duration) {
            finalBuf = sliced
        } else {
            finalBuf = decoded
        }
        buffers[id] = finalBuf
        return finalBuf
    }

    // MARK: - Public Playback API

    /// Plays a discrete one-shot sound cue (clicks, meows, Inspector preview buttons).
    func play(_ cue: CatSoundCue) {
        guard enabled, masterVolume > 0.01 else { return }
        switch cue {
        case .meow(let pitch):
            if species == .frenchie {
                playWoof(loud: pitch > 0.90)
                return
            }
            // Matches `mV.meow(loud)`: loud -> cycle meow1..4 (gap 0.7s), soft -> mew1..2 (gap 0.35s)
            playMeow(loud: pitch > 0.90)

        case .pawTap(let intensity):
            // Matches `mV.paw(side)`: both paws -> `pats`, single paw -> `pat` (vary 0.16)
            let sound: SoundID = intensity >= 0.95 ? .pats : .pat
            playOneShot(sound, rate: 1.0, vary: 0.16, gain: 1.0, group: sound.rawValue, gap: 0.04)

        case .spinDizzy:
            playFall()

        case .purr:
            guard species == .cat else { return }
            // One-shot preview (e.g. Mechanism Inspector button): 2.2s purr preview
            triggerPurrPreview()

        case .rollWhoosh:
            playOneShot(.roll, rate: 1.0, vary: 0.08, gain: 0.85, group: "rollOneShot", gap: 0.25)

        case .wakeStretch:
            if species == .frenchie {
                let softPool: [SoundID] = [.yip1, .yip2]
                let choice = softPool[Int.random(in: 0..<softPool.count)]
                playOneShot(choice, rate: frenchieRate(), vary: 0.08, gain: 0.62, group: "wake", gap: 0.4)
                return
            }
            let softPool: [SoundID] = [.mew1, .mew2]
            let choice = softPool[Int.random(in: 0..<softPool.count)]
            playOneShot(choice, rate: coatRate(), vary: 0.10, gain: 0.55, group: "wake", gap: 0.4)
        }
    }

    /// Plays a guaranteed loud reminder call (3-beat alarm sequence — meows for cat, woofs for Frenchie),
    /// even if regular pet sounds are muted, volume is 0%, the pet is paused, or the audio engine was idle.
    func playReminderMeow(stepIndex: Int) {
        ensureStarted()
        guard isEngineStarted else { return }

        let chosen: SoundID
        let baseRate: Float
        if species == .frenchie {
            let loudPool: [SoundID] = [.woof1, .woof2, .woof3, .woof4]
            woofCursor = (woofCursor + 1) % loudPool.count
            chosen = loudPool[woofCursor]
            baseRate = frenchieRate()
        } else {
            let loudPool: [SoundID] = [.meow1, .meow2, .meow3, .meow4]
            meowCursor = (meowCursor + 1) % loudPool.count
            chosen = loudPool[meowCursor]
            baseRate = coatRate()
        }
        guard let buf = buffer(for: chosen) else { return }

        let now = CACurrentMediaTime()
        alarmActiveUntil = max(alarmActiveUntil, now + 4.5)
        lastGroupPlayTime["meow"] = now
        lastAudioActivityAt = now

        let alarmVol = max(min(max(masterVolume, 0), 1), 0.78)
        engine.mainMixerNode.outputVolume = alarmVol

        let pitchSteps: [Float] = [0.97, 1.03, 1.10]
        let stepMul = pitchSteps[min(max(stepIndex, 0), pitchSteps.count - 1)]
        let voice = oneShotVoices[nextVoiceIndex]
        nextVoiceIndex = (nextVoiceIndex + 1) % oneShotVoices.count
        voice.player.stop()
        voice.varispeed.rate = min(max(baseRate * stepMul, 0.65), 1.55)
        voice.player.volume = 1.0
        voice.player.scheduleBuffer(buf, at: nil, options: [], completionHandler: nil)
        voice.player.play()
    }

    /// Synchronizes continuous loops (`purr`, `roll`, `sleep`) and state-edge transitions (`rub`, `drop`, `fall`)
    /// on every animation frame, mirroring `mV.change(state, prev)` and `mV.frame(state)` from `cat-cursor-xi.vercel.app`.
    func syncState(clip: CatClip, coat newCoat: CatCoat, dt: Double, active: Bool) {
        self.coat = newCoat

        let now = CACurrentMediaTime()

        guard active, enabled, masterVolume > 0.01 else {
            if lastSyncedClip != nil {
                lastSyncedClip = nil
            }
            fadeOutAllLoops(immediate: !enabled)
            stopFallVoice()
            advanceLoopFades(dt: dt)
            // After an alarm finishes while muted/paused, cleanly restore volume & stop the idle engine
            if isEngineStarted && now >= alarmActiveUntil && now - lastAudioActivityAt > 4.0 {
                if isGraphBuilt {
                    engine.mainMixerNode.outputVolume = min(max(masterVolume, 0), 1)
                }
                isEngineStarted = false
                engine.stop()
            }
            return
        }

        if isGraphBuilt && now >= alarmActiveUntil {
            let desired = min(max(masterVolume, 0), 1)
            if abs(engine.mainMixerNode.outputVolume - desired) > 0.01 {
                engine.mainMixerNode.outputVolume = desired
            }
        }

        // 1. State transition triggers (`mV.change(O, oA)`)
        if clip != lastSyncedClip {
            let prev = lastSyncedClip
            lastSyncedClip = clip

            let isGrabNow = (clip == .stretch || clip == .drag)
            let wasGrabPrev = (prev == .stretch || prev == .drag)
            if isGrabNow && !wasGrabPrev {
                playOneShot(.rub, rate: 1.0, vary: 0.10, gain: 1.0, group: "rub", gap: 0.06)
            } else if wasGrabPrev && !isGrabNow && clip != .spinAndFall {
                playOneShot(.drop, rate: 1.0, vary: 0.10, gain: 1.0, group: "drop", gap: 0.06)
            }

            if clip == .spinAndFall {
                playFall()
            } else if prev == .spinAndFall {
                stopFallVoice()
            }

            if clip == .sleep {
                sleepEnteredAt = now
            }
        }

        // 2. Continuous loop states (`mV.frame(O)`)
        let rate = coatRate()
        let allowCatVocals = (species == .cat)
        setLoop(.purr, active: allowCatVocals && clip == .purrAndTurn, rate: rate, fadeIn: 0.35, fadeOut: 0.60)
        setLoop(.roll, active: clip == .roll, rate: 1.0, fadeIn: 0.08, fadeOut: 0.12)
        setLoop(.sleep, active: allowCatVocals && clip == .sleep && (now - sleepEnteredAt) < 14.0, rate: rate, fadeIn: 1.20, fadeOut: 1.60)

        advanceLoopFades(dt: dt)

        // Keep AVAudioEngine warm for 45s of silence so normal clicks never hit cold CoreAudio HAL startup
        if isEngineStarted {
            let anyLoopPlaying = loopChannels.values.contains(where: \.isPlaying)
            if anyLoopPlaying || now < alarmActiveUntil {
                lastAudioActivityAt = now
            } else if now - lastAudioActivityAt > 45.0 {
                isEngineStarted = false
                engine.stop()
            }
        }
    }

    func stopAll() {
        purrPreviewStopWork?.cancel()
        purrPreviewStopWork = nil
        lastSyncedClip = nil
        for v in oneShotVoices { v.player.stop() }
        fallVoice.player.stop()
        for ch in loopChannels.values {
            ch.player.stop()
            ch.isPlaying = false
            ch.currentGain = 0
            ch.targetGain = 0
            ch.player.volume = 0
        }
        if isEngineStarted {
            engine.stop()
            isEngineStarted = false
        }
    }

    // MARK: - Internal Playback Logic

    private func coatRate() -> Float {
        if let custom = customVoicePitch {
            return min(max(custom, 0.72), 1.38)
        }
        switch coat {
        case .black: return 1.06
        case .lihuaWhite: return 0.98
        case .orange: return 0.88
        case .tuxedo: return 1.04
        case .white: return 1.08
        case .gray: return 0.96
        }
    }

    private func frenchieRate() -> Float {
        if let custom = customVoicePitch {
            return min(max(custom, 0.78), 1.32)
        }
        switch frenchieCoat {
        case .puppy: return 1.00
        case .white: return 1.06
        case .black: return 0.94
        }
    }

    private func playWoof(loud: Bool) {
        let loudPool: [SoundID] = [.woof1, .woof2, .woof3, .woof4]
        let softPool: [SoundID] = [.yip1, .yip2]
        let chosen: SoundID
        if loud {
            woofCursor = (woofCursor + 1 + Int.random(in: 0...1)) % loudPool.count
            chosen = loudPool[woofCursor]
        } else {
            chosen = softPool[Int.random(in: 0..<softPool.count)]
        }
        playOneShot(
            chosen,
            rate: frenchieRate(),
            vary: 0.08,
            gain: loud ? 1.0 : 0.85,
            group: "meow",
            gap: loud ? 0.52 : 0.32
        )
    }

    private func playMeow(loud: Bool) {
        let loudPool: [SoundID] = [.meow1, .meow2, .meow3, .meow4]
        let softPool: [SoundID] = [.mew1, .mew2]
        let chosen: SoundID
        if loud {
            // Exact non-repeating advance: `p = (p + 1 + floor(random * 2)) % len`
            meowCursor = (meowCursor + 1 + Int.random(in: 0...1)) % loudPool.count
            chosen = loudPool[meowCursor]
        } else {
            chosen = softPool[Int.random(in: 0..<softPool.count)]
        }
        playOneShot(
            chosen,
            rate: coatRate(),
            vary: 0.10,
            gain: 1.0,
            group: "meow",
            gap: loud ? 0.70 : 0.35
        )
    }

    private func playFall() {
        guard enabled, masterVolume > 0.01 else { return }
        ensureStarted()
        guard isEngineStarted, let buf = buffer(for: .fall) else { return }
        let now = CACurrentMediaTime()
        if let prev = lastGroupPlayTime["fall"], now - prev < 0.15 { return }
        lastGroupPlayTime["fall"] = now
        lastAudioActivityAt = now

        fallVoice.player.stop()
        fallVoice.varispeed.rate = 1.0
        fallVoice.player.volume = 1.0
        fallVoice.player.scheduleBuffer(buf, at: nil, options: [], completionHandler: nil)
        fallVoice.player.play()
    }

    private func stopFallVoice() {
        if fallVoice.player.isPlaying {
            fallVoice.player.stop()
        }
    }

    private func triggerPurrPreview() {
        ensureStarted()
        guard isEngineStarted, let buf = buffer(for: .purr) else { return }
        lastAudioActivityAt = CACurrentMediaTime()
        purrPreviewStopWork?.cancel()
        let voice = oneShotVoices[nextVoiceIndex]
        nextVoiceIndex = (nextVoiceIndex + 1) % oneShotVoices.count
        voice.player.stop()
        voice.varispeed.rate = coatRate()
        voice.player.volume = 0.9
        voice.player.scheduleBuffer(buf, at: nil, options: [], completionHandler: nil)
        voice.player.play()

        let work = DispatchWorkItem { [weak voice] in
            voice?.player.stop()
        }
        purrPreviewStopWork = work
        queue.asyncAfter(deadline: .now() + 2.4, execute: work)
    }

    private func playOneShot(
        _ id: SoundID,
        rate: Float,
        vary: Float,
        gain: Float,
        group: String,
        gap: Double
    ) {
        guard enabled, masterVolume > 0.01 else { return }
        ensureStarted()
        guard isEngineStarted, let buf = buffer(for: id) else { return }

        let now = CACurrentMediaTime()
        if let prev = lastGroupPlayTime[group], now - prev < gap {
            return
        }
        lastGroupPlayTime[group] = now
        lastAudioActivityAt = now

        let jitter = 1.0 + (Float.random(in: 0...1) - 0.5) * vary
        let voice = oneShotVoices[nextVoiceIndex]
        nextVoiceIndex = (nextVoiceIndex + 1) % oneShotVoices.count
        voice.player.stop()
        voice.varispeed.rate = max(0.5, min(2.0, rate * jitter))
        voice.player.volume = gain
        voice.player.scheduleBuffer(buf, at: nil, options: [], completionHandler: nil)
        voice.player.play()
    }

    private func setLoop(_ id: SoundID, active: Bool, rate: Float, fadeIn: Double, fadeOut: Double) {
        if active {
            ensureStarted()
        }
        guard let ch = loopChannels[id] else { return }
        if active {
            if !ch.isPlaying {
                guard isEngineStarted, let buf = buffer(for: id) else { return }
                lastAudioActivityAt = CACurrentMediaTime()
                ch.player.stop()
                ch.varispeed.rate = rate
                ch.currentGain = 0.001
                ch.player.volume = ch.currentGain
                ch.player.scheduleBuffer(buf, at: nil, options: .loops, completionHandler: nil)
                ch.player.play()
                ch.isPlaying = true
            } else if abs(ch.varispeed.rate - rate) > 0.005 {
                ch.varispeed.rate = rate
            }
            ch.targetGain = 1.0
            ch.fadeDuration = max(0.02, fadeIn)
        } else if ch.isPlaying {
            ch.targetGain = 0.0
            ch.fadeDuration = max(0.02, fadeOut)
        }
    }

    private func fadeOutAllLoops(immediate: Bool) {
        for ch in loopChannels.values where ch.isPlaying {
            if immediate {
                ch.player.stop()
                ch.isPlaying = false
                ch.currentGain = 0
                ch.targetGain = 0
                ch.player.volume = 0
            } else {
                ch.targetGain = 0
                ch.fadeDuration = 0.15
            }
        }
    }

    private func advanceLoopFades(dt rawDt: Double) {
        let dt = min(max(rawDt, 1.0 / 240.0), 0.1)
        for ch in loopChannels.values where ch.isPlaying {
            if ch.targetGain > ch.currentGain {
                let step = Float(dt / max(0.02, ch.fadeDuration))
                ch.currentGain = min(ch.targetGain, ch.currentGain + step)
                ch.player.volume = ch.currentGain
            } else if ch.targetGain < ch.currentGain {
                // Smooth exponential tail matching WebAudio `setTargetAtTime(0, now, out / 3)`
                let tau = max(0.015, ch.fadeDuration / 3.0)
                ch.currentGain *= Float(exp(-dt / tau))
                if ch.currentGain < 0.003 {
                    ch.currentGain = 0
                    ch.player.volume = 0
                    ch.player.stop()
                    ch.isPlaying = false
                } else {
                    ch.player.volume = ch.currentGain
                }
            }
        }
    }

    private func attachVoice(_ voice: OneShotVoice) {
        engine.attach(voice.player)
        engine.attach(voice.varispeed)
        engine.connect(voice.player, to: voice.varispeed, format: pcmFormat)
        engine.connect(voice.varispeed, to: engine.mainMixerNode, format: pcmFormat)
    }

    private func ensureStarted() {
        buildGraphIfNeeded()
        if !engine.isRunning {
            do {
                try engine.start()
            } catch {
                isEngineStarted = false
                return
            }
        }
        isEngineStarted = true
    }

    // MARK: - Asset Loading & Loop Slicing

    private func resolveSoundURL(for id: SoundID) -> URL? {
        let ext = id.fileExtension
        if let appBundleURL = Bundle.main.url(forResource: id.rawValue, withExtension: ext, subdirectory: "Sounds") {
            return appBundleURL
        }
        if let swiftPMURL = Bundle.module.url(forResource: id.rawValue, withExtension: ext, subdirectory: "Sounds") {
            return swiftPMURL
        }
        return nil
    }

    private func decodeMP3(at url: URL) -> AVAudioPCMBuffer? {
        guard let file = try? AVAudioFile(forReading: url) else { return nil }
        let srcFormat = file.processingFormat
        var chunks: [AVAudioPCMBuffer] = []
        var totalFrames: AVAudioFrameCount = 0
        let chunkSize: AVAudioFrameCount = 8192

        while true {
            guard let chunk = AVAudioPCMBuffer(pcmFormat: srcFormat, frameCapacity: chunkSize) else { break }
            do {
                try file.read(into: chunk, frameCount: chunkSize)
            } catch {
                break
            }
            if chunk.frameLength == 0 { break }
            chunks.append(chunk)
            totalFrames += chunk.frameLength
        }
        guard totalFrames > 0,
              let fullSrc = AVAudioPCMBuffer(pcmFormat: srcFormat, frameCapacity: totalFrames) else {
            return nil
        }
        fullSrc.frameLength = totalFrames
        let chCount = Int(srcFormat.channelCount)
        var writeOffset = 0
        for chunk in chunks {
            let count = Int(chunk.frameLength)
            for ch in 0..<chCount {
                if let srcPtr = chunk.floatChannelData?[ch], let dstPtr = fullSrc.floatChannelData?[ch] {
                    dstPtr.advanced(by: writeOffset).update(from: srcPtr, count: count)
                }
            }
            writeOffset += count
        }

        if srcFormat.sampleRate == pcmFormat.sampleRate && srcFormat.channelCount == pcmFormat.channelCount {
            return fullSrc
        }

        // Convert sample rate / channel layout into engine's 44.1kHz mono format
        guard let converter = AVAudioConverter(from: srcFormat, to: pcmFormat) else { return nil }
        let ratio = pcmFormat.sampleRate / srcFormat.sampleRate
        let outCap = AVAudioFrameCount(ceil(Double(totalFrames) * ratio)) + 64
        guard let outBuf = AVAudioPCMBuffer(pcmFormat: pcmFormat, frameCapacity: outCap) else { return nil }
        var consumed = false
        var convError: NSError?
        converter.convert(to: outBuf, error: &convError) { _, outStatus in
            if consumed {
                outStatus.pointee = .endOfStream
                return nil
            }
            consumed = true
            outStatus.pointee = .haveData
            return fullSrc
        }
        return convError == nil && outBuf.frameLength > 0 ? outBuf : nil
    }

    private func sliceBuffer(_ src: AVAudioPCMBuffer, startSec: Double, durationSec: Double) -> AVAudioPCMBuffer? {
        let sr = src.format.sampleRate
        let total = Int(src.frameLength)
        let startIdx = min(max(0, Int((startSec * sr).rounded())), max(0, total - 1))
        let desiredEnd = Int(((startSec + durationSec) * sr).rounded())
        let endIdx = min(total, max(startIdx + 1, desiredEnd))
        let count = endIdx - startIdx
        guard count > 0,
              let out = AVAudioPCMBuffer(pcmFormat: src.format, frameCapacity: AVAudioFrameCount(count)),
              let srcPtr = src.floatChannelData?[0],
              let dstPtr = out.floatChannelData?[0] else {
            return nil
        }
        out.frameLength = AVAudioFrameCount(count)
        dstPtr.update(from: srcPtr.advanced(by: startIdx), count: count)
        return out
    }
}

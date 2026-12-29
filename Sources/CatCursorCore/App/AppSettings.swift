import Foundation
import Combine

/// Persistent user preferences for the Cat Cursor desktop app.
@MainActor
public final class AppSettings: ObservableObject {
    private let defaults: UserDefaults

    private enum Keys {
        static let lastCoatChange = "catcursor.lastCoatChange"
        static let isEnabled = "catcursor.isEnabled"
        static let species = "catcursor.species"
        static let coat = "catcursor.coat"
        static let frenchieCoat = "catcursor.frenchieCoat"
        static let activeCustomCoatID = "catcursor.activeCustomCoatID"
        static let proportion = "catcursor.proportion"
        static let face = "catcursor.faceShape"
        static let personality = "catcursor.personality"
        static let avoidEditing = "catcursor.avoidEditing"
        static let furLength = "catcursor.furLength"
        static let sizeScale = "catcursor.sizeScale"
        static let followMode = "catcursor.followMode"
        static let pointerDotStyle = "catcursor.pointerDotStyle"
        static let hideSystemCursor = "catcursor.hideSystemCursor"
        static let showHotspotDot = "catcursor.showHotspotDot"
        static let soundEnabled = "catcursor.soundEnabled"
        static let soundVolume = "catcursor.soundVolume"
        static let reactToVolume = "catcursor.reactToVolume"
        static let reactToShake = "catcursor.reactToShake"
        static let reactToScroll = "catcursor.reactToScroll"
        static let idleSleepEnabled = "catcursor.idleSleepEnabled"
        static let showBones = "catcursor.showBones"
        static let reminderTimestamp = "catcursor.reminderTimestamp"
        static let showCoatSection = "catcursor.ui.showCoatSection"
        static let showSizeSection = "catcursor.ui.showSizeSection"
        static let showAudioSection = "catcursor.ui.showAudioSection"
        static let showReminderSection = "catcursor.ui.showReminderSection"
        static let showQuickActionsSection = "catcursor.ui.showQuickActionsSection"
    }

    @Published public var isEnabled: Bool {
        didSet { defaults.set(isEnabled, forKey: Keys.isEnabled) }
    }

    @Published public var species: PetSpecies {
        didSet { defaults.set(species.rawValue, forKey: Keys.species) }
    }

    @Published public var coat: CatCoat {
        didSet { defaults.set(coat.rawValue, forKey: Keys.coat) }
    }

    @Published public var frenchieCoat: FrenchieCoat {
        didSet { defaults.set(frenchieCoat.rawValue, forKey: Keys.frenchieCoat) }
    }

    /// Optional ID of an active JSON-defined custom cat profile (from `custom-coats.json`).
    @Published public var activeCustomCoatID: String? {
        didSet {
            if let id = activeCustomCoatID {
                defaults.set(id, forKey: Keys.activeCustomCoatID)
            } else {
                defaults.removeObject(forKey: Keys.activeCustomCoatID)
            }
        }
    }

    /// Loaded custom cat profiles from `~/Library/Application Support/CatCursor/custom-coats.json`.
    @Published public var customCoats: [CustomCatProfile] = []

    /// Resolved active custom cat profile, or `nil` when using a built-in coat or a different species.
    public var activeCustomCoat: CustomCatProfile? {
        guard let id = activeCustomCoatID else { return nil }
        guard let profile = customCoats.first(where: { $0.id == id }) else { return nil }
        return profile.resolvedSpecies == species ? profile : nil
    }

    public var activeCoatDisplayName: String {
        if let custom = activeCustomCoat { return custom.name }
        switch species {
        case .cat: return coat.displayName
        case .frenchie: return frenchieCoat.displayName
        }
    }

    /// Overall silhouette proportion preset.
    @Published public var proportion: CatProportion {
        didSet { defaults.set(proportion.rawValue, forKey: Keys.proportion) }
    }

    @Published public var face: CatFace {
        didSet { defaults.set(face.rawValue, forKey: Keys.face) }
    }
    @Published public var personality: CatPersonality {
        didSet { defaults.set(personality.rawValue, forKey: Keys.personality) }
    }
    @Published public var avoidEditing: Bool {
        didSet { defaults.set(avoidEditing, forKey: Keys.avoidEditing) }
    }

    /// Coat hair length preset (`短毛` vs `长毛`).
    @Published public var furLength: CatFurLength {
        didSet { defaults.set(furLength.rawValue, forKey: Keys.furLength) }
    }

    /// Cat render scale multiplier (`0.6` to `1.6`, default `1.0`).
    @Published public var sizeScale: Double {
        didSet { defaults.set(sizeScale, forKey: Keys.sizeScale) }
    }

    @Published public var followMode: CursorFollowMode {
        didSet { defaults.set(followMode.rawValue, forKey: Keys.followMode) }
    }

    @Published public var pointerDotStyle: PointerDotStyle {
        didSet { defaults.set(pointerDotStyle.rawValue, forKey: Keys.pointerDotStyle) }
    }

    /// Hides the native macOS system arrow pointer so the cat replaces the mouse cursor.
    @Published public var hideSystemCursor: Bool {
        didSet { defaults.set(hideSystemCursor, forKey: Keys.hideSystemCursor) }
    }

    @Published public var soundEnabled: Bool {
        didSet { defaults.set(soundEnabled, forKey: Keys.soundEnabled) }
    }

    /// Audio output gain (`0.0` to `1.0`).
    @Published public var soundVolume: Double {
        didSet { defaults.set(soundVolume, forKey: Keys.soundVolume) }
    }

    @Published public var reactToVolume: Bool {
        didSet { defaults.set(reactToVolume, forKey: Keys.reactToVolume) }
    }

    @Published public var reactToShake: Bool {
        didSet { defaults.set(reactToShake, forKey: Keys.reactToShake) }
    }

    @Published public var reactToScroll: Bool {
        didSet { defaults.set(reactToScroll, forKey: Keys.reactToScroll) }
    }

    @Published public var idleSleepEnabled: Bool {
        didSet { defaults.set(idleSleepEnabled, forKey: Keys.idleSleepEnabled) }
    }

    @Published public var showBones: Bool {
        didSet { defaults.set(showBones, forKey: Keys.showBones) }
    }

    /// Optional scheduled reminder timestamp; when reached, the cat meows 3 times.
    @Published public var reminderDate: Date? {
        didSet {
            if let date = reminderDate {
                defaults.set(date.timeIntervalSince1970, forKey: Keys.reminderTimestamp)
            } else {
                defaults.removeObject(forKey: Keys.reminderTimestamp)
            }
        }
    }

    /// UI picker scratch time (defaults to 15 minutes from now) so SwiftUI views need no `@State`.
    @Published public var reminderPickerDate: Date = Date().addingTimeInterval(15 * 60)

    // Persisted expand/collapse states for each Menu Bar popover card (keeps popover compact & tidy!)
    @Published public var showCoatSection: Bool {
        didSet { defaults.set(showCoatSection, forKey: Keys.showCoatSection) }
    }
    @Published public var showSizeSection: Bool {
        didSet { defaults.set(showSizeSection, forKey: Keys.showSizeSection) }
    }
    @Published public var showAudioSection: Bool {
        didSet { defaults.set(showAudioSection, forKey: Keys.showAudioSection) }
    }
    @Published public var showReminderSection: Bool {
        didSet { defaults.set(showReminderSection, forKey: Keys.showReminderSection) }
    }
    @Published public var showQuickActionsSection: Bool {
        didSet { defaults.set(showQuickActionsSection, forKey: Keys.showQuickActionsSection) }
    }

    public init(defaults: UserDefaults = .standard, customCoatsURL: URL? = nil) {
        self.defaults = defaults
        self.isEnabled = defaults.object(forKey: Keys.isEnabled) as? Bool ?? true
        self.species = (defaults.string(forKey: Keys.species).flatMap(PetSpecies.init)) ?? .cat
        self.coat = (defaults.string(forKey: Keys.coat).flatMap(CatCoat.init)) ?? .black
        let savedFrenchie = defaults.string(forKey: Keys.frenchieCoat)
        let restoredFrenchie = savedFrenchie.map(FrenchieCoat.restored(from:)) ?? .puppy
        self.frenchieCoat = restoredFrenchie
        if let savedFrenchie, savedFrenchie != restoredFrenchie.rawValue {
            defaults.set(restoredFrenchie.rawValue, forKey: Keys.frenchieCoat)
        }
        self.activeCustomCoatID = defaults.string(forKey: Keys.activeCustomCoatID)
        self.proportion = (defaults.string(forKey: Keys.proportion).flatMap(CatProportion.init)) ?? .round
        face = defaults.string(forKey: Keys.face).flatMap(CatFace.init) ?? .natural
        personality = defaults.string(forKey: Keys.personality).flatMap(CatPersonality.init) ?? .gentle
        avoidEditing = defaults.object(forKey: Keys.avoidEditing) as? Bool ?? true
        self.furLength = (defaults.string(forKey: Keys.furLength).flatMap(CatFurLength.init)) ?? .short
        let savedScale = defaults.object(forKey: Keys.sizeScale) as? Double ?? 1.0
        self.sizeScale = min(max(savedScale, 0.6), 1.6)
        self.followMode = (defaults.string(forKey: Keys.followMode).flatMap(CursorFollowMode.init)) ?? .onPointer
        if let savedDot = defaults.string(forKey: Keys.pointerDotStyle).flatMap(PointerDotStyle.init) {
            self.pointerDotStyle = savedDot
        } else {
            let legacyDot = defaults.object(forKey: Keys.showHotspotDot) as? Bool ?? true
            self.pointerDotStyle = legacyDot ? .yarn : .off
        }
        self.hideSystemCursor = defaults.object(forKey: Keys.hideSystemCursor) as? Bool ?? true
        self.soundEnabled = defaults.object(forKey: Keys.soundEnabled) as? Bool ?? true
        let savedVol = defaults.object(forKey: Keys.soundVolume) as? Double ?? 0.65
        self.soundVolume = min(max(savedVol, 0.0), 1.0)
        self.reactToVolume = defaults.object(forKey: Keys.reactToVolume) as? Bool ?? true
        self.reactToShake = defaults.object(forKey: Keys.reactToShake) as? Bool ?? true
        self.reactToScroll = defaults.object(forKey: Keys.reactToScroll) as? Bool ?? true
        self.idleSleepEnabled = defaults.object(forKey: Keys.idleSleepEnabled) as? Bool ?? true
        self.showBones = defaults.object(forKey: Keys.showBones) as? Bool ?? false
        if let ts = defaults.object(forKey: Keys.reminderTimestamp) as? Double {
            let saved = Date(timeIntervalSince1970: ts)
            self.reminderDate = saved > Date() ? saved : nil
        } else {
            self.reminderDate = nil
        }
        self.showCoatSection = defaults.object(forKey: Keys.showCoatSection) as? Bool ?? true
        self.showSizeSection = defaults.object(forKey: Keys.showSizeSection) as? Bool ?? false
        self.showAudioSection = defaults.object(forKey: Keys.showAudioSection) as? Bool ?? false
        self.showReminderSection = defaults.object(forKey: Keys.showReminderSection) as? Bool ?? false
        self.showQuickActionsSection = defaults.object(forKey: Keys.showQuickActionsSection) as? Bool ?? true
        // An offline edit should take effect once. A later manual menu selection wins on relaunch.
        let changed = CustomCoatStore.modificationDate(from: customCoatsURL) != defaults.object(forKey: Keys.lastCoatChange) as? Date
        self.reloadCustomCoatsFromDisk(syncActiveFromFile: changed, from: customCoatsURL)
    }

    public func setReminder(minutesFromNow minutes: Int) {
        let target = Date().addingTimeInterval(Double(max(1, minutes)) * 60.0)
        self.reminderDate = target
        self.reminderPickerDate = target
    }

    public func setReminder(clockTime picked: Date) {
        let cal = Calendar.current
        let comps = cal.dateComponents([.hour, .minute], from: picked)
        let now = Date()
        var targetComps = cal.dateComponents([.year, .month, .day], from: now)
        targetComps.hour = comps.hour
        targetComps.minute = comps.minute
        targetComps.second = 0
        if var candidate = cal.date(from: targetComps) {
            if candidate <= now {
                candidate = cal.date(byAdding: .day, value: 1, to: candidate) ?? candidate.addingTimeInterval(86400)
            }
            self.reminderDate = candidate
            self.reminderPickerDate = candidate
        }
    }

    public func clearReminder() {
        self.reminderDate = nil
    }

    public func reloadCustomCoatsFromDisk(syncActiveFromFile: Bool, from url: URL? = nil) {
        let doc = CustomCoatStore.loadDocument(from: url)
        defaults.set(CustomCoatStore.modificationDate(from: url), forKey: Keys.lastCoatChange)
        self.customCoats = doc.profiles
        if syncActiveFromFile, let targetID = doc.activeCustomId, doc.profiles.contains(where: { $0.id == targetID }) {
            selectCustomCoat(targetID)
        } else if let cur = self.activeCustomCoatID, !doc.profiles.contains(where: { $0.id == cur }) {
            self.activeCustomCoatID = nil
        }
    }

    public func selectBuiltInCoat(_ newCoat: CatCoat) {
        species = .cat
        activeCustomCoatID = nil
        coat = newCoat
    }

    public func selectBuiltInFrenchieCoat(_ newCoat: FrenchieCoat) {
        species = .frenchie
        activeCustomCoatID = nil
        frenchieCoat = newCoat
    }

    public func selectSpecies(_ newSpecies: PetSpecies) {
        guard species != newSpecies else { return }
        species = newSpecies
        if let id = activeCustomCoatID,
           let profile = customCoats.first(where: { $0.id == id }),
           profile.resolvedSpecies != newSpecies {
            activeCustomCoatID = nil
        }
    }

    public func selectCustomCoat(_ id: String) {
        if let profile = customCoats.first(where: { $0.id == id }) {
            species = profile.resolvedSpecies
            activeCustomCoatID = id
            if let value = profile.faceShape.flatMap(CatFace.init) { face = value }
            if let value = profile.personality.flatMap(CatPersonality.init) { personality = value }
            if let fl = profile.furLength.flatMap(CatFurLength.init) {
                furLength = fl
            }
            if let pr = profile.resolvedProportion {
                proportion = pr
            }
        }
    }

    public func toggleCoatBlackOrange() {
        activeCustomCoatID = nil
        coat = (coat == .black) ? .orange : .black
    }
}

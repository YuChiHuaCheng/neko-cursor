import Foundation
import CoreGraphics

/// Configurable white-spotting markings for custom cat profiles (e.g., 狸花加白, 蓝白, 橘白, 奶牛, 布偶).
public struct WhiteMarkingSpec: Codable, Equatable, Hashable, Sendable {
    public var colorHex: String
    public var belly: Bool
    public var bellyScale: Double
    public var chestBib: Bool
    public var chestScale: Double
    public var muzzle: Bool
    public var muzzleScale: Double
    public var noseBlaze: Bool
    public var socks: Bool
    public var sockHeight: Double

    public init(
        colorHex: String = "#FAF8F4",
        belly: Bool = true,
        bellyScale: Double = 1.0,
        chestBib: Bool = true,
        chestScale: Double = 1.0,
        muzzle: Bool = true,
        muzzleScale: Double = 1.0,
        noseBlaze: Bool = false,
        socks: Bool = true,
        sockHeight: Double = 0.36
    ) {
        self.colorHex = colorHex
        self.belly = belly
        self.bellyScale = bellyScale
        self.chestBib = chestBib
        self.chestScale = chestScale
        self.muzzle = muzzle
        self.muzzleScale = muzzleScale
        self.noseBlaze = noseBlaze
        self.socks = socks
        self.sockHeight = sockHeight
    }
}

/// Optional accent patches for Calico (三花), Siamese/Ragdoll (重点色), Cow (奶牛斑), Xianchan (衔蝉), or odd-colored ears/tail tip.
public struct PatchMarkingSpec: Codable, Equatable, Hashable, Sendable {
    public var earLeftHex: String?
    public var earRightHex: String?
    public var faceMaskHex: String?
    public var faceMaskScale: Double?
    public var tailTipHex: String?
    public var saddleHex: String?
    public var cheekPatchHex: String?
    /// `"left"`, `"right"`, or `"both"`
    public var cheekPatchSide: String?
    /// Optional Xianchan (衔蝉) / mustache smudge hugging the upper lip/mouth over a white muzzle.
    public var mouthPatchHex: String?
    public var mouthPatchScale: Double?
    /// Optional dainty nose tip accent color (e.g. terracotta pink `"#C26B56"`).
    public var noseHex: String?

    public init(
        earLeftHex: String? = nil,
        earRightHex: String? = nil,
        faceMaskHex: String? = nil,
        faceMaskScale: Double? = 1.0,
        tailTipHex: String? = nil,
        saddleHex: String? = nil,
        cheekPatchHex: String? = nil,
        cheekPatchSide: String? = "left",
        mouthPatchHex: String? = nil,
        mouthPatchScale: Double? = 1.0,
        noseHex: String? = nil
    ) {
        self.earLeftHex = earLeftHex
        self.earRightHex = earRightHex
        self.faceMaskHex = faceMaskHex
        self.faceMaskScale = faceMaskScale
        self.tailTipHex = tailTipHex
        self.saddleHex = saddleHex
        self.cheekPatchHex = cheekPatchHex
        self.cheekPatchSide = cheekPatchSide
        self.mouthPatchHex = mouthPatchHex
        self.mouthPatchScale = mouthPatchScale
        self.noseHex = noseHex
    }
}

/// Declarative, cross-platform custom cat profile shared identically between macOS and Windows
/// and authored/fine-tuned by the companion AI Skill (`cat-cursor-customizer`).
public struct CustomCatProfile: Codable, Equatable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var furHex: String
    public var rimHex: String
    public var eyeHex: String
    /// Optional different right-eye iris color for odd-eyed (鸳鸯眼) cats.
    public var rightEyeHex: String?
    public var lidHex: String
    /// Set to `nil` for Midnight-style hollow glowing ring eyes; set to a hex string for standard iris + pupil eyes.
    public var pupilHex: String?
    public var mouthHex: String
    public var stickerHex: String
    public var voicePitch: Double
    /// Optional 3D surface-wrapped tabby stripe color (e.g., `"#3D3126"`).
    public var stripeHex: String?
    public var whiteMarkings: WhiteMarkingSpec?
    public var patches: PatchMarkingSpec?
    /// Optional species override (`"cat"` or `"frenchie"`). Missing values default to `.cat`.
    public var species: String?
    public var resolvedSpecies: PetSpecies {
        species.flatMap(PetSpecies.init) ?? .cat
    }
    /// Optional hair length override (`"short"` or `"long"`) for long-haired breeds (Ragdoll, Maine Coon, Persian).
    public var furLength: String?
    /// Optional CatProportion raw value.
    public var proportion: String?
    // Missing values inherit the menu setting. Retired body types use the round silhouette.
    public var resolvedProportion: CatProportion? {
        proportion.map { CatProportion(rawValue: $0) ?? .round }
    }
    public var faceShape: String?
    public var personality: String?

    public init(
        id: String,
        name: String,
        furHex: String,
        rimHex: String = "#4E4E52",
        eyeHex: String = "#F4E8BE",
        rightEyeHex: String? = nil,
        lidHex: String = "#2A2520",
        pupilHex: String? = "#171411",
        mouthHex: String = "#A64B58",
        stickerHex: String = "#F6F6F3",
        voicePitch: Double = 1.0,
        stripeHex: String? = nil,
        whiteMarkings: WhiteMarkingSpec? = nil,
        patches: PatchMarkingSpec? = nil,
        species: String? = nil,
        furLength: String? = nil,
        proportion: String? = nil,
        faceShape: String? = nil,
        personality: String? = nil
    ) {
        self.id = id
        self.name = name
        self.furHex = furHex
        self.rimHex = rimHex
        self.eyeHex = eyeHex
        self.rightEyeHex = rightEyeHex
        self.lidHex = lidHex
        self.pupilHex = pupilHex
        self.mouthHex = mouthHex
        self.stickerHex = stickerHex
        self.voicePitch = voicePitch
        self.stripeHex = stripeHex
        self.whiteMarkings = whiteMarkings
        self.patches = patches
        self.species = species
        self.furLength = furLength
        self.proportion = proportion
        self.faceShape = faceShape
        self.personality = personality
    }
}

/// Top-level JSON file schema stored at `~/Library/Application Support/CatCursor/custom-coats.json`
/// (and `%APPDATA%\CatCursor\custom-coats.json` on Windows).
public struct CustomCoatFileDocument: Codable, Equatable, Sendable {
    public var activeCustomId: String?
    public var profiles: [CustomCatProfile]

    public init(activeCustomId: String? = nil, profiles: [CustomCatProfile] = []) {
        self.activeCustomId = activeCustomId
        self.profiles = profiles
    }
}

public enum CustomCoatStore {
    private static let cachedDefaultFileURL: URL = {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return appSupport
            .appendingPathComponent("CatCursor", isDirectory: true)
            .appendingPathComponent("custom-coats.json")
    }()

    public static var fileURL: URL {
        if let override = ProcessInfo.processInfo.environment["CATCURSOR_CUSTOM_COATS"], !override.isEmpty {
            return URL(fileURLWithPath: override)
        }
        return cachedDefaultFileURL
    }

    public static func ensureDirectoryExists() {
        let dir = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    public static func modificationDate(from url: URL? = nil) -> Date? {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: (url ?? fileURL).path) else {
            return nil
        }
        return attrs[.modificationDate] as? Date
    }

    public static func loadDocument(from url: URL? = nil) -> CustomCoatFileDocument {
        let target = url ?? fileURL
        guard let data = try? Data(contentsOf: target) else {
            return CustomCoatFileDocument()
        }
        let decoder = JSONDecoder()
        if let doc = try? decoder.decode(CustomCoatFileDocument.self, from: data) {
            return doc
        }
        // Also accept a bare single CustomCatProfile JSON for convenience in `--preview-custom`
        if let single = try? decoder.decode(CustomCatProfile.self, from: data) {
            return CustomCoatFileDocument(activeCustomId: single.id, profiles: [single])
        }
        return CustomCoatFileDocument()
    }

    public static func saveDocument(_ doc: CustomCoatFileDocument, to url: URL? = nil) {
        let target = url ?? fileURL
        try? FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(doc) {
            try? data.write(to: target, options: .atomic)
        }
    }

    public static func parseHexColor(_ hexString: String, fallback: CGColor) -> CGColor {
        var val: UInt32 = 0
        var digits = 0
        for byte in hexString.utf8 {
            if byte == 0x23 || byte == 0x20 || byte == 0x09 || byte == 0x0A || byte == 0x0D {
                continue
            }
            let nibble: UInt32
            if byte >= 0x30 && byte <= 0x39 {
                nibble = UInt32(byte - 0x30)
            } else if byte >= 0x41 && byte <= 0x46 {
                nibble = UInt32(byte - 0x41 + 10)
            } else if byte >= 0x61 && byte <= 0x66 {
                nibble = UInt32(byte - 0x61 + 10)
            } else {
                return fallback
            }
            val = (val << 4) | nibble
            digits += 1
            if digits > 6 { return fallback }
        }
        guard digits == 6 else { return fallback }
        let r = CGFloat((val >> 16) & 0xFF) / 255.0
        let g = CGFloat((val >> 8) & 0xFF) / 255.0
        let b = CGFloat(val & 0xFF) / 255.0
        return CGColor(srgbRed: r, green: g, blue: b, alpha: 1.0)
    }
}

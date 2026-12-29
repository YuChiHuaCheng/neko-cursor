import Foundation
import CoreGraphics

/// All animation clips matching the cat-cursor-xi.vercel.app CatClips catalog (plus Drag).
public enum CatClip: String, CaseIterable, Codable, Sendable, Identifiable {
    case idle
    case walk
    case run
    case sit
    case loaf
    case loading
    case lieDown
    case sleep
    case wakeUp
    case leftPaw
    case rightPaw
    case bothPaws
    case drag
    case spinAndFall
    case purrAndTurn
    case stretch
    case meow
    case roll
    case wash, lick, brake, peek

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .idle: return "待机"
        case .walk: return "散步"
        case .run: return "奔跑"
        case .sit: return "坐下"
        case .loaf: return "农民揣"
        case .loading: return "加载中"
        case .lieDown: return "趴下"
        case .sleep: return "睡觉"
        case .wakeUp: return "醒来"
        case .leftPaw: return "左爪拍"
        case .rightPaw: return "右爪拍"
        case .bothPaws: return "双爪拍"
        case .drag: return "拖拽"
        case .spinAndFall: return "转晕倒地"
        case .purrAndTurn: return "呼噜转圈"
        case .stretch: return "伸懒腰"
        case .meow: return "喵呜"
        case .roll: return "打滚"
        case .wash: return "洗脸"
        case .lick: return "舔爪"
        case .brake: return "急刹车"
        case .peek: return "探头"
        }
    }

    /// Whether this animation clip applies to the given companion species.
    public func isSupported(for species: PetSpecies) -> Bool {
        if species == .frenchie {
            switch self {
            case .loaf, .wash, .lick:
                return false
            default:
                return true
            }
        }
        return true
    }

    /// Species-appropriate display label (e.g. "汪汪" / "开心转圈" for Frenchie).
    public func displayName(for species: PetSpecies) -> String {
        if species == .frenchie {
            switch self {
            case .meow: return "汪汪"
            case .purrAndTurn: return "开心转圈"
            default: break
            }
        }
        return displayName
    }

    /// Exact logical frame count from cat-cursor-xi.vercel.app `CatClips`.
    public var frameCount: Int {
        switch self {
        case .idle: return 32
        case .walk: return 16
        case .run: return 12
        case .sit: return 32
        case .loaf: return 32
        case .loading: return 32
        case .lieDown: return 32
        case .sleep: return 32
        case .wakeUp: return 42
        case .leftPaw: return 16
        case .rightPaw: return 16
        case .bothPaws: return 20
        case .drag: return 16
        case .spinAndFall: return 48
        case .purrAndTurn: return 40
        case .stretch: return 24
        case .meow: return 28
        case .roll: return 24
        case .wash: return 48
        case .lick: return 36
        case .brake: return 16
        case .peek: return 32
        }
    }

    /// Exact playback duration in seconds from cat-cursor-xi.vercel.app `CatClips`.
    public var duration: Double {
        switch self {
        case .idle: return 4.0
        case .walk: return 0.72
        case .run: return 0.44
        case .sit: return 4.0
        case .loaf: return 4.0
        case .loading: return 3.2
        case .lieDown: return 1.5
        case .sleep: return 3.6
        case .wakeUp: return 2.8
        case .leftPaw: return 0.42
        case .rightPaw: return 0.42
        case .bothPaws: return 0.52
        case .drag: return 0.72
        case .spinAndFall: return 3.6
        case .purrAndTurn: return 2.6
        case .stretch: return 2.8
        case .meow: return 1.1
        case .roll: return 0.64
        case .wash: return 2.55
        case .lick: return 1.55
        case .brake: return 0.52
        case .peek: return 1.35
        }
    }

    /// Whether this clip loops continuously rather than finishing as a one-shot action.
    public var loops: Bool {
        switch self {
        case .idle, .walk, .run, .sit, .loaf, .loading, .sleep, .stretch, .roll, .drag:
            return true
        case .lieDown, .wakeUp, .leftPaw, .rightPaw, .bothPaws, .spinAndFall, .purrAndTurn, .meow, .wash, .lick, .brake, .peek:
            return false
        }
    }
}

public enum CatProportion: String, CaseIterable, Codable, Sendable, Identifiable {
    case slim, classic, round
    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .slim: return "纤细"
        case .classic: return "经典"
        case .round: return "圆润"
        }
    }
    public var softness: Double {
        switch self {
        case .slim, .classic: return 0
        case .round: return 0.35
        }
    }
}

public enum CatFace: String, CaseIterable, Sendable {
    case natural, pointed, round, bun
    public var displayName: String {
        switch self {
        case .natural: return "随体型"
        case .pointed: return "尖脸"
        case .round: return "圆脸"
        case .bun: return "包子脸"
        }
    }
}

public enum CatPersonality: String, CaseIterable, Sendable {
    case calm, gentle, lively
    public var displayName: String {
        switch self {
        case .calm: return "安静"
        case .gentle: return "温顺"
        case .lively: return "活泼"
        }
    }
}

/// Coat hair length preset (短毛顺滑 vs 长毛蓬松大围脖大尾巴).
public enum CatFurLength: String, CaseIterable, Codable, Sendable, Identifiable {
    case short
    case long

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .short: return "短毛"
        case .long: return "长毛"
        }
    }

    public var subtitle: String {
        switch self {
        case .short: return "顺滑干练短毛"
        case .long: return "蓬松围脖大尾巴"
        }
    }
}

/// Supported desktop companion species.
public enum PetSpecies: String, CaseIterable, Codable, Sendable, Identifiable {
    case cat
    case frenchie

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .cat: return "猫咪"
        case .frenchie: return "法斗"
        }
    }
}

/// Built-in French Bulldog coat presets.
public enum FrenchieCoat: String, CaseIterable, Codable, Sendable, Identifiable {
    case puppy
    case white
    case black

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .puppy: return "小法斗"
        case .white: return "奶白法斗"
        case .black: return "炭黑法斗"
        }
    }

    public var next: Self {
        switch self {
        case .puppy: return .white
        case .white: return .black
        case .black: return .puppy
        }
    }

    // Resolve saved selections from the retired presets without offering them in the picker.
    static func restored(from value: String) -> Self {
        switch value {
        case "cream", "pied": return .white
        case "brindle": return .black
        case "fawn": return .puppy
        default: return Self(rawValue: value) ?? .puppy
        }
    }
}

/// Available feline coat palettes (Black & Orange match cat-cursor-xi.vercel.app verbatim, plus LiHua White).
public enum CatCoat: String, CaseIterable, Codable, Sendable, Identifiable {
    case black
    case lihuaWhite
    case orange
    case tuxedo
    case white
    case gray

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .black: return "黑猫"
        case .lihuaWhite: return "狸花加白"
        case .orange: return "橘猫"
        case .tuxedo: return "奶牛猫"
        case .white: return "白猫"
        case .gray: return "银渐层"
        }
    }
}

/// Positioning mode of the cat overlay relative to the macOS pointer hotspot.
public enum CursorFollowMode: String, CaseIterable, Codable, Sendable, Identifiable {
    case onPointer
    case companion

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .onPointer: return "贴紧光标"
        case .companion: return "伴随模式"
        }
    }

    /// Screen-space extra offset in AppKit Y-up points applied in addition to paw-hotspot alignment
    /// (positive X = right, positive Y = up, keeping companion cat consistently to the upper-right of the cursor).
    public var offsetPoints: CGPoint {
        switch self {
        case .onPointer:
            return .zero
        case .companion:
            return CGPoint(x: 26, y: 20)
        }
    }
}

/// Visual style of the independent zero-lag pointer target that the cat chases.
public enum PointerDotStyle: String, CaseIterable, Codable, Sendable, Identifiable {
    case off
    case classic
    case yarn
    case laser

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .off: return "隐藏"
        case .classic: return "圆点"
        case .yarn: return "毛线球"
        case .laser: return "激光点"
        }
    }
}

/// Lightweight 3D vector used by the procedural skeleton, IK solver, and projection pipeline.
public struct Vec3: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var z: Double

    public static let zero = Vec3(0, 0, 0)

    @inlinable
    public init(_ x: Double, _ y: Double, _ z: Double) {
        self.x = x
        self.y = y
        self.z = z
    }

    @inlinable
    public static func + (lhs: Vec3, rhs: Vec3) -> Vec3 {
        Vec3(lhs.x + rhs.x, lhs.y + rhs.y, lhs.z + rhs.z)
    }

    @inlinable
    public static func - (lhs: Vec3, rhs: Vec3) -> Vec3 {
        Vec3(lhs.x - rhs.x, lhs.y - rhs.y, lhs.z - rhs.z)
    }

    @inlinable
    public static func * (lhs: Vec3, rhs: Double) -> Vec3 {
        Vec3(lhs.x * rhs, lhs.y * rhs, lhs.z * rhs)
    }

    @inlinable
    public static func * (lhs: Double, rhs: Vec3) -> Vec3 {
        Vec3(lhs * rhs.x, lhs * rhs.y, lhs * rhs.z)
    }

    @inlinable
    public var length: Double {
        (x * x + y * y + z * z).squareRoot()
    }

    @inlinable
    public func normalized(fallback: Vec3 = Vec3(0, 0, 1)) -> Vec3 {
        let len = length
        guard len > 1e-6 else { return fallback }
        return Vec3(x / len, y / len, z / len)
    }

    @inlinable
    public func dot(_ other: Vec3) -> Double {
        x * other.x + y * other.y + z * other.z
    }

    @inlinable
    public func cross(_ other: Vec3) -> Vec3 {
        Vec3(
            y * other.z - z * other.y,
            z * other.x - x * other.z,
            x * other.y - y * other.x
        )
    }

    @inlinable
    public func lerped(to target: Vec3, t: Double) -> Vec3 {
        Vec3(
            x + (target.x - x) * t,
            y + (target.y - y) * t,
            z + (target.z - z) * t
        )
    }

    /// Quadratic Bezier evaluation at `t`.
    @inlinable
    public static func bezier(_ a: Vec3, _ b: Vec3, _ c: Vec3, t: Double) -> Vec3 {
        let k = 1.0 - t
        let w0 = k * k
        let w1 = 2.0 * k * t
        let w2 = t * t
        return Vec3(
            a.x * w0 + b.x * w1 + c.x * w2,
            a.y * w0 + b.y * w1 + c.y * w2,
            a.z * w0 + b.z * w1 + c.z * w2
        )
    }

    /// Rodrigues rotation around unit axis `axis` by `angle` radians.
    @inlinable
    public func rotated(around axis: Vec3, by angle: Double) -> Vec3 {
        let c = cos(angle)
        let s = sin(angle)
        let d = self.dot(axis) * (1.0 - c)
        let cr = axis.cross(self)
        return Vec3(
            x * c + cr.x * s + axis.x * d,
            y * c + cr.y * s + axis.y * d,
            z * c + cr.z * s + axis.z * d
        )
    }

    /// Rotate around Y axis (yaw) by radians.
    @inlinable
    public func rotatedY(_ radians: Double) -> Vec3 {
        let c = cos(radians)
        let s = sin(radians)
        return Vec3(x * c + z * s, y, -x * s + z * c)
    }

    /// Rotate around X axis (pitch) by radians.
    @inlinable
    public func rotatedX(_ radians: Double) -> Vec3 {
        let c = cos(radians)
        let s = sin(radians)
        return Vec3(x, y * c - z * s, y * s + z * c)
    }

    /// Rotate around Z axis (roll) by radians.
    @inlinable
    public func rotatedZ(_ radians: Double) -> Vec3 {
        let c = cos(radians)
        let s = sin(radians)
        return Vec3(x * c - y * s, x * s + y * c, z)
    }
}

/// Facial expression summary (derived from continuous `CatPose.eyes` & `CatPose.mouth`).
public enum CatExpression: String, Sendable {
    case neutral
    case blink
    case happy
    case sleepy
    case asleep
    case meow
    case dizzy
    case loading
}

/// Sound cues emitted by the state machine for the audio engine.
public enum CatSoundCue: Equatable, Sendable {
    case meow(pitch: Float)
    case purr
    case pawTap(intensity: Float)
    case spinDizzy
    case rollWhoosh
    case wakeStretch
}

/// Exact FX channel set ported from cat-cursor-xi.vercel.app `CatPose.fx`.
public struct CatFXState: Equatable, Sendable {
    public var zzz: Double = 0
    public var hearts: Double = 0
    public var stars: Double = 0
    public var impactL: Double = 0
    public var impactR: Double = 0
    public var purr: Double = 0
    public var meow: Double = 0
    public var loud: Double = 1
    public var boil: Double = 0
    public var phase: Double = 0

    public init(
        zzz: Double = 0,
        hearts: Double = 0,
        stars: Double = 0,
        impactL: Double = 0,
        impactR: Double = 0,
        purr: Double = 0,
        meow: Double = 0,
        loud: Double = 1,
        boil: Double = 0,
        phase: Double = 0
    ) {
        self.zzz = zzz
        self.hearts = hearts
        self.stars = stars
        self.impactL = impactL
        self.impactR = impactR
        self.purr = purr
        self.meow = meow
        self.loud = loud
        self.boil = boil
        self.phase = phase
    }
}

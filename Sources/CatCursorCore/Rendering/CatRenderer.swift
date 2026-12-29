import Foundation
import CoreGraphics

/// Coat palette matching cat-cursor-xi.vercel.app `CatRig.COATS` (plus Snow, Tuxedo, and Gray Tabby).
public struct CatPalette: Sendable {
    public let fur: CGColor
    public let rim: CGColor
    public let eye: CGColor
    public let rightEye: CGColor?
    public let lid: CGColor
    public let pupil: CGColor?
    public let spinLight: (Double, Double, Double)
    public let spinDark: (Double, Double, Double)
    public let stripe: CGColor?
    public let mouth: CGColor
    public let sticker: CGColor

    public init(
        fur: CGColor,
        rim: CGColor,
        eye: CGColor,
        rightEye: CGColor? = nil,
        lid: CGColor,
        pupil: CGColor?,
        spinLight: (Double, Double, Double),
        spinDark: (Double, Double, Double),
        stripe: CGColor?,
        mouth: CGColor,
        sticker: CGColor
    ) {
        self.fur = fur
        self.rim = rim
        self.eye = eye
        self.rightEye = rightEye
        self.lid = lid
        self.pupil = pupil
        self.spinLight = spinLight
        self.spinDark = spinDark
        self.stripe = stripe
        self.mouth = mouth
        self.sticker = sticker
    }

    static func hex(_ rgb: UInt32, alpha: CGFloat = 1.0) -> CGColor {
        let r = CGFloat((rgb >> 16) & 0xFF) / 255.0
        let g = CGFloat((rgb >> 8) & 0xFF) / 255.0
        let b = CGFloat(rgb & 0xFF) / 255.0
        return CGColor(srgbRed: r, green: g, blue: b, alpha: alpha)
    }

    public static let colInk = hex(0x050505)
    public static let colSticker = hex(0xF6F6F3)
    public static let colAmber = hex(0xEAB73C)
    public static let colGrey = hex(0x8D8D8D)

    public static func palette(for coat: CatCoat) -> CatPalette {
        switch coat {
        case .black:
            // Exact `QV.black` from cat-cursor-xi.vercel.app
            return CatPalette(
                fur: hex(0x050505),
                rim: hex(0x414141),
                eye: hex(0xEAB73C),
                lid: hex(0xEAB73C),
                pupil: nil,
                spinLight: (255, 255, 255),
                spinDark: (62, 62, 62),
                stripe: nil,
                mouth: hex(0xA32A38),
                sticker: hex(0xF6F6F3)
            )
        case .lihuaWhite:
            // Chinese Li Hua Tabby & White (狸花加白): warm grey-brown tabby + dark stripes + snowy white bib, belly, chin & socks
            return CatPalette(
                fur: hex(0xA18D76),
                rim: hex(0x524538),
                eye: hex(0xF5EDC8),
                lid: hex(0x2E261E),
                pupil: hex(0x18130E),
                spinLight: (255, 255, 255),
                spinDark: (86, 72, 58),
                stripe: hex(0x3D3126),
                mouth: hex(0xA64B58),
                sticker: hex(0xF6F6F3)
            )
        case .orange:
            // Exact `QV.orange` from cat-cursor-xi.vercel.app
            return CatPalette(
                fur: hex(0xEE8E35),
                rim: hex(0xB4520F),
                eye: hex(0xFFF3D6),
                lid: hex(0x4A1F06),
                pupil: hex(0x1D0D04),
                spinLight: (255, 255, 255),
                spinDark: (190, 92, 20),
                stripe: hex(0xC55F14),
                mouth: hex(0x6B1420),
                sticker: hex(0xF6F6F3)
            )
        case .tuxedo:
            return CatPalette(
                fur: hex(0x101116),
                rim: hex(0x4D505C),
                eye: hex(0xEAB73C),
                lid: hex(0xEAB73C),
                pupil: nil,
                spinLight: (255, 255, 255),
                spinDark: (72, 74, 84),
                stripe: nil,
                mouth: hex(0xA32A38),
                sticker: hex(0xF6F6F3)
            )
        case .white:
            return CatPalette(
                fur: hex(0xF7F5F0),
                rim: hex(0xCBC7BE),
                eye: hex(0x285B8E),
                lid: hex(0x3D3A35),
                pupil: hex(0x162E47),
                spinLight: (70, 70, 74),
                spinDark: (205, 202, 196),
                stripe: nil,
                mouth: hex(0xB84A5A),
                sticker: hex(0xDCDAD4)
            )
        case .gray:
            return CatPalette(
                fur: hex(0x888D96),
                rim: hex(0x5E636C),
                eye: hex(0xFAF6E6),
                lid: hex(0x2A2D33),
                pupil: hex(0x1B1E22),
                spinLight: (255, 255, 255),
                spinDark: (92, 96, 106),
                stripe: hex(0x4E535E),
                mouth: hex(0x8F2D3A),
                sticker: hex(0xF6F6F3)
            )
        }
    }

    public static func palette(for coat: FrenchieCoat) -> CatPalette {
        FrenchiePalette.colors(for: coat).base
    }

    public static func palette(for custom: CustomCatProfile) -> CatPalette {
        let fur = CustomCoatStore.parseHexColor(custom.furHex, fallback: hex(0x888D96))
        let rim = CustomCoatStore.parseHexColor(custom.rimHex, fallback: hex(0x525258))
        let eye = CustomCoatStore.parseHexColor(custom.eyeHex, fallback: hex(0xF5EDC8))
        let rightEye = custom.rightEyeHex.map { CustomCoatStore.parseHexColor($0, fallback: eye) }
        let lid = CustomCoatStore.parseHexColor(custom.lidHex, fallback: hex(0x2E261E))
        let pupil = custom.pupilHex.map { CustomCoatStore.parseHexColor($0, fallback: hex(0x18130E)) }
        let stripe = custom.stripeHex.map { CustomCoatStore.parseHexColor($0, fallback: hex(0x3D3126)) }
        let mouth = CustomCoatStore.parseHexColor(custom.mouthHex, fallback: hex(0xA64B58))
        let sticker = CustomCoatStore.parseHexColor(custom.stickerHex, fallback: hex(0xF6F6F3))
        return CatPalette(
            fur: fur,
            rim: rim,
            eye: eye,
            rightEye: rightEye,
            lid: lid,
            pupil: pupil,
            spinLight: (255, 255, 255),
            spinDark: (82, 76, 70),
            stripe: stripe,
            mouth: mouth,
            sticker: sticker
        )
    }
}

// MARK: - Thread-Local Reusable SDF & Ellipsoid Scratch Workspace

private final class RigWorkspace {
    static let maxEllipsoids = 240
    static let numDirs = 48
    static let partBody = 0
    static let partTail = 5
    static let partSkull = 6
    static let partEarL = 7
    static let partEarR = 8
    static let sdfPad: Double = 7.0
    static let sdfFar: Float = 30.0

    struct Span {
        let part: Int
        let a: Int
        let b: Int
        let rim: Int
    }

    // Precomputed unit circle directions (48 angles)
    let cosDir: [Double]
    let sinDir: [Double]

    // Ellipsoid arrays (`IA` entries)
    var count: Int = 0
    var spans: [Span] = []
    var chestAt: Int = 0

    var part = [UInt8](repeating: 0, count: maxEllipsoids)
    var wy = [Double](repeating: 0, count: maxEllipsoids)
    var cx = [Double](repeating: 0, count: maxEllipsoids)
    var cy = [Double](repeating: 0, count: maxEllipsoids)
    var cz = [Double](repeating: 0, count: maxEllipsoids)
    var rad2 = [Double](repeating: 0, count: maxEllipsoids)
    var approxR = [Double](repeating: 0, count: maxEllipsoids)
    var cxx = [Double](repeating: 0, count: maxEllipsoids)
    var cxy = [Double](repeating: 0, count: maxEllipsoids)
    var cyy = [Double](repeating: 0, count: maxEllipsoids)
    var cxz = [Double](repeating: 0, count: maxEllipsoids)
    var cyz = [Double](repeating: 0, count: maxEllipsoids)
    var inv00 = [Double](repeating: 0, count: maxEllipsoids)
    var inv01 = [Double](repeating: 0, count: maxEllipsoids)
    var inv11 = [Double](repeating: 0, count: maxEllipsoids)
    var dzx = [Double](repeating: 0, count: maxEllipsoids)
    var dzy = [Double](repeating: 0, count: maxEllipsoids)
    var zVar = [Double](repeating: 0, count: maxEllipsoids)

    // Shadow ellipse arrays
    var shX = [Double](repeating: 0, count: maxEllipsoids)
    var shZ = [Double](repeating: 0, count: maxEllipsoids)
    var shXX = [Double](repeating: 0, count: maxEllipsoids)
    var shXZ = [Double](repeating: 0, count: maxEllipsoids)
    var shZZ = [Double](repeating: 0, count: maxEllipsoids)
    var shMinR = [Double](repeating: 0, count: maxEllipsoids)

    // Projected directional support caches (`maxEllipsoids * 48`)
    var supX = [Double](repeating: 0, count: maxEllipsoids * numDirs)
    var supY = [Double](repeating: 0, count: maxEllipsoids * numDirs)
    var supD = [Double](repeating: 0, count: maxEllipsoids * numDirs)
    var supAux = [Double](repeating: 0, count: maxEllipsoids * numDirs)

    // SDF grid buffers
    var gridW: Int = 0
    var gridH: Int = 0
    var gridX0: Double = 0
    var gridY0: Double = 0
    var gridStep: Double = 1.0
    var gridCap: Int = 0

    var partSDF: [[Float]] = []
    var mergedSDF: [Float] = []
    var sharpSDF: [Float] = []
    var blurTmp: [Float] = []
    var msNext: [Int32] = []

    // Reusable low-res soft ground shadow buffers (eliminates 8-11x overlapping CGPath AA rasterization!)
    var shadowBufA: [UInt8] = []
    var shadowBufB: [UInt8] = []

    // Thread-local palette cache for CustomCatProfile to avoid re-allocating CGColors every frame
    var cachedCustomProfile: CustomCatProfile?
    var cachedCustomPalette: CatPalette?

    func palette(for options: CatRenderer.RenderOptions) -> CatPalette {
        if let custom = options.customCoat {
            if cachedCustomProfile == custom, let cached = cachedCustomPalette {
                return cached
            }
            let built = CatPalette.palette(for: custom)
            cachedCustomProfile = custom
            cachedCustomPalette = built
            return built
        }
        if options.species == .frenchie {
            return CatPalette.palette(for: options.frenchieCoat)
        }
        return CatPalette.palette(for: options.coat)
    }

    init() {
        var c = [Double](repeating: 0, count: Self.numDirs)
        var s = [Double](repeating: 0, count: Self.numDirs)
        let tau = Double.pi * 2.0
        for i in 0..<Self.numDirs {
            let ang = Double(i) / Double(Self.numDirs) * tau
            c[i] = cos(ang)
            s[i] = sin(ang)
        }
        self.cosDir = c
        self.sinDir = s
        self.spans.reserveCapacity(24)
    }

    static func current() -> RigWorkspace {
        let key = "CatCursorCore.RigWorkspace"
        if let existing = Thread.current.threadDictionary[key] as? RigWorkspace {
            return existing
        }
        let ws = RigWorkspace()
        Thread.current.threadDictionary[key] = ws
        return ws
    }

    func ensureGrid(scale: Double) {
        var minX = 1e9, minY = 1e9, maxX = -1e9, maxY = -1e9
        for i in 0..<count {
            let rx = cxx[i].squareRoot()
            let ry = cyy[i].squareRoot()
            minX = min(minX, cx[i] - rx)
            maxX = max(maxX, cx[i] + rx)
            minY = min(minY, cy[i] - ry)
            maxY = max(maxY, cy[i] + ry)
        }
        let step = scale > 3.0 ? 0.55 : min(max(3.2 / scale, 1.0), 1.25)
        gridStep = step
        gridX0 = floor((minX - Self.sdfPad) / step) * step
        gridY0 = floor((minY - Self.sdfPad) / step) * step
        gridW = Int(ceil((maxX + Self.sdfPad - gridX0) / step)) + 1
        gridH = Int(ceil((maxY + Self.sdfPad - gridY0) / step)) + 1
        let total = gridW * gridH
        if total > gridCap {
            gridCap = Int(ceil(Double(total) * 1.3))
            partSDF = (0..<9).map { _ in [Float](repeating: Self.sdfFar, count: gridCap) }
            mergedSDF = [Float](repeating: Self.sdfFar, count: gridCap)
            sharpSDF = [Float](repeating: Self.sdfFar, count: gridCap)
            blurTmp = [Float](repeating: Self.sdfFar, count: gridCap)
            msNext = [Int32](repeating: -1, count: gridCap * 2)
        }
    }

    @inline(__always)
    func pushEllipsoid(
        partId: Int,
        pos r: Vec3,
        cxx inXX: Double,
        cxy inXY: Double,
        cxz inXZ: Double,
        cyy inYY: Double,
        cyz inYZ: Double,
        czz inZZ: Double,
        floorY g: Double?
    ) -> Int {
        let idx = count
        count += 1
        var y = inXX, f = inXY, k = inXZ, a = inYY, i = inYZ, h = inZZ
        if let floorY = g {
            let m = a.squareRoot()
            let p = r.y - floorY
            if p < m {
                let j = max(0.3, p / m)
                let u = pow(j, -0.22)
                f *= j * u
                i *= j * u
                a *= j * j
                y *= u * u
                k *= u * u
                h *= u * u
            }
        }
        let sinE = CatRigSpec.sinElev
        let cosE = CatRigSpec.cosElev

        part[idx] = UInt8(partId)
        wy[idx] = r.y
        cx[idx] = r.x
        cy[idx] = r.z * sinE - r.y * cosE
        cz[idx] = r.z * cosE + r.y * sinE

        let s00 = y
        let s01 = k * sinE - f * cosE
        let s11 = h * sinE * sinE - 2.0 * i * sinE * cosE + a * cosE * cosE
        let s02 = k * cosE + f * sinE
        let s12 = h * sinE * cosE + i * (sinE * sinE - cosE * cosE) - a * sinE * cosE
        let s22 = h * cosE * cosE + 2.0 * i * sinE * cosE + a * sinE * sinE

        cxx[idx] = s00
        cxy[idx] = s01
        cyy[idx] = s11
        cxz[idx] = s02
        cyz[idx] = s12

        let det = max(s00 * s11 - s01 * s01, 1e-6)
        let i00 = s11 / det
        let i01 = -s01 / det
        let i11 = s00 / det
        inv00[idx] = i00
        inv01[idx] = i01
        inv11[idx] = i11

        let mx = i00 * s02 + i01 * s12
        let my = i01 * s02 + i11 * s12
        dzx[idx] = mx
        dzy[idx] = my
        zVar[idx] = max(0.0, s22 - (mx * s02 + my * s12))
        rad2[idx] = s00 + s11
        approxR[idx] = ((s00 + s11) * 0.5).squareRoot()

        // Ground shadow covariance (`L = 0.34, j = 0.13, EA = 34`)
        let b = exp(-max(0.0, r.y) / 34.0)
        let lx = 0.34 * b
        let lz = 0.13 * b
        let q = 34.0 * (1.0 - b)
        shX[idx] = r.x + 0.34 * q
        shZ[idx] = r.z + 0.13 * q
        let wxx = y + 2.0 * lx * f + lx * lx * a
        let wxz = k + lx * i + lz * f + lx * lz * a
        let wzz = h + 2.0 * lz * i + lz * lz * a
        shXX[idx] = wxx
        shXZ[idx] = wxz
        shZZ[idx] = wzz
        let midEig = (wxx + wzz) * 0.5
        let spreadEig = hypot((wxx - wzz) * 0.5, wxz)
        shMinR[idx] = max(0.0, partId >= Self.partEarL ? (midEig + spreadEig) : (midEig - spreadEig)).squareRoot()
        return idx
    }

    func buildEllipsoids(
        rig: SolvedCatRig,
        pose: CatPose,
        proportion: CatProportion,
        furLength: CatFurLength,
        species: PetSpecies = .cat,
        hi: Bool
    ) {
        count = 0
        spans.removeAll(keepingCapacity: true)

        let isFrenchie = (species == .frenchie)
        let m = CatRigSpec.ProportionMetrics.metrics(for: proportion, species: species)
        let isLong = !isFrenchie && (furLength == .long)
        let bodyFluff: Double = isLong ? 1.11 : 1.0
        let legFluff: Double = isLong ? 1.12 : 1.0
        let frame = rig.frame
        let up = rig.up
        let rootY = pose.root.y
        let s0 = frame.vec(Vec3(1, 0, 0))
        let s1 = frame.vec(Vec3(0, 1, 0))
        let s2 = frame.vec(Vec3(0, 0, 1))
        let m00 = s0.x * s0.x + s1.x * s1.x + s2.x * s2.x
        let m01 = s0.x * s0.y + s1.x * s1.y + s2.x * s2.y
        let m02 = s0.x * s0.z + s1.x * s1.z + s2.x * s2.z
        let m11 = s0.y * s0.y + s1.y * s1.y + s2.y * s2.y
        let m12 = s0.y * s0.z + s1.y * s1.z + s2.y * s2.z
        let m22 = s0.z * s0.z + s1.z * s1.z + s2.z * s2.z

        @inline(__always)
        func addSphere(_ partId: Int, _ pos: Vec3, _ r: Double, floorY: Double?) {
            let r2 = r * r
            _ = pushEllipsoid(
                partId: partId, pos: pos,
                cxx: m00 * r2, cxy: m01 * r2, cxz: m02 * r2,
                cyy: m11 * r2, cyz: m12 * r2, czz: m22 * r2,
                floorY: floorY
            )
        }

        @inline(__always)
        func addOriented(_ partId: Int, _ pos: Vec3, _ ax: Vec3, _ ay: Vec3, _ az: Vec3, _ rx: Double, _ ry: Double, _ rz: Double) {
            let x2 = rx * rx, y2 = ry * ry, z2 = rz * rz
            _ = pushEllipsoid(
                partId: partId, pos: pos,
                cxx: ax.x * ax.x * x2 + ay.x * ay.x * y2 + az.x * az.x * z2,
                cxy: ax.x * ax.y * x2 + ay.x * ay.y * y2 + az.x * az.y * z2,
                cxz: ax.x * ax.z * x2 + ay.x * ay.z * y2 + az.x * az.z * z2,
                cyy: ax.y * ax.y * x2 + ay.y * ay.y * y2 + az.y * az.y * z2,
                cyz: ax.y * ax.z * x2 + ay.y * ay.z * y2 + az.y * az.z * z2,
                czz: ax.z * ax.z * x2 + ay.z * ay.z * y2 + az.z * az.z * z2,
                floorY: nil
            )
        }

        @inline(__always)
        func mix(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }

        // 1. Torso & Neck (`FA`)
        var startIdx = count
        let slScale = min(max(pow(28.0 / max(rig.spineLen, 8.0), 0.25), 0.93), 1.13)
        let rPelvis = (1 + 0.11 * proportion.softness * up) * mix(CatRigSpec.bodyPelvis.0, CatRigSpec.bodyPelvis.1, up) * slScale * m.bodyScale * bodyFluff * (isFrenchie ? 0.88 : 1.0)
        // Compress the belly on landing, spread it when sitting and tuck it into a ball in rolls.
        let belly = 1 + proportion.softness * (0.12 * up + 0.55 * (1 - pose.root.squash) + 0.08 * abs(sin(pose.root.pitch)))
        let rMid = belly * mix(CatRigSpec.bodyMid.0, CatRigSpec.bodyMid.1, up) * slScale * m.bodyScale * bodyFluff * (isFrenchie ? 0.90 : 1.0)
        // The neck ends inside the skull. Keep the ruff behind the face even on
        // long-haired bodies with a small or independently scaled head.
        let skullDepth = rig.headAxisZ.length * m.skull.2
        let rChest = mix(CatRigSpec.bodyChest.0, CatRigSpec.bodyChest.1, up) * slScale * m.bodyScale * bodyFluff * (isFrenchie ? 1.12 : 1.0)
        let rNeck = min(0.86 * skullDepth, mix(CatRigSpec.bodyNeck.0, CatRigSpec.bodyNeck.1, up) * m.neckScale * (isLong ? 1.24 : 1.0))
        let uSteps = hi ? 10 : 5
        let dSteps = hi ? 8 : 3

        for i in 0...uSteps {
            let u = Double(i) / Double(uSteps)
            let r = (1 - u) * (1 - u) * rPelvis + 2 * u * (1 - u) * rMid + u * u * rChest
            addSphere(Self.partBody, Vec3.bezier(rig.pelvis, rig.mid, rig.chest, t: u), r, floorY: rootY)
        }
        for i in 1...dSteps {
            let u = Double(i) / Double(dSteps)
            addSphere(Self.partBody, Vec3.bezier(rig.chest, rig.neckCtl, rig.head, t: u), mix(rChest, rNeck, u.squareRoot()), floorY: rootY)
        }
        spans.append(Span(part: Self.partBody, a: startIdx, b: count - 1, rim: 0))
        chestAt = startIdx + uSteps

        // 1.5 Long-hair Lion-Mane Chest Ruff & Fluffy Belly Curtain Locks (strictly attached in 3D!)
        if isLong {
            let fwdW = frame.dir(Vec3(0, 0, 1))
            let sideW = frame.dir(Vec3(1, 0, 0))
            let upW = frame.dir(Vec3(0, 1, 0))
            let ruffScale = m.bodyScale

            // Lush fluffy chest mane puff + 3 delicate downward-flaring fur-ruff tufts!
            let ruffCenter = rig.chest + fwdW * (9.5 * ruffScale) - upW * (2.5 * ruffScale)
            let maneStart = count
            addOriented(Self.partBody, ruffCenter, sideW, upW, fwdW, 13.8 * ruffScale, 11.2 * ruffScale, 10.2 * ruffScale)
            spans.append(Span(part: Self.partBody, a: maneStart, b: maneStart, rim: 0))

            // 3 sculpted chest-ruff fur locks (left, center, right) flaring gently outward/downward
            let ruffLocks: [(s: Double, f: Double, d: Double, rS: Double, rU: Double, rF: Double)] = [
                ( 0.0, 13.5, -10.5, 5.2, 6.8, 5.0),
                ( 11.2,  8.0,  -6.5, 6.2, 5.8, 4.8),
                (-11.2,  8.0,  -6.5, 6.2, 5.8, 4.8),
                ( 14.2,  1.5,  -0.8, 6.4, 4.8, 4.6),
                (-14.2,  1.5,  -0.8, 6.4, 4.8, 4.6)
            ]
            for lk in ruffLocks {
                let p = rig.chest + sideW * (lk.s * ruffScale) + fwdW * (lk.f * ruffScale) + upW * (lk.d * ruffScale)
                let idx = count
                addOriented(Self.partBody, p, sideW, upW, fwdW, lk.rS * ruffScale, lk.rU * ruffScale, lk.rF * ruffScale)
                spans.append(Span(part: Self.partBody, a: idx, b: idx, rim: 0))
            }

            // Soft long-hair belly skirt / flank fluff tufts draping slightly below the torso
            for (u, drop) in [(0.26, -7.2), (0.56, -7.8)] as [(Double, Double)] {
                let fp = rig.pelvis.lerped(to: rig.chest, t: u) + upW * (drop * ruffScale)
                let idx = count
                addOriented(Self.partBody, fp, sideW, upW, fwdW, 9.6 * ruffScale, 5.6 * ruffScale, 7.6 * ruffScale)
                spans.append(Span(part: Self.partBody, a: idx, b: idx, rim: 0))
            }
        }

        // 2. 4 Articulated Legs & Feet (`1..4`)
        let legs: [SolvedLeg] = [rig.legFL, rig.legFR, rig.legBL, rig.legBR]
        let legSteps = hi ? 8 : 4
        for (idx, leg) in legs.enumerated() {
            let partId = 1 + idx
            let rootAnchor = leg.hip.lerped(to: leg.isFront ? rig.chest : rig.pelvis, t: 0.22)
            startIdx = count
            let ctrl = Vec3(
                leg.knee.x * 1.7 - (leg.hip.x + leg.paw.x) * 0.35,
                leg.knee.y * 1.7 - (leg.hip.y + leg.paw.y) * 0.35,
                leg.knee.z * 1.7 - (leg.hip.z + leg.paw.z) * 0.35
            )
            let r0 = (leg.isFront ? CatRigSpec.bodyFront.0 : mix(CatRigSpec.bodyBack0.0, CatRigSpec.bodyBack0.1, up)) * m.legScale * legFluff
            let r1 = (leg.isFront ? CatRigSpec.bodyFront.1 : mix(CatRigSpec.bodyBack1.0, CatRigSpec.bodyBack1.1, up)) * m.legScale * legFluff
            let r2 = CatRigSpec.bodyPaw * m.pawScale * (isLong ? 1.12 : 1.0)
            for k in 0...legSteps {
                let u = Double(k) / Double(legSteps)
                let rad = (1 - u) * (1 - u) * r0 + 2 * u * (1 - u) * r1 + u * u * r2
                addSphere(partId, Vec3.bezier(rootAnchor, ctrl, leg.paw, t: u), rad, floorY: rootY)
            }
            let dirW = frame.vec(leg.dir)
            let f0Sq = (CatRigSpec.bodyFoot.0 * m.pawScale) * (CatRigSpec.bodyFoot.0 * m.pawScale)
            let f1Diff = (CatRigSpec.bodyFoot.1 * m.pawScale) * (CatRigSpec.bodyFoot.1 * m.pawScale) - f0Sq
            let sideLocal = Vec3(0, 1, 0).cross(leg.dir).normalized(fallback: Vec3(1, 0, 0))
            let sideW = frame.vec(sideLocal)
            let f2Diff = (CatRigSpec.bodyFoot.2 * m.pawScale) * (CatRigSpec.bodyFoot.2 * m.pawScale) - f0Sq
            _ = pushEllipsoid(
                partId: partId,
                pos: leg.foot,
                cxx: m00 * f0Sq + dirW.x * dirW.x * f1Diff + sideW.x * sideW.x * f2Diff,
                cxy: m01 * f0Sq + dirW.x * dirW.y * f1Diff + sideW.x * sideW.y * f2Diff,
                cxz: m02 * f0Sq + dirW.x * dirW.z * f1Diff + sideW.x * sideW.z * f2Diff,
                cyy: m11 * f0Sq + dirW.y * dirW.y * f1Diff + sideW.y * sideW.y * f2Diff,
                cyz: m12 * f0Sq + dirW.y * dirW.z * f1Diff + sideW.y * sideW.z * f2Diff,
                czz: m22 * f0Sq + dirW.z * dirW.z * f1Diff + sideW.z * sideW.z * f2Diff,
                floorY: rootY
            )
            spans.append(Span(part: partId, a: startIdx, b: count - 1, rim: 1))

            // Fluffy hind-thigh "pantaloons" feather-tufts for long-haired cats!
            if isLong && !leg.isFront {
                let fwdW = frame.dir(Vec3(0, 0, 1))
                let pStart = count
                let pantPos = leg.knee - fwdW * (5.2 * m.legScale) + Vec3(0, -1.5, 0)
                addSphere(partId, pantPos, 8.2 * m.legScale, floorY: rootY)
                spans.append(Span(part: partId, a: pStart, b: pStart, rim: 0))
            }
        }

        // 3. 12-segment Tail (`Qq = 5`) — long cat tail or short Frenchie screw-tail nub
        startIdx = count
        let tailN = CatRigSpec.tailN
        for i in 0...tailN {
            addSphere(Self.partTail, rig.tail[i], SolvedCatRig.tailRadius(Double(i), proportion: proportion, furLength: furLength, species: species), floorY: nil)
            if hi && !isFrenchie && i < tailN {
                let pPrev = rig.tail[max(0, i - 1)]
                let pCur = rig.tail[i]
                let pNext = rig.tail[i + 1]
                let pNext2 = rig.tail[min(tailN, i + 2)]
                let midPt = Vec3(
                    (9.0 * (pCur.x + pNext.x) - pPrev.x - pNext2.x) / 16.0,
                    (9.0 * (pCur.y + pNext.y) - pPrev.y - pNext2.y) / 16.0,
                    (9.0 * (pCur.z + pNext.z) - pPrev.z - pNext2.z) / 16.0
                )
                addSphere(Self.partTail, midPt, SolvedCatRig.tailRadius(Double(i) + 0.5, proportion: proportion, furLength: furLength, species: species), floorY: nil)
            }
        }
        spans.append(Span(part: Self.partTail, a: startIdx, b: count - 1, rim: 1))

        // Feathered underside plume tufts draping gracefully along a long-haired tail!
        if isLong {
            for (k, idx) in [2, 4, 6, 8, 10, 12].enumerated() where idx <= tailN {
                let baseR = SolvedCatRig.tailRadius(Double(idx), proportion: proportion, furLength: .long)
                let tan = (rig.tail[min(tailN, idx + 1)] - rig.tail[max(0, idx - 1)]).normalized(fallback: Vec3(0, 1, 0))
                let droopDir = (Vec3(0, -1, 0) - tan * 0.25).normalized(fallback: Vec3(0, -1, 0))
                let plumePos = rig.tail[idx] + droopDir * (baseR * (k % 2 == 0 ? 0.56 : 0.42))
                let tStart = count
                addSphere(Self.partTail, plumePos, baseR * (k % 2 == 0 ? 0.72 : 0.64), floorY: rootY)
                spans.append(Span(part: Self.partTail, a: tStart, b: tStart, rim: 0))
            }
        }

        // 4. Skull (`lA = 6`) + Frenchie round cheeks & 3D peanut 嘴努子 OR Ragdoll/Persian cheek tufts
        let hx = rig.headAxisX
        let hy = rig.headAxisY
        let hz = rig.headAxisZ
        let sk = m.skull
        startIdx = count
        addOriented(Self.partSkull, rig.head, hx, hy, hz, sk.0, sk.1, sk.2)
        spans.append(Span(part: Self.partSkull, a: startIdx, b: startIdx, rim: 2))

        if isFrenchie {
            for side in [1.0, -1.0] {
                let jIdx = count
                let cheekPos = rig.headPoint(side * sk.0 * 0.48, -sk.1 * 0.24, sk.2 * 0.14)
                addOriented(Self.partSkull, cheekPos, hx, hy, hz, sk.0 * 0.58, sk.1 * 0.48, sk.2 * 0.50)
                spans.append(Span(part: Self.partSkull, a: jIdx, b: jIdx, rim: 0))
            }
        }

        if isLong {
            // Iconic fluffy cheek sideburn tufts (two soft staggered fur locks flaring outward on each cheek!)
            for side in [1.0, -1.0] {
                let c1 = count
                let p1 = rig.headPoint(side * sk.0 * 0.90, -sk.1 * 0.14, sk.2 * 0.04)
                addOriented(Self.partSkull, p1, hx, hy, hz, sk.0 * 0.34, sk.1 * 0.24, sk.2 * 0.28)
                spans.append(Span(part: Self.partSkull, a: c1, b: c1, rim: 0))

                let c2 = count
                let p2 = rig.headPoint(side * sk.0 * 0.80, -sk.1 * 0.44, sk.2 * 0.10)
                addOriented(Self.partSkull, p2, hx, hy, hz, sk.0 * 0.36, sk.1 * 0.26, sk.2 * 0.30)
                spans.append(Span(part: Self.partSkull, a: c2, b: c2, rim: 0))
            }
        }

        // 5. Ears (`EARL = 7`, `EARR = 8`) + skull base weld
        let earSpecs: [(Int, Double, CatPose.Ear)] = [
            (Self.partEarL, 1.0, pose.earL),
            (Self.partEarR, -1.0, pose.earR)
        ]
        let earSteps = hi ? 12 : (isFrenchie ? 8 : 6)
        for (partId, side, earParam) in earSpecs {
            startIdx = count
            for d in 0..<earSteps {
                let u = Double(d) / Double(earSteps - 1)
                let wa = isFrenchie ? (m.earH * u) : (m.earH * (0.4 * u + 0.6 * u * u))
                let sl = CatRigSolver.earSlice(side: side, ear: earParam, depth: wa, proportion: proportion, species: species)
                let ca = cos(sl.a), sa = sin(sl.a)
                let cb = cos(sl.b), sb = sin(sl.b)
                @inline(__always)
                func earAxis(_ ex: Double, _ ey: Double, _ ez: Double) -> Vec3 {
                    let pv = ey * ca - ez * sa
                    let ev = ey * sa + ez * ca
                    let nq = ex * cb - pv * sb
                    let xa = ex * sb + pv * cb
                    return Vec3(
                        hx.x * nq + hy.x * xa + hz.x * ev,
                        hx.y * nq + hy.y * xa + hz.y * ev,
                        hx.z * nq + hy.z * xa + hz.z * ev
                    )
                }
                addOriented(
                    partId,
                    rig.headPoint(sl.x, sl.y, sl.z),
                    earAxis(1, 0, 0), earAxis(0, 1, 0), earAxis(0, 0, 1),
                    sl.hw, isFrenchie ? (2.2 + 0.04 * wa) : (1.0 + 0.03 * wa), sl.th
                )
            }
            spans.append(Span(part: partId, a: startIdx, b: count - 1, rim: 3))
            // Weld cat ear root via convex hull into skull; skip for Frenchie so its round apple forehead dome stays crisp & un-webbed!
            if !isFrenchie {
                let weldStart = count - 1
                addOriented(Self.partSkull, rig.head, hx, hy, hz, sk.0 * 0.995, sk.1 * 0.995, sk.2 * 0.995)
                spans.append(Span(part: partId, a: weldStart, b: count - 1, rim: 0))
            }
        }
    }

    /// Precomputes directional ellipse support projections (`bq` in `rig.js`).
    func projectSupports(dirStep: Int) {
        let n = Self.numDirs
        for r in 0..<count {
            let s00 = cxx[r], s01 = cxy[r], s11 = cyy[r]
            let ax = cx[r], ay = cy[r]
            let base = r * n
            var g = 0
            while g < n {
                let dx = cosDir[g], dy = sinDir[g]
                let gx = s00 * dx + s01 * dy
                let gy = s01 * dx + s11 * dy
                let w = max(1e-12, gx * dx + gy * dy).squareRoot()
                supX[base + g] = ax + gx / w
                supY[base + g] = ay + gy / w
                supD[base + g] = ax * dx + ay * dy + w
                g += dirStep
            }
        }
    }

    /// Front-most ellipsoid ray-hit depth at 2D rig coordinate `(px, py)` excluding bitmask `skipMask` (`hq` in `rig.js`).
    @inline(__always)
    func depthAt(x px: Double, y py: Double, skipMask: Int) -> Double {
        var best = -1e9
        for k in 0..<count {
            if ((skipMask >> Int(part[k])) & 1) != 0 { continue }
            let dx = px - cx[k]
            let dy = py - cy[k]
            if dx * dx + dy * dy > rad2[k] { continue }
            let h = 1.0 - (dx * dx * inv00[k] + 2.0 * dx * dy * inv01[k] + dy * dy * inv11[k])
            if h <= 0 { continue }
            let d = cz[k] + dzx[k] * dx + dzy[k] * dy + (h * zVar[k]).squareRoot()
            if d > best { best = d }
        }
        return best
    }

    /// Stamps the 2D signed distance of the capsule/hull between ellipsoids `r` and `y` onto `grid` (`zA` in `rig.js`).
    func stampSegmentSDF(
        grid: inout [Float],
        r: Int,
        y: Int,
        dirStep: Int,
        smoothK: Double,
        shrink: Double = 0
    ) {
        let n = Self.numDirs
        let iBase = r * n
        let hBase = y * n
        let oct = n / 8

        var dIdx = 0
        while dIdx < n {
            supAux[dIdx] = max(supD[iBase + dIdx], supD[hBase + dIdx]) - shrink
            dIdx += dirStep
        }

        let sCol = max(0, Int(floor((-supAux[n / 2] - Self.sdfPad - gridX0) / gridStep)))
        let eCol = min(gridW - 1, Int(ceil((supAux[0] + Self.sdfPad - gridX0) / gridStep)))
        let sRow = max(0, Int(floor((-supAux[n * 3 / 4] - Self.sdfPad - gridY0) / gridStep)))
        let eRow = min(gridH - 1, Int(ceil((supAux[n / 4] + Self.sdfPad - gridY0) / gridStep)))
        if sCol > eCol || sRow > eRow { return }

        let d0 = supAux[0], d1 = supAux[oct], d2 = supAux[2 * oct], d3 = supAux[3 * oct]
        let d4 = supAux[4 * oct], d5 = supAux[5 * oct], d6 = supAux[6 * oct], d7 = supAux[7 * oct]
        let midX = (cx[r] + cx[y]) * 0.5
        let midY = (cy[r] + cy[y]) * 0.5
        let boundR = max(
            (max(cxx[r], cyy[r]) + abs(cxy[r])).squareRoot(),
            (max(cxx[y], cyy[y]) + abs(cxy[y])).squareRoot()
        ) + hypot(cx[r] - cx[y], cy[r] - cy[y]) * 0.5 - shrink
        let invSqrt2 = 0.7071067811865476
        let pad = Self.sdfPad
        let gw = gridW
        let x0 = gridX0
        let y0 = gridY0
        let step = gridStep

        grid.withUnsafeMutableBufferPointer { buf in
            for row in sRow...eRow {
                let py = y0 + Double(row) * step
                let dy2 = (py - midY) * (py - midY)
                let rowOff = row * gw
                for col in sCol...eCol {
                    let off = rowOff + col
                    let cur = Double(buf[off])
                    if cur < -7.0 { continue }
                    let px = x0 + Double(col) * step
                    let limit = boundR + (cur + smoothK < pad ? cur + smoothK : pad)
                    if limit < 0 || (px - midX) * (px - midX) + dy2 > limit * limit { continue }

                    let diag1 = (px + py) * invSqrt2
                    let diag2 = (py - px) * invSqrt2
                    var best = px - d0
                    var bestIdx = 0
                    var cand = diag1 - d1
                    if cand > best { best = cand; bestIdx = oct }
                    cand = py - d2
                    if cand > best { best = cand; bestIdx = 2 * oct }
                    cand = diag2 - d3
                    if cand > best { best = cand; bestIdx = 3 * oct }
                    cand = -px - d4
                    if cand > best { best = cand; bestIdx = 4 * oct }
                    cand = -diag1 - d5
                    if cand > best { best = cand; bestIdx = 5 * oct }
                    cand = -py - d6
                    if cand > best { best = cand; bestIdx = 6 * oct }
                    cand = -diag2 - d7
                    if cand > best { best = cand; bestIdx = 7 * oct }

                    if best > cur + smoothK || best > pad { continue }

                    var nxt = bestIdx + dirStep
                    if nxt == n { nxt = 0 }
                    var rightVal = px * cosDir[nxt] + py * sinDir[nxt] - supAux[nxt]
                    var prv = bestIdx != 0 ? bestIdx - dirStep : n - dirStep
                    var leftVal = px * cosDir[prv] + py * sinDir[prv] - supAux[prv]

                    if rightVal > best {
                        repeat {
                            leftVal = best
                            best = rightVal
                            bestIdx = bestIdx + dirStep == n ? 0 : bestIdx + dirStep
                            nxt = bestIdx + dirStep == n ? 0 : bestIdx + dirStep
                            rightVal = px * cosDir[nxt] + py * sinDir[nxt] - supAux[nxt]
                        } while rightVal > best
                    } else {
                        while leftVal > best {
                            rightVal = best
                            best = leftVal
                            bestIdx = bestIdx != 0 ? bestIdx - dirStep : n - dirStep
                            prv = bestIdx != 0 ? bestIdx - dirStep : n - dirStep
                            leftVal = px * cosDir[prv] + py * sinDir[prv] - supAux[prv]
                        }
                    }

                    let curv = 2.0 * best - leftVal - rightVal
                    if curv > 1e-6 {
                        best += (rightVal - leftVal) * (rightVal - leftVal) / (8.0 * curv)
                    }

                    if smoothK > 0 {
                        let h = max(smoothK - abs(best - cur), 0.0) / smoothK
                        buf[off] = Float(min(best, cur) - h * h * smoothK * 0.25)
                    } else if best < cur {
                        buf[off] = Float(best)
                    }
                }
            }
        }
    }

    func partBounds(partId: Int) -> (Int, Int, Int, Int) {
        var minX = 1e9, minY = 1e9, maxX = -1e9, maxY = -1e9
        for a in 0..<count {
            let p = Int(part[a])
            if p == partId || (partId >= Self.partEarL && p == Self.partSkull) {
                let rad = approxR[a] * 1.5 + 4.0
                minX = min(minX, cx[a] - rad)
                maxX = max(maxX, cx[a] + rad)
                minY = min(minY, cy[a] - rad)
                maxY = max(maxY, cy[a] + rad)
            }
        }
        return (
            max(0, Int(floor((minX - gridX0) / gridStep))),
            max(0, Int(floor((minY - gridY0) / gridStep))),
            min(gridW - 1, Int(ceil((maxX - gridX0) / gridStep))),
            min(gridH - 1, Int(ceil((maxY - gridY0) / gridStep)))
        )
    }

    /// Separable `[1, 2, 1] / 4` box blur (`_q` in `rig.js`).
    func blurGrid(_ grid: inout [Float], passes: Int, bounds: (Int, Int, Int, Int)? = nil) {
        guard passes > 0 else { return }
        let (xMin, yMin, xMax, yMax) = bounds ?? (0, 0, gridW - 1, gridH - 1)
        if xMin >= xMax || yMin >= yMax { return }
        let gw = gridW
        for _ in 0..<passes {
            grid.withUnsafeMutableBufferPointer { e in
                blurTmp.withUnsafeMutableBufferPointer { tmp in
                    for row in yMin...yMax {
                        let g = row * gw + xMin
                        let end = row * gw + xMax
                        tmp[g] = e[g]
                        tmp[end] = e[end]
                        if g + 1 < end {
                            for s in (g + 1)..<end {
                                tmp[s] = (e[s - 1] + 2.0 * e[s] + e[s + 1]) * 0.25
                            }
                        }
                    }
                    if yMin + 1 < yMax {
                        for row in (yMin + 1)..<yMax {
                            let g = row * gw + xMin
                            let end = row * gw + xMax
                            for s in g...end {
                                e[s] = (tmp[s - gw] + 2.0 * tmp[s] + tmp[s + gw]) * 0.25
                            }
                        }
                    }
                }
            }
        }
    }

    /// Builds and smoothly blends the 9-part SDF fields into `mergedSDF` (`bA` in `rig.js`).
    func evaluateSDF(scale: Double, dirStep: Int, rig: SolvedCatRig, pose: CatPose, proportion: CatProportion, species: PetSpecies = .cat) {
        ensureGrid(scale: scale)
        let total = gridW * gridH
        var touched = [Bool](repeating: false, count: 9)

        for sp in spans {
            if !touched[sp.part] {
                touched[sp.part] = true
                partSDF[sp.part].withUnsafeMutableBufferPointer { buf in
                    for i in 0..<total { buf[i] = Self.sdfFar }
                }
            }
            let lastStart = max(sp.b, sp.a + 1)
            let isLeg = sp.rim == 1 && sp.part != Self.partTail
            for j in sp.a..<lastStart {
                stampSegmentSDF(
                    grid: &partSDF[sp.part],
                    r: j,
                    y: min(j + 1, sp.b),
                    dirStep: dirStep,
                    smoothK: (isLeg && j == lastStart - 1) ? 2.5 : 0.0
                )
            }
        }

        // Crouch / loaf belly fill (`g` in `bA`)
        @inline(__always) func smooth(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
            let f = min(max((x - e0) / (e1 - e0), 0.0), 1.0)
            return f * f * (3.0 - 2.0 * f)
        }
        let rootY = pose.root.y
        let up = rig.up
        // Skip cat-loaf belly bridging for Frenchies so sitting & standing ALWAYS show cute distinct stubby paws!
        let crouch = (species == .frenchie)
            ? 0.0
            : (1.0 - smooth(17.0, 24.0, rig.pelvis.y - rootY)) * (1.0 - smooth(0.2, 0.6, abs(pose.root.roll)))
        if crouch > 0.02 {
            var feet: [(idx: Int, up: Double)] = []
            for sp in spans where sp.rim == 1 && sp.part != Self.partTail {
                feet.append((sp.b, max(0.0, wy[sp.b] - rootY - 5.0)))
            }
            if feet.count >= 4 {
                for q in 0..<4 {
                    for m in (q + 1)..<4 {
                        stampSegmentSDF(
                            grid: &partSDF[Self.partBody],
                            r: feet[q].idx,
                            y: feet[m].idx,
                            dirStep: dirStep,
                            smoothK: 0.0,
                            shrink: 14.0 * (1.0 - crouch) + 1.2 * max(feet[q].up, feet[m].up)
                        )
                    }
                    if q < 2 && up > 0.05 {
                        stampSegmentSDF(
                            grid: &partSDF[Self.partBody],
                            r: chestAt,
                            y: feet[q].idx,
                            dirStep: dirStep,
                            smoothK: 0.0,
                            shrink: 14.0 * (1.0 - crouch * up) + 1.2 * feet[q].up
                        )
                    }
                }
            }
        }

        @inline(__always) func blurCount(_ r: Double) -> Int {
            Int((2.0 * r * r / (gridStep * gridStep)).rounded())
        }
        for legPart in 1...4 where touched[legPart] {
            blurGrid(&partSDF[legPart], passes: blurCount(1.1), bounds: partBounds(partId: legPart))
        }

        let legMelt = Float(species == .frenchie ? 1.5 : (0.5 + 4.5 * (1.0 - crouch)))
        let earMelt = Float(CatRigSpec.ProportionMetrics.metrics(for: proportion, species: species).earMelt)

        @inline(__always) func smin(_ a: Float, _ b: Float, _ k: Float) -> Float {
            let h = k - abs(a - b)
            return (a < b ? a : b) - (h > 0 ? h * h / k * 0.25 : 0)
        }

        for t in 0..<total {
            let bodyV = partSDF[Self.partBody][t]
            let skullV = partSDF[Self.partSkull][t]
            var m = smin(bodyV, skullV, 4.0)
            for p in 1...4 {
                let lv = smin(bodyV, partSDF[p][t], legMelt)
                if lv < m { m = lv }
            }
            let earV = min(partSDF[Self.partEarL][t], partSDF[Self.partEarR][t])
            let headEar = smin(skullV, earV, earMelt)
            let v = min(m, headEar)
            mergedSDF[t] = v
            sharpSDF[t] = v
        }

        blurGrid(&mergedSDF, passes: blurCount(species == .frenchie ? 1.05 : 1.7))

        // Restore crisp pointed ear tips (cat only — Frenchie keeps smooth rounded bat ears!) & smooth-min merge tail
        let tipL = CatRigSolver.projectRigYDown(rig.earL.tip)
        let tipR = CatRigSolver.projectRigYDown(rig.earR.tip)
        let sharpenEars = (species != .frenchie)
        let gw = gridW
        let gh = gridH
        let x0 = gridX0
        let y0 = gridY0
        let step = gridStep
        var qIdx = 0
        for row in 0..<gh {
            let py = y0 + Double(row) * step
            for col in 0..<gw {
                let px = x0 + Double(col) * step
                if sharpenEars {
                    let dL = (px - tipL.x) * (px - tipL.x) + (py - tipL.y) * (py - tipL.y)
                    let dR = (px - tipR.x) * (px - tipR.x) + (py - tipR.y) * (py - tipR.y)
                    let dMin = min(dL, dR)
                    if dMin < 144.0 {
                        let blend = Float(smooth(4.0, 12.0, dMin.squareRoot()))
                        mergedSDF[qIdx] = sharpSDF[qIdx] + (mergedSDF[qIdx] - sharpSDF[qIdx]) * blend
                    }
                }
                mergedSDF[qIdx] = smin(mergedSDF[qIdx], partSDF[Self.partTail][qIdx], 5.0)
                qIdx += 1
            }
        }
        blurGrid(&mergedSDF, passes: 1)
    }

    /// Marching Squares iso-contour extractor + Laplacian smoothing (`Pq` in `rig.js`).
    func marchingSquares(
        grid: [Float],
        iso: Float,
        smoothPasses: Int,
        bounds: (Int, Int, Int, Int)? = nil
    ) -> [[Double]] {
        let gw = gridW
        let gh = gridH
        let total = gw * gh
        let (xMin, yMin, xMax, yMax) = bounds ?? (0, 0, gw - 1, gh - 1)
        if xMin >= xMax || yMin >= yMax { return [] }

        msNext.withUnsafeMutableBufferPointer { next in
            for i in 0..<(total * 2) { next[i] = -1 }
            grid.withUnsafeBufferPointer { e in
                for row in yMin..<yMax {
                    var g = row * gw + xMin
                    let end = row * gw + xMax
                    while g < end {
                        let w = (e[g] < iso ? 1 : 0)
                            | (e[g + 1] < iso ? 2 : 0)
                            | (e[g + gw + 1] < iso ? 4 : 0)
                            | (e[g + gw] < iso ? 8 : 0)
                        if w != 0 && w != 15 {
                            let top = Int32(g * 2)
                            let right = Int32((g + 1) * 2 + 1)
                            let bot = Int32((g + gw) * 2)
                            let left = Int32(g * 2 + 1)
                            switch w {
                            case 1: next[Int(left)] = top
                            case 2: next[Int(top)] = right
                            case 3: next[Int(left)] = right
                            case 4: next[Int(right)] = bot
                            case 6: next[Int(top)] = bot
                            case 7: next[Int(left)] = bot
                            case 8: next[Int(bot)] = left
                            case 9: next[Int(bot)] = top
                            case 11: next[Int(bot)] = right
                            case 12: next[Int(right)] = left
                            case 13: next[Int(right)] = top
                            case 14: next[Int(top)] = left
                            case 5: next[Int(left)] = top; next[Int(right)] = bot
                            case 10: next[Int(top)] = right; next[Int(bot)] = left
                            default: break
                            }
                        }
                        g += 1
                    }
                }
            }
        }

        var loops: [[Double]] = []
        let startEdge = yMin * gw * 2
        let endEdge = min(total, (yMax + 1) * gw) * 2
        let x0 = gridX0
        let y0 = gridY0
        let step = gridStep

        for s in startEdge..<endEdge {
            if msNext[s] < 0 { continue }
            var pts: [Double] = []
            var cur = s
            while cur >= 0 && msNext[cur] >= 0 {
                let cell = cur >> 1
                let isVert = (cur & 1) != 0
                let vA = grid[cell]
                let vB = grid[isVert ? (cell + gw) : (cell + 1)]
                let denom = vB - vA
                let frac: Double = abs(denom) > 1e-12 ? min(max(Double((iso - vA) / denom), 0.0), 1.0) : 0.5
                let col = cell % gw
                let row = (cell - col) / gw
                pts.append(x0 + (Double(col) + (isVert ? 0.0 : frac)) * step)
                pts.append(y0 + (Double(row) + (isVert ? frac : 0.0)) * step)
                let nxt = Int(msNext[cur])
                msNext[cur] = -1
                cur = nxt
            }
            if pts.count >= 12 {
                if smoothPasses > 0 {
                    for _ in 0..<smoothPasses {
                        let m = pts.count
                        var smoothed = [Double](repeating: 0, count: m)
                        for i in 0..<m {
                            smoothed[i] = (pts[(i - 2 + m) % m] + 2.0 * pts[i] + pts[(i + 2) % m]) * 0.25
                        }
                        pts = smoothed
                    }
                }
                loops.append(pts)
            }
        }
        return loops
    }
}

// MARK: - High-DPI CoreGraphics SDF-Metaball Cat Renderer (Ported 1:1 from `rig.js`)

public enum CatRenderer {
    public struct RenderOptions: Sendable {
        public var species: PetSpecies
        public var coat: CatCoat
        public var frenchieCoat: FrenchieCoat
        public var customCoat: CustomCatProfile?
        public var proportion: CatProportion
        public var face: CatFace
        public var furLength: CatFurLength
        public var showBones: Bool
        public var showShadow: Bool
        public var showPlatform: Bool
        public var platformActiveDirection: Int? // 0..7 compass dots for Mechanism view
        public var stickerOutlineScale: Double

        var isPuppy: Bool { species == .frenchie && customCoat == nil }

        /// Keep the cursor's physical perch and contact point. Only the seated
        /// puppy turns to look at the viewer as it settles on the desktop.
        public func desktopYaw(for snapshot: CatFrameSnapshot) -> Double {
            guard isPuppy else { return snapshot.yaw }
            return snapshot.yaw * (1 - snapshot.pose.seatedWeight)
        }

        public init(
            species: PetSpecies = .cat,
            coat: CatCoat = .black,
            frenchieCoat: FrenchieCoat = .puppy,
            customCoat: CustomCatProfile? = nil,
            proportion: CatProportion = .classic,
            face: CatFace = .natural,
            furLength: CatFurLength = .short,
            showBones: Bool = false,
            showShadow: Bool = true,
            showPlatform: Bool = false,
            platformActiveDirection: Int? = nil,
            stickerOutlineScale: Double = 1.0
        ) {
            self.species = species
            self.coat = coat
            self.frenchieCoat = frenchieCoat
            self.customCoat = customCoat
            self.proportion = proportion
            self.face = face
            self.furLength = furLength
            self.showBones = showBones
            self.showShadow = showShadow
            self.showPlatform = showPlatform
            self.platformActiveDirection = platformActiveDirection
            self.stickerOutlineScale = stickerOutlineScale
        }
    }

    private enum FXLayer {
        case back
        case front
    }

    private static let tau: Double = .pi * 2.0

    @inline(__always)
    private static func clamp(_ v: Double, _ lo: Double, _ hi: Double) -> Double {
        v < lo ? lo : (v > hi ? hi : v)
    }

    @inline(__always)
    private static func mix(_ a: Double, _ b: Double, _ t: Double) -> Double {
        a + (b - a) * t
    }

    @inline(__always)
    private static func smooth(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
        let f = clamp((x - e0) / (e1 - e0), 0.0, 1.0)
        return f * f * (3.0 - 2.0 * f)
    }

    private static func blendColor(_ a: CGColor, _ b: CGColor, t rawT: Double) -> CGColor {
        let t = clamp(rawT, 0.0, 1.0)
        if t <= 0.001 { return a }
        if t >= 0.999 { return b }
        let ca = a.components ?? [0, 0, 0, 1]
        let cb = b.components ?? [0, 0, 0, 1]
        let rA = ca.count >= 3 ? Double(ca[0]) : Double(ca[0])
        let gA = ca.count >= 3 ? Double(ca[1]) : Double(ca[0])
        let bA = ca.count >= 3 ? Double(ca[2]) : Double(ca[0])
        let aA = ca.count >= 4 ? Double(ca[3]) : 1.0
        let rB = cb.count >= 3 ? Double(cb[0]) : Double(cb[0])
        let gB = cb.count >= 3 ? Double(cb[1]) : Double(cb[0])
        let bB = cb.count >= 3 ? Double(cb[2]) : Double(cb[0])
        let aB = cb.count >= 4 ? Double(cb[3]) : 1.0
        return CGColor(
            srgbRed: CGFloat(mix(rA, rB, t)),
            green: CGFloat(mix(gA, gB, t)),
            blue: CGFloat(mix(bA, bB, t)),
            alpha: CGFloat(mix(aA, aB, t))
        )
    }

    /// Renders the cat pose into `ctx` (CoreGraphics Y-up coordinate space), using the exact
    /// cat-cursor-xi.vercel.app SDF metaball silhouette, rim highlights, tabby stripes, facial decals, and comic FX.
    public static func draw(
        in ctx: CGContext,
        rect: CGRect,
        pose rawPose: CatPose,
        yaw: Double,
        pixelsPerUnit: Double,
        options: RenderOptions = RenderOptions()
    ) {
        ctx.saveGState()
        defer { ctx.restoreGState() }

        var pose = rawPose
        pose.root.yaw += yaw
        // Secondary torso movement follows gait compression without moving foot targets.
        let softness = options.proportion.softness
        let compression = min(1, max(-1, (1 - pose.root.squash) * 20))
        let stride = min(1, abs(pose.legFL.z - pose.legFR.z) / 18)
        pose.pelvis.y -= softness * compression * 2.6 * stride
        pose.chest.y -= softness * compression * 1.4 * stride
        pose.tail.lift += softness * 0.16 * compression * stride

        let rigScale = CatProjection.rigScale(for: pixelsPerUnit)
        let anchorX = rect.midX
        let anchorY = rect.midY - CGFloat(pixelsPerUnit * CatProjection.renderAnchorYFactor)

        // Effective pixel density scale (`A` in `uV`), measured BEFORE applying `rigScale`
        let ctm = ctx.ctm
        let backingScale = max(1.0, hypot(Double(ctm.a), Double(ctm.b)))
        let effScale = rigScale * backingScale
        let hi = effScale > 3.0
        let dirStep = hi ? 1 : 2

        // Flip into Canvas 2D Y-down rig space centered at (anchorX, anchorY)
        ctx.translateBy(x: anchorX, y: anchorY)
        ctx.scaleBy(x: CGFloat(rigScale), y: CGFloat(-rigScale))

        // View bounds in rig coordinates (used to keep MEOW! bubble inside rect)
        let viewRectRig: (Double, Double, Double, Double) = (
            (Double(rect.minX) - Double(anchorX)) / rigScale,
            (Double(anchorY) - Double(rect.maxY)) / rigScale,
            (Double(rect.maxX) - Double(anchorX)) / rigScale,
            (Double(anchorY) - Double(rect.minY)) / rigScale
        )

        // 0. Optional turntable platform (matching Mechanism view in `ui.js`)
        if options.showPlatform {
            drawPlatform(in: ctx, activeDir: options.platformActiveDirection)
        }

        // Solve 3D skeleton IK & build initial low-res ellipsoids for ground shadow
        let species = options.species
        let proportion = options.proportion
        let puppy = options.isPuppy
        let furLength = species == .frenchie ? .short : options.furLength
        let rig = CatRigSolver.solve(pose, proportion: proportion, face: options.face, species: species, puppy: puppy)
        var stickerTop: Double?
        if puppy {
            drawFX(in: ctx, rig: rig, pose: pose, layer: .back, species: species, viewBounds: viewRectRig)
            ctx.saveGState()
            stickerTop = FrenchieSticker.draw(in: ctx, pose: pose, options: options)
            ctx.restoreGState()
        } else {
            let ws = RigWorkspace.current()
            drawRig(in: ctx, ws: ws, pose: pose, rig: rig, palette: ws.palette(for: options), options: options,
                    furLength: furLength, effScale: effScale, hi: hi, dirStep: dirStep, viewRectRig: viewRectRig)
        }

        // 9. Front-layer comic FX (front stars, Zzz, hearts, MEOW!/WOOF! bubble, front paw impact)
        drawFX(in: ctx, rig: rig, pose: pose, layer: .front, species: species, stickerTop: stickerTop, viewBounds: viewRectRig)

        // 10. Optional colorful 3D bone rig overlay (`xV`)
        if options.showBones {
            drawBones(in: ctx, rig: rig, scale: rigScale)
        }
    }

    private static func drawRig(
        in ctx: CGContext, ws: RigWorkspace, pose: CatPose, rig: SolvedCatRig,
        palette: CatPalette, options: RenderOptions, furLength: CatFurLength,
        effScale: Double, hi: Bool, dirStep: Int, viewRectRig: (Double, Double, Double, Double)
    ) {
        let species = options.species
        let proportion = options.proportion
        ws.buildEllipsoids(rig: rig, pose: pose, proportion: proportion, furLength: furLength, species: species, hi: false)

        // 1. Multi-layer projected 3D ellipsoid ground shadow (`Aq`)
        if options.showShadow {
            drawShadow(in: ctx, ws: ws, pose: pose, hi: hi)
        }

        // 2. Back-layer FX (back orbiting stars, purr arcs, rear paw impact)
        drawFX(in: ctx, rig: rig, pose: pose, layer: .back, species: species, viewBounds: viewRectRig)

        // 3. Hi-res ellipsoids (if high scale) + support projection + 9-part SDF metaball blend
        if hi {
            ws.buildEllipsoids(rig: rig, pose: pose, proportion: proportion, furLength: furLength, species: species, hi: true)
        }
        ws.projectSupports(dirStep: dirStep)
        ws.evaluateSDF(scale: effScale, dirStep: dirStep, rig: rig, pose: pose, proportion: proportion, species: species)

        // 4. Die-cut white sticker outline (`iso = outline * stickerOutlineScale`, 6 smoothing passes)
        if options.stickerOutlineScale > 0.01 {
            let outlineIso = Float(CatRigSpec.outline * options.stickerOutlineScale)
            let outlineLoops = ws.marchingSquares(grid: ws.mergedSDF, iso: outlineIso, smoothPasses: 6)
            let outlinePath = makeSmoothContourPath(loops: outlineLoops)
            ctx.setFillColor(palette.sticker)
            ctx.addPath(outlinePath)
            ctx.fillPath()
        }

        // 5. Fur silhouette (`iso = 0`, 1 smoothing pass)
        let furLoops = ws.marchingSquares(grid: ws.mergedSDF, iso: 0.0, smoothPasses: 1)
        let furPath = makeSmoothContourPath(loops: furLoops)
        ctx.setFillColor(palette.fur)
        ctx.addPath(furPath)
        ctx.fillPath()

        // 6. Optional coat markings clipped inside fur silhouette (stripes, custom patches, white markings, Frenchie masks/ears)
        ctx.saveGState()
        ctx.addPath(furPath)
        ctx.clip()
        if let custom = options.customCoat {
            if let stripeColor = palette.stripe {
                drawStripes(in: ctx, ws: ws, rig: rig, pose: pose, stripeColor: stripeColor, proportion: proportion, furLength: furLength, hi: hi)
            }
            if let patches = custom.patches {
                drawCustomPatches(in: ctx, rig: rig, patches: patches)
            }
            if let white = custom.whiteMarkings {
                drawCustomWhiteMarkings(in: ctx, rig: rig, white: white, proportion: proportion, furLength: furLength)
            }
            if species == .frenchie {
                drawFrenchieInnerEars(in: ctx, rig: rig, pose: pose, proportion: proportion, innerColor: CGColor(srgbRed: 0.85, green: 0.64, blue: 0.61, alpha: 0.85))
            }
        } else if let stripeColor = palette.stripe {
            drawStripes(in: ctx, ws: ws, rig: rig, pose: pose, stripeColor: stripeColor, proportion: proportion, furLength: furLength, hi: hi)
            if options.coat == .lihuaWhite {
                drawLiHuaWhiteMarkings(in: ctx, rig: rig)
            }
        } else if options.coat == .tuxedo {
            drawTuxedoMarkings(in: ctx, rig: rig)
        }
        ctx.restoreGState()

        // 7. 3D geodesic skull decals (eyes, nose, mouth/tongue, forehead loading spinner)
        if species == .frenchie {
            drawCustomFrenchieFace(
                in: ctx,
                ws: ws,
                rig: rig,
                pose: pose,
                palette: palette,
                proportion: proportion,
                effScale: effScale,
                hi: hi
            )
        } else {
            drawFace(
                in: ctx,
                ws: ws,
                rig: rig,
                pose: pose,
                palette: palette,
                customPatches: options.customCoat?.patches,
                proportion: proportion,
                effScale: effScale,
                hi: hi
            )
        }

        // 8. 3D depth-aware crease/rim highlights (`zq`)
        drawDepthRim(in: ctx, ws: ws, rig: rig, rimColor: palette.rim, effScale: effScale)

    }

    // MARK: - Quadratic Bezier Loop Path Builder (`Xq`)

    private static func makeSmoothContourPath(loops: [[Double]]) -> CGPath {
        let path = CGMutablePath()
        for loop in loops {
            let n = loop.count
            guard n >= 4 else { continue }
            path.move(to: CGPoint(x: (loop[n - 2] + loop[0]) * 0.5, y: (loop[n - 1] + loop[1]) * 0.5))
            var k = 0
            while k < n {
                let next = (k + 2) % n
                path.addQuadCurve(
                    to: CGPoint(x: (loop[k] + loop[next]) * 0.5, y: (loop[k + 1] + loop[next + 1]) * 0.5),
                    control: CGPoint(x: loop[k], y: loop[k + 1])
                )
                k += 2
            }
            path.closeSubpath()
        }
        return path
    }

    // MARK: - Mechanism Turntable Platform (`ui.js`)

    private static func drawPlatform(in ctx: CGContext, activeDir: Int?) {
        let r = 66.0
        let ry = r * CatRigSpec.sinElev
        ctx.saveGState()
        ctx.setFillColor(CGColor(srgbRed: 0.878, green: 0.878, blue: 0.867, alpha: 1.0)) // #e0e0dd
        ctx.fillEllipse(in: CGRect(x: -r, y: -ry, width: r * 2, height: ry * 2))

        // Compass order matching MechanismInspectorWindow's 3x3 pad:
        // 0: NW (-3π/4), 1: N (π), 2: NE (3π/4), 3: W (-π/2), 4: E (π/2), 5: SW (-π/4), 6: S (0), 7: SE (π/4)
        let compassYaws: [Double] = [
            -3 * .pi / 4, .pi, 3 * .pi / 4,
            -.pi / 2,          .pi / 2,
            -.pi / 4,     0,   .pi / 4
        ]
        let ringR = r * 0.9
        for (idx, a) in compassYaws.enumerated() {
            let isActive = (activeDir == idx)
            let px = sin(a) * ringR
            let py = cos(a) * ringR * CatRigSpec.sinElev
            let dr = isActive ? 5.2 : 2.6
            let dry = dr * CatRigSpec.sinElev
            ctx.setFillColor(
                isActive
                    ? CGColor(srgbRed: 0.914, green: 0.710, blue: 0.227, alpha: 1.0)
                    : CGColor(srgbRed: 0.741, green: 0.741, blue: 0.729, alpha: 1.0)
            )
            ctx.fillEllipse(in: CGRect(x: px - dr, y: py - dry, width: dr * 2, height: dry * 2))
        }
        ctx.restoreGState()
    }

    // MARK: - Fast Soft Projected 3D Ground Shadow (Low-Res Raster + 2-Pass Separable Box Blur)

    private static func drawShadow(in ctx: CGContext, ws: RigWorkspace, pose: CatPose, hi: Bool) {
        let totalAlpha = clamp(pose.shadow.alpha, 0.0, 1.0) * 0.16
        guard totalAlpha > 0.002, ws.count > 0 else { return }
        let shScale = pose.shadow.scale
        let shScaleSq = shScale * shScale
        let rx0 = pose.root.x
        let rz0 = pose.root.z

        // 1. Compute tight ground-plane bounding box across all projected ellipsoids
        var minX = 1e9, maxX = -1e9
        var minZ = 1e9, maxZ = -1e9
        for e in 0..<ws.count {
            let gx = rx0 + (ws.shX[e] - rx0) * shScale
            let gz = rz0 + (ws.shZ[e] - rz0) * shScale
            let rx = max(1.0, (ws.shXX[e] * shScaleSq).squareRoot())
            let rz = max(1.0, (ws.shZZ[e] * shScaleSq).squareRoot())
            minX = min(minX, gx - rx)
            maxX = max(maxX, gx + rx)
            minZ = min(minZ, gz - rz)
            maxZ = max(maxZ, gz + rz)
        }
        guard maxX > minX && maxZ > minZ else { return }

        // Pad enough for 2-pass blur radius (~4.5 rig units, matching original spread = -4.5...4.5)
        let cell: Double = hi ? 1.35 : 1.75
        let blurRadius = max(2, Int((3.6 / cell).rounded()))
        let pad = Double(blurRadius * 2 + 2) * cell
        minX -= pad
        maxX += pad
        minZ -= pad
        maxZ += pad

        let w = min(160, max(8, Int(ceil((maxX - minX) / cell))))
        let h = min(160, max(8, Int(ceil((maxZ - minZ) / cell))))
        let stepX = (maxX - minX) / Double(w)
        let stepZ = (maxZ - minZ) / Double(h)
        let invStepX = 1.0 / stepX
        let invStepZ = 1.0 / stepZ
        let pixelCount = w * h

        if ws.shadowBufA.count < pixelCount {
            ws.shadowBufA = [UInt8](repeating: 0, count: pixelCount)
            ws.shadowBufB = [UInt8](repeating: 0, count: pixelCount)
        }

        ws.shadowBufA.withUnsafeMutableBufferPointer { bufA in
            bufA.baseAddress!.initialize(repeating: 0, count: pixelCount)

            @inline(__always)
            func stampEllipse(gx: Double, gz: Double, w00: Double, w01: Double, w11: Double, peakAlpha: UInt8) {
                let det = max(1e-5, w00 * w11 - w01 * w01)
                let invDet = 1.0 / det
                let i00 = w11 * invDet
                let i01 = -w01 * invDet
                let i11 = w00 * invDet

                let rx = max(1.0, w00.squareRoot()) * 1.12
                let rz = max(1.0, w11.squareRoot()) * 1.12

                let ix0 = max(0, Int(floor((gx - rx - minX) * invStepX)))
                let ix1 = min(w - 1, Int(ceil((gx + rx - minX) * invStepX)))
                // Row 0 maps to maxZ (CGContext mask top = rect.maxY), row (h-1) maps to minZ
                let iz0 = max(0, Int(floor((maxZ - (gz + rz)) * invStepZ)))
                let iz1 = min(h - 1, Int(ceil((maxZ - (gz - rz)) * invStepZ)))
                if ix0 > ix1 || iz0 > iz1 { return }

                let peak = Double(peakAlpha)
                for row in iz0...iz1 {
                    let z = maxZ - (Double(row) + 0.5) * stepZ
                    let dz = z - gz
                    let rowBase = row * w
                    let dzTerm = i11 * dz * dz
                    let twoI01Dz = 2.0 * i01 * dz
                    for col in ix0...ix1 {
                        let x = minX + (Double(col) + 0.5) * stepX
                        let dx = x - gx
                        let d2 = i00 * dx * dx + twoI01Dz * dx + dzTerm
                        if d2 <= 0.80 {
                            let idx = rowBase + col
                            if peakAlpha > bufA[idx] { bufA[idx] = peakAlpha }
                        } else if d2 < 1.22 {
                            let cov = (1.22 - d2) * (1.0 / 0.42)
                            let v = UInt8(min(255.0, max(0.0, cov * peak)))
                            let idx = rowBase + col
                            if v > bufA[idx] { bufA[idx] = v }
                        }
                    }
                }
            }

            // 2. Rasterize every projected ellipsoid + interpolated bridges along spans
            for sp in ws.spans {
                let start = sp.a
                let end = sp.b
                for e in start...end {
                    let gx = rx0 + (ws.shX[e] - rx0) * shScale
                    let gz = rz0 + (ws.shZ[e] - rz0) * shScale
                    let w00 = ws.shXX[e] * shScaleSq
                    let w01 = ws.shXZ[e] * shScaleSq
                    let w11 = ws.shZZ[e] * shScaleSq
                    let heightFade = clamp(1.0 - max(0.0, ws.wy[e] - 10.0) / 85.0, 0.52, 1.0)
                    let peak = UInt8(min(255.0, (255.0 * heightFade).rounded()))
                    stampEllipse(gx: gx, gz: gz, w00: w00, w01: w01, w11: w11, peakAlpha: peak)

                    // Bridge gaps between adjacent ellipsoids in legs/tail/spine so shadow stays continuous
                    if e < end {
                        let e2 = e + 1
                        let gx2 = rx0 + (ws.shX[e2] - rx0) * shScale
                        let gz2 = rz0 + (ws.shZ[e2] - rz0) * shScale
                        let distSq = (gx2 - gx) * (gx2 - gx) + (gz2 - gz) * (gz2 - gz)
                        let rEst = max(2.5, min(ws.shMinR[e], ws.shMinR[e2]) * shScale)
                        if distSq > rEst * rEst * 0.65 {
                            let w00_2 = ws.shXX[e2] * shScaleSq
                            let w01_2 = ws.shXZ[e2] * shScaleSq
                            let w11_2 = ws.shZZ[e2] * shScaleSq
                            let hFade2 = clamp(1.0 - max(0.0, (ws.wy[e] + ws.wy[e2]) * 0.5 - 10.0) / 85.0, 0.52, 1.0)
                            let midPeak = UInt8(min(255.0, (255.0 * hFade2).rounded()))
                            stampEllipse(
                                gx: (gx + gx2) * 0.5,
                                gz: (gz + gz2) * 0.5,
                                w00: (w00 + w00_2) * 0.5,
                                w01: (w01 + w01_2) * 0.5,
                                w11: (w11 + w11_2) * 0.5,
                                peakAlpha: midPeak
                            )
                        }
                    }
                }
            }

            // 3. Two-pass separable O(W*H) box blur for silky penumbra (zero banding, <0.03ms)
            ws.shadowBufB.withUnsafeMutableBufferPointer { bufB in
                let win = Int32(blurRadius * 2 + 1)
                let halfWin = win >> 1
                for _ in 0..<2 {
                    // Horizontal: bufA -> bufB
                    for row in 0..<h {
                        let base = row * w
                        var sum: Int32 = 0
                        for k in -blurRadius...blurRadius {
                            let c = min(w - 1, max(0, k))
                            sum += Int32(bufA[base + c])
                        }
                        for col in 0..<w {
                            bufB[base + col] = UInt8((sum + halfWin) / win)
                            let outIdx = max(0, col - blurRadius)
                            let inIdx = min(w - 1, col + blurRadius + 1)
                            sum += Int32(bufA[base + inIdx]) - Int32(bufA[base + outIdx])
                        }
                    }
                    // Vertical: bufB -> bufA
                    for col in 0..<w {
                        var sum: Int32 = 0
                        for k in -blurRadius...blurRadius {
                            let r = min(h - 1, max(0, k))
                            sum += Int32(bufB[r * w + col])
                        }
                        for row in 0..<h {
                            bufA[row * w + col] = UInt8((sum + halfWin) / win)
                            let outRow = max(0, row - blurRadius)
                            let inRow = min(h - 1, row + blurRadius + 1)
                            sum += Int32(bufB[inRow * w + col]) - Int32(bufB[outRow * w + col])
                        }
                    }
                }
            }
        }

        // 4. Composite soft alpha mask onto ground plane in a single pass (decode [1, 0] maps 255 -> opaque shadow, 0 -> clear)
        let data = Data(bytes: ws.shadowBufA, count: pixelCount)
        guard let provider = CGDataProvider(data: data as CFData) else { return }
        let decode: [CGFloat] = [1.0, 0.0]
        guard let maskImg = CGImage(
            maskWidth: w,
            height: h,
            bitsPerComponent: 8,
            bitsPerPixel: 8,
            bytesPerRow: w,
            provider: provider,
            decode: decode,
            shouldInterpolate: true
        ) else { return }

        ctx.saveGState()
        ctx.scaleBy(x: 1.0, y: CGFloat(CatRigSpec.sinElev))
        let shadowRect = CGRect(x: minX, y: minZ, width: maxX - minX, height: maxZ - minZ)
        ctx.clip(to: shadowRect, mask: maskImg)
        ctx.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: CGFloat(totalAlpha)))
        ctx.fill(shadowRect)
        ctx.restoreGState()
    }

    // MARK: - 3D Depth-Aware Crease / Rim Highlights (`zq`)

    private static func drawDepthRim(
        in ctx: CGContext,
        ws: RigWorkspace,
        rig: SolvedCatRig,
        rimColor: CGColor,
        effScale: Double
    ) {
        let rimWidth = max(0.85, 1.0 / effScale)
        ctx.setFillColor(rimColor)
        ctx.beginPath()

        let gw = ws.gridW
        let gh = ws.gridH
        let x0 = ws.gridX0
        let y0 = ws.gridY0
        let step = ws.gridStep

        for sp in ws.spans where sp.rim != 0 {
            let rimKind = sp.rim
            let selfBit = 1 << sp.part
            let mask: Int
            if rimKind == 1 {
                mask = selfBit
            } else if rimKind == 2 {
                mask = selfBit | (1 << RigWorkspace.partEarL) | (1 << RigWorkspace.partEarR)
            } else {
                mask = selfBit | (1 << RigWorkspace.partSkull)
            }
            let dMin: Double = rimKind == 3 ? 5.0 : (rimKind == 2 ? 0.8 : 0.6)
            let dMax: Double = rimKind == 3 ? 14.0 : (rimKind == 2 ? 5.0 : 3.6)
            let earTip: (x: Double, y: Double, depth: Double)? = rimKind == 3
                ? CatRigSolver.projectRigYDown(sp.part == RigWorkspace.partEarL ? rig.earL.tip : rig.earR.tip)
                : nil

            let loops = ws.marchingSquares(
                grid: ws.partSDF[sp.part],
                iso: 0.0,
                smoothPasses: 3,
                bounds: ws.partBounds(partId: sp.part)
            )
            for loop in loops {
                let m = loop.count / 2
                guard m >= 6 else { continue }
                var weight = [Double](repeating: 0, count: m)
                var nx = [Double](repeating: 0, count: m)
                var ny = [Double](repeating: 0, count: m)
                var anyPositive = false

                for q in 0..<m {
                    let prev = (q - 2 + m) % m
                    let next = (q + 2) % m
                    let tx = loop[next * 2] - loop[prev * 2]
                    let ty = loop[next * 2 + 1] - loop[prev * 2 + 1]
                    let len = max(1e-6, hypot(tx, ty))
                    let onx = ty / len
                    let ony = -tx / len
                    nx[q] = onx
                    ny[q] = ony

                    let ux = loop[q * 2]
                    let uy = loop[q * 2 + 1]
                    var depthSum = 0.0
                    var wSum = 0.0
                    for idx in sp.a...sp.b {
                        let dx = ux - ws.cx[idx]
                        let dy = uy - ws.cy[idx]
                        let dist = (dx * dx + dy * dy).squareRoot() - ws.approxR[idx]
                        if dist > 12.0 { continue }
                        let wt = dist > 0 ? exp(-dist / 1.5) : 1.0
                        depthSum += wt * (ws.cz[idx] + ws.dzx[idx] * dx + ws.dzy[idx] * dy)
                        wSum += wt
                    }
                    if wSum < 1e-9 { continue }
                    let myDepth = depthSum / wSum
                    let bgDepth = ws.depthAt(x: ux + onx * 0.6, y: uy + ony * 0.6, skipMask: mask)
                    let gc = min(max(Int(((ux - x0) / step).rounded()), 0), gw - 1)
                    let gr = min(max(Int(((uy - y0) / step).rounded()), 0), gh - 1)
                    let inside = Double(-ws.mergedSDF[gr * gw + gc])
                    if bgDepth > -1e8 && bgDepth < myDepth + 0.4 {
                        var val = smooth(dMin, dMax, myDepth - bgDepth) * smooth(0.8, 2.6, inside)
                        if let tip = earTip {
                            val *= 1.0 - smooth(7.0, 15.0, hypot(ux - tip.x, uy - tip.y))
                        }
                        weight[q] = val
                        if val > 0 { anyPositive = true }
                    }
                }
                if !anyPositive { continue }

                // Morphological close + open + 2 box smooths
                let rad = max(1, Int((2.6 / step).rounded()))
                func morph(_ useMax: Bool) {
                    var nextW = [Double](repeating: 0, count: m)
                    for p in 0..<m {
                        var v = weight[p]
                        for u in -rad...rad {
                            let cand = weight[(p + u + m) % m]
                            v = useMax ? max(v, cand) : min(v, cand)
                        }
                        nextW[p] = v
                    }
                    weight = nextW
                }
                morph(true); morph(false); morph(false); morph(true)
                let denom = Double(2 * rad + 1)
                for _ in 0..<2 {
                    var nextW = [Double](repeating: 0, count: m)
                    for p in 0..<m {
                        var sum = 0.0
                        for u in -rad...rad {
                            sum += weight[(p + u + m) % m]
                        }
                        nextW[p] = sum / denom
                    }
                    weight = nextW
                }

                var start = 0
                while start < m && weight[start] > 0.04 { start += 1 }
                if start == m { start = 0 }

                var q = 0
                while q < m {
                    if weight[(start + q) % m] <= 0.04 {
                        q += 1
                        continue
                    }
                    var end = q
                    var arcLen = 0.0
                    var peak = 0.0
                    while end < m && weight[(start + end) % m] > 0.04 {
                        let d0 = (start + end) % m
                        let d1 = (d0 + 1) % m
                        arcLen += hypot(loop[d1 * 2] - loop[d0 * 2], loop[d1 * 2 + 1] - loop[d0 * 2 + 1])
                        peak = max(peak, weight[d0])
                        end += 1
                    }
                    if arcLen > 9.0 && peak > 0.45 {
                        for u in q..<end {
                            let d = (start + u) % m
                            let pt = CGPoint(x: loop[d * 2], y: loop[d * 2 + 1])
                            if u == q { ctx.move(to: pt) } else { ctx.addLine(to: pt) }
                        }
                        for u in stride(from: end - 1, through: q, by: -1) {
                            let d = (start + u) % m
                            let thick = weight[d] * rimWidth
                            ctx.addLine(to: CGPoint(x: loop[d * 2] - nx[d] * thick, y: loop[d * 2 + 1] - ny[d] * thick))
                        }
                        ctx.closePath()
                    }
                    q = end
                }
            }
        }
        ctx.fillPath()
    }

    // MARK: - 3D Surface-Wrapped Tabby Stripes (`sV` + `Tq`)

    private struct SurfaceSample {
        let p: Vec3
        let n: Vec3
        let t: Vec3
    }

    private static func drawSurfaceBand(
        in ctx: CGContext,
        ws: RigWorkspace,
        sampleAt: (Double) -> SurfaceSample,
        halfWidth: Double,
        steps: Int,
        depthBias: Double,
        taper: Bool = true
    ) {
        struct EvalPt {
            let k: Double
            let s: SurfaceSample
            let q: (x: Double, y: Double, depth: Double)
            let hidden: Int // 0 visible, 1 backfacing, 2 occluded
        }

        let sinE = CatRigSpec.sinElev
        let cosE = CatRigSpec.cosElev

        func eval(_ k: Double) -> EvalPt {
            let s = sampleAt(k)
            let q = CatRigSolver.projectRigYDown(s.p)
            let hidden: Int
            if s.n.y * sinE + s.n.z * cosE < -0.12 {
                hidden = 1
            } else if ws.depthAt(x: q.x, y: q.y, skipMask: 0) > q.depth + depthBias {
                hidden = 2
            } else {
                hidden = 0
            }
            return EvalPt(k: k, s: s, q: q, hidden: hidden)
        }

        func bisect(_ vis: EvalPt, _ hid: EvalPt) -> (pt: EvalPt, cut: Bool) {
            var a = vis
            var b = hid
            for _ in 0..<4 {
                let mid = eval((a.k + b.k) * 0.5)
                if mid.hidden != 0 { b = mid } else { a = mid }
            }
            return (a, b.hidden == 2)
        }

        var run: [EvalPt] = []
        var startCut = false

        func flush(endCut: Bool) {
            let wCount = run.count
            guard wCount >= 2 else { run.removeAll(keepingCapacity: true); return }
            var dists = [Double](repeating: 0, count: wCount)
            for i in 1..<wCount {
                dists[i] = dists[i - 1] + hypot(run[i].q.x - run[i - 1].q.x, run[i].q.y - run[i - 1].q.y)
            }
            let totalLen = dists[wCount - 1]
            let visScale = smooth(halfWidth * 1.4, halfWidth * 4.0, totalLen)
            let endFade = halfWidth * 4.0
            if visScale > 0.05 {
                var sideA: [CGPoint] = []
                var sideB: [CGPoint] = []
                sideA.reserveCapacity(wCount)
                sideB.reserveCapacity(wCount)
                for i in 0..<wCount {
                    let pt = run[i]
                    var hw = halfWidth * visScale * (taper ? pow(max(0.0, 1.0 - pt.k * pt.k), 0.6) : 1.0)
                    if taper && startCut { hw *= min(1.0, dists[i] / endFade).squareRoot() }
                    if taper && endCut { hw *= min(1.0, (totalLen - dists[i]) / endFade).squareRoot() }
                    let pA = CatRigSolver.projectRigYDown(pt.s.p + pt.s.t * hw)
                    let pB = CatRigSolver.projectRigYDown(pt.s.p - pt.s.t * hw)
                    sideA.append(CGPoint(x: pA.x, y: pA.y))
                    sideB.append(CGPoint(x: pB.x, y: pB.y))
                }
                func trace(_ pts: [CGPoint]) {
                    for p in 1..<pts.count {
                        ctx.addQuadCurve(
                            to: CGPoint(x: (pts[p - 1].x + pts[p].x) * 0.5, y: (pts[p - 1].y + pts[p].y) * 0.5),
                            control: pts[p - 1]
                        )
                    }
                    ctx.addLine(to: pts[pts.count - 1])
                }
                ctx.move(to: sideA[0])
                trace(sideA)
                sideB.reverse()
                ctx.addLine(to: sideB[0])
                trace(sideB)
                ctx.closePath()
            }
            run.removeAll(keepingCapacity: true)
        }

        var prev: EvalPt?
        for m in 0...steps {
            let cur = eval(Double(m) / Double(steps) * 2.0 - 1.0)
            if cur.hidden != 0 {
                if let p = prev, p.hidden == 0 {
                    let edge = bisect(p, cur)
                    if edge.pt.k != p.k { run.append(edge.pt) }
                    flush(endCut: edge.cut)
                }
            } else {
                if let p = prev, p.hidden != 0 {
                    let edge = bisect(cur, p)
                    startCut = edge.cut
                    if edge.pt.k != cur.k { run.append(edge.pt) }
                } else if prev == nil {
                    startCut = false
                }
                run.append(cur)
            }
            prev = cur
        }
        flush(endCut: false)
    }

    private static func drawStripes(
        in ctx: CGContext,
        ws: RigWorkspace,
        rig: SolvedCatRig,
        pose: CatPose,
        stripeColor: CGColor,
        proportion: CatProportion = .classic,
        furLength: CatFurLength = .short,
        hi: Bool
    ) {
        let m = CatRigSpec.ProportionMetrics.metrics(for: proportion)
        let bodyFluff: Double = furLength == .long ? 1.11 : 1.0
        let frame = rig.frame
        let steps = hi ? 28 : 16
        ctx.setFillColor(stripeColor)
        ctx.beginPath()

        func ringSampler(center: Vec3, tangent: Vec3, upHint: Vec3, radius: Double, arcSpan: Double) -> (Double) -> SurfaceSample {
            let v = (upHint - tangent * upHint.dot(tangent)).normalized(fallback: Vec3(0, 1, 0))
            let o = tangent.cross(v)
            return { k in
                let ang = k * arcSpan
                let n = v * cos(ang) + o * sin(ang)
                return SurfaceSample(p: center + n * radius, n: n, t: tangent)
            }
        }

        func bezTangent(_ a: Vec3, _ b: Vec3, _ c: Vec3, _ u: Double) -> Vec3 {
            (Vec3.bezier(a, b, c, t: min(1.0, u + 0.05)) - Vec3.bezier(a, b, c, t: max(0.0, u - 0.05))).normalized()
        }

        // Torso stripes
        let up = rig.up
        let slScale = clamp(pow(28.0 / max(rig.spineLen, 8.0), 0.25), 0.93, 1.13)
        let rPelvis = mix(14.8, 19.0, up) * slScale * m.bodyScale * bodyFluff
        let rMid = mix(14.4, 19.0, up) * slScale * m.bodyScale * bodyFluff
        let rChest = mix(14.6, 16.4, up) * slScale * m.bodyScale * bodyFluff
        let torsoBands: [(Double, Double, Double)] = [
            (-0.02, 1.5, 1.9), (0.24, 1.95, 2.1), (0.49, 1.5, 2.1), (0.74, 1.95, 2.1), (0.98, 1.45, 1.9)
        ]
        for (u, arc, hw) in torsoBands {
            let center = Vec3.bezier(rig.pelvis, rig.mid, rig.chest, t: u)
            let rad = (1 - u) * (1 - u) * rPelvis + 2 * u * (1 - u) * rMid + u * u * rChest
            drawSurfaceBand(
                in: ctx, ws: ws,
                sampleAt: ringSampler(
                    center: center,
                    tangent: bezTangent(rig.pelvis, rig.mid, rig.chest, clamp(u, 0, 1)),
                    upHint: rig.back,
                    radius: rad,
                    arcSpan: arc
                ),
                halfWidth: hw, steps: steps, depthBias: 4.0
            )
        }

        // Leg stripes
        for leg in [rig.legFL, rig.legFR, rig.legBL, rig.legBR] {
            let rootAnchor = leg.hip.lerped(to: leg.isFront ? rig.chest : rig.pelvis, t: 0.22)
            let outHint = frame.dir(Vec3(leg.side, 0, 0.35))
            let ctrl = Vec3(
                leg.knee.x * 1.7 - (leg.hip.x + leg.paw.x) * 0.35,
                leg.knee.y * 1.7 - (leg.hip.y + leg.paw.y) * 0.35,
                leg.knee.z * 1.7 - (leg.hip.z + leg.paw.z) * 0.35
            )
            let r0 = (leg.isFront ? 7.4 : mix(8.6, 12.0, up)) * m.legScale
            let r1 = (leg.isFront ? 6.4 : mix(7.2, 9.5, up)) * m.legScale
            for u in [0.56, 0.86] {
                let rad = (1 - u) * (1 - u) * r0 + 2 * u * (1 - u) * r1 + u * u * (5.1 * m.pawScale)
                drawSurfaceBand(
                    in: ctx, ws: ws,
                    sampleAt: ringSampler(
                        center: Vec3.bezier(rootAnchor, ctrl, leg.paw, t: u),
                        tangent: bezTangent(rootAnchor, ctrl, leg.paw, u),
                        upHint: outHint,
                        radius: rad,
                        arcSpan: 1.35
                    ),
                    halfWidth: 1.35, steps: 10, depthBias: 2.5
                )
            }
        }

        // Tail stripes & tip
        let tailN = CatRigSpec.tailN
        let viewUp = Vec3(0, CatRigSpec.sinElev, CatRigSpec.cosElev)
        for u in [2.5, 4.7, 6.9, 9.1] {
            let idx = Int(floor(u))
            let pos = rig.tail[idx].lerped(to: rig.tail[idx + 1], t: u - Double(idx))
            let tan = (rig.tail[idx + 1] - rig.tail[idx]).normalized(fallback: Vec3(0, 1, 0))
            drawSurfaceBand(
                in: ctx, ws: ws,
                sampleAt: ringSampler(center: pos, tangent: tan, upHint: viewUp, radius: SolvedCatRig.tailRadius(u, proportion: proportion, furLength: furLength), arcSpan: 1.75),
                halfWidth: 1.25 * (furLength == .long ? 1.45 : (proportion == .round ? 1.18 : 1.0)), steps: 10, depthBias: 2.0, taper: false
            )
        }
        ctx.fillPath()

        let tipProj = CatRigSolver.projectRigYDown(rig.tail[tailN])
        if ws.depthAt(x: tipProj.x, y: tipProj.y, skipMask: 1 << RigWorkspace.partTail) < tipProj.depth + 1.0 {
            ctx.beginPath()
            for u in [10.9, 11.4, 12.0] {
                let idx = min(tailN - 1, Int(floor(u)))
                let pt = CatRigSolver.projectRigYDown(rig.tail[idx].lerped(to: rig.tail[idx + 1], t: u - Double(idx)))
                let r = SolvedCatRig.tailRadius(u, proportion: proportion, furLength: furLength) + 1.2
                ctx.move(to: CGPoint(x: pt.x + r, y: pt.y))
                ctx.addArc(center: CGPoint(x: pt.x, y: pt.y), radius: CGFloat(r), startAngle: 0, endAngle: CGFloat(tau), clockwise: false)
            }
            ctx.fillPath()
        }

        // Head cheek, crown & forehead M stripes
        let sk = m.skull
        let hxN = rig.headAxisX.normalized()
        let hyN = rig.headAxisY.normalized()
        let hzN = rig.headAxisZ.normalized()

        func skullPoint(az: Double, el: Double) -> (p: Vec3, n: Vec3) {
            let sx = sk.0 * sin(az)
            let sy = sk.1 * cos(az) * sin(el)
            let sz = sk.2 * cos(az) * cos(el)
            let nx = sx / (sk.0 * sk.0)
            let ny = sy / (sk.1 * sk.1)
            let nz = sz / (sk.2 * sk.2)
            let n = (hxN * nx + hyN * ny + hzN * nz).normalized()
            return (rig.headPoint(sx, sy, sz), n)
        }

        func headBand(_ a0: Double, _ e0: Double, _ a1: Double, _ e1: Double, _ hw: Double, _ st: Int) {
            drawSurfaceBand(
                in: ctx, ws: ws,
                sampleAt: { k in
                    let u = (k + 1.0) * 0.5
                    let p0 = skullPoint(az: mix(a0, a1, u), el: mix(e0, e1, u))
                    let p1 = skullPoint(az: mix(a0, a1, u + 0.03), el: mix(e0, e1, u + 0.03))
                    let t = (p1.p - p0.p).cross(p0.n).normalized()
                    return SurfaceSample(p: p0.p, n: p0.n, t: t)
                },
                halfWidth: hw, steps: st, depthBias: 1.2
            )
        }

        ctx.beginPath()
        for side in [1.0, -1.0] {
            headBand(side * 0.98, 0.02, side * 1.5, -0.25, 1.25, 8)
            headBand(side * 0.94, -0.42, side * 1.42, -0.95, 1.2, 8)
            headBand(side * 0.36, 1.85, side * 0.42, 2.75, 1.5, 10)
        }
        headBand(0, 1.75, 0, 2.95, 1.7, 12)
        ctx.fillPath()

        // Forehead M-stripes fade smoothly out under the Loading spinner
        let foreheadAlpha = 1.0 - clamp(pose.spinner.alpha, 0.0, 1.0)
        if foreheadAlpha > 0.01 {
            ctx.saveGState()
            ctx.setAlpha(CGFloat(foreheadAlpha))
            ctx.beginPath()
            headBand(0, 0.62, 0, 1.6, 1.7, 12)
            for side in [1.0, -1.0] {
                headBand(side * 0.27, 0.68, side * 0.3, 1.5, 1.5, 12)
            }
            ctx.fillPath()
            ctx.restoreGState()
        }
    }

    /// Subtle white chest bib & paw mittens for the Tuxedo coat, clipped cleanly inside the SDF silhouette.
    private static func drawTuxedoMarkings(in ctx: CGContext, rig: SolvedCatRig) {
        let sinE = CatRigSpec.sinElev
        let cosE = CatRigSpec.cosElev
        let forwardDot = rig.headAxisZ.y * sinE + rig.headAxisZ.z * cosE
        ctx.setFillColor(CGColor(srgbRed: 0.965, green: 0.965, blue: 0.955, alpha: 1.0))

        if forwardDot > 0.05 {
            let bibPos = CatRigSolver.projectRigYDown(rig.chest + rig.headAxisZ.normalized() * 8.0 + Vec3(0, -3.5, 0))
            let rx = 8.5 * min(1.0, forwardDot * 1.4)
            let ry = 10.5
            ctx.fillEllipse(in: CGRect(x: bibPos.x - rx, y: bibPos.y - ry, width: rx * 2, height: ry * 2))
        }
        for leg in [rig.legFL, rig.legFR, rig.legBL, rig.legBR] {
            let p = CatRigSolver.projectRigYDown(leg.foot)
            ctx.fillEllipse(in: CGRect(x: p.x - 4.4, y: p.y - 3.6, width: 8.8, height: 7.2))
        }
    }

    /// Classic Chinese Li Hua Tabby & White (狸花加白) snow-white markings:
    /// white chest bib, soft white lower belly, cute white muzzle/chin, and 4 white socks!
    private static func drawLiHuaWhiteMarkings(in ctx: CGContext, rig: SolvedCatRig) {
        let sinE = CatRigSpec.sinElev
        let cosE = CatRigSpec.cosElev
        let forwardDot = rig.headAxisZ.y * sinE + rig.headAxisZ.z * cosE
        let hz = rig.headAxisZ.normalized()
        let hy = rig.headAxisY.normalized()

        ctx.setFillColor(CGColor(srgbRed: 0.975, green: 0.972, blue: 0.960, alpha: 1.0))

        // 1. Soft white lower belly connecting chest and pelvis
        let bellyCenter = (rig.chest + rig.pelvis) * 0.5 + Vec3(0, -7.8, 0)
        let bellyP = CatRigSolver.projectRigYDown(bellyCenter)
        ctx.fillEllipse(in: CGRect(x: bellyP.x - 11.5, y: bellyP.y - 6.5, width: 23.0, height: 13.0))

        // 2. Crisp white chest bib & adorable white chin/lower cheeks when facing viewer
        if forwardDot > -0.05 {
            let vis = min(1.0, max(0.25, (forwardDot + 0.15) * 1.25))
            let bibPos = CatRigSolver.projectRigYDown(rig.chest + hz * 8.2 + Vec3(0, -4.0, 0))
            let rx = 10.2 * vis
            let ry = 12.2
            ctx.fillEllipse(in: CGRect(x: bibPos.x - rx, y: bibPos.y - ry, width: rx * 2, height: ry * 2))

            // White chin & plump white muzzle cheeks below the eyes
            let muzzleWorld = rig.head + hz * 11.5 - hy * 6.8
            let mP = CatRigSolver.projectRigYDown(muzzleWorld)
            let mrx = 9.4 * vis
            let mry = 6.2
            ctx.fillEllipse(in: CGRect(x: mP.x - mrx, y: mP.y - mry, width: mrx * 2, height: mry * 2))
        }

        // 3. Cute white socks on all 4 paws (paw + lower ankle)
        for leg in [rig.legFL, rig.legFR, rig.legBL, rig.legBR] {
            let footP = CatRigSolver.projectRigYDown(leg.foot)
            ctx.fillEllipse(in: CGRect(x: footP.x - 5.2, y: footP.y - 4.4, width: 10.4, height: 8.8))
            let ankle = leg.foot.lerped(to: leg.knee, t: 0.34)
            let ankleP = CatRigSolver.projectRigYDown(ankle)
            ctx.fillEllipse(in: CGRect(x: ankleP.x - 4.5, y: ankleP.y - 4.2, width: 9.0, height: 8.4))
        }
    }

    /// Declarative white-spotting renderer for custom AI-generated cat profiles.
    private static func drawCustomWhiteMarkings(in ctx: CGContext, rig: SolvedCatRig, white: WhiteMarkingSpec, proportion: CatProportion = .classic, furLength: CatFurLength = .short) {
        let m = CatRigSpec.ProportionMetrics.metrics(for: proportion)
        let bs = m.bodyScale * (furLength == .long ? 1.16 : 1.0)
        let hs = m.skull.0 / CatRigSpec.skull.0
        let sinE = CatRigSpec.sinElev
        let cosE = CatRigSpec.cosElev
        let forwardDot = rig.headAxisZ.y * sinE + rig.headAxisZ.z * cosE
        let hz = rig.headAxisZ.normalized()
        let hy = rig.headAxisY.normalized()
        let col = CustomCoatStore.parseHexColor(white.colorHex, fallback: CGColor(srgbRed: 0.975, green: 0.972, blue: 0.960, alpha: 1.0))
        ctx.setFillColor(col)

        if white.belly {
            let s = max(0.3, min(1.8, white.bellyScale)) * bs
            let bellyCenter = (rig.chest + rig.pelvis) * 0.5 + Vec3(0, -7.8 * bs, 0)
            let p = CatRigSolver.projectRigYDown(bellyCenter)
            let rx = 11.5 * s
            let ry = 6.5 * s
            ctx.fillEllipse(in: CGRect(x: p.x - rx, y: p.y - ry, width: rx * 2, height: ry * 2))
        }

        if forwardDot > -0.08 {
            let vis = min(1.0, max(0.25, (forwardDot + 0.15) * 1.25))
            if white.chestBib {
                let s = max(0.3, min(1.8, white.chestScale)) * bs
                let bibPos = CatRigSolver.projectRigYDown(rig.chest + hz * (8.2 * bs) + Vec3(0, -4.0 * bs, 0))
                let rx = 10.2 * vis * s
                let ry = 12.2 * s
                ctx.fillEllipse(in: CGRect(x: bibPos.x - rx, y: bibPos.y - ry, width: rx * 2, height: ry * 2))
            }
            if white.muzzle {
                let s = max(0.3, min(1.8, white.muzzleScale)) * hs
                let muzzleWorld = rig.head + hz * (11.5 * hs) - hy * (6.8 * hs)
                let mP = CatRigSolver.projectRigYDown(muzzleWorld)
                let mrx = 9.4 * vis * s
                let mry = 6.2 * s
                ctx.fillEllipse(in: CGRect(x: mP.x - mrx, y: mP.y - mry, width: mrx * 2, height: mry * 2))
            }
            if white.noseBlaze {
                let bottom = CatRigSolver.projectRigYDown(rig.head + hz * (12.0 * hs) - hy * (5.2 * hs))
                let top = CatRigSolver.projectRigYDown(rig.head + hz * (11.4 * hs) + hy * (6.2 * hs))
                let halfW = 7.2 * vis * hs
                let path = CGMutablePath()
                path.move(to: CGPoint(x: top.x, y: top.y))
                path.addLine(to: CGPoint(x: bottom.x - halfW, y: bottom.y))
                path.addLine(to: CGPoint(x: bottom.x + halfW, y: bottom.y))
                path.closeSubpath()
                ctx.addPath(path)
                ctx.fillPath()
            }
        }

        if white.socks {
            let h = max(0.12, min(0.75, white.sockHeight))
            let ps = m.pawScale
            for leg in [rig.legFL, rig.legFR, rig.legBL, rig.legBR] {
                let footP = CatRigSolver.projectRigYDown(leg.foot)
                ctx.fillEllipse(in: CGRect(x: footP.x - 5.2 * ps, y: footP.y - 4.4 * ps, width: 10.4 * ps, height: 8.8 * ps))
                let ankle = leg.foot.lerped(to: leg.knee, t: h)
                let ankleP = CatRigSolver.projectRigYDown(ankle)
                ctx.fillEllipse(in: CGRect(x: ankleP.x - 4.6 * ps, y: ankleP.y - 4.3 * ps, width: 9.2 * ps, height: 8.6 * ps))
            }
        }
    }

    /// Declarative color patches for Calico (三花), Ragdoll/Siamese (重点色), Cow (奶牛斑), and ear/tail accents.
    private static func drawCustomPatches(in ctx: CGContext, rig: SolvedCatRig, patches: PatchMarkingSpec) {
        let sinE = CatRigSpec.sinElev
        let cosE = CatRigSpec.cosElev
        let forwardDot = rig.headAxisZ.y * sinE + rig.headAxisZ.z * cosE
        let hx = rig.headAxisX.normalized()
        let hy = rig.headAxisY.normalized()
        let hz = rig.headAxisZ.normalized()

        if let saddleHex = patches.saddleHex {
            let c = CustomCoatStore.parseHexColor(saddleHex, fallback: CatPalette.colInk)
            ctx.setFillColor(c)
            let saddleCenter = (rig.chest + rig.pelvis) * 0.5 + Vec3(0, 6.2, 0)
            let p = CatRigSolver.projectRigYDown(saddleCenter)
            ctx.fillEllipse(in: CGRect(x: p.x - 14.5, y: p.y - 11.0, width: 29.0, height: 22.0))
        }

        if let maskHex = patches.faceMaskHex, forwardDot > -0.1 {
            let c = CustomCoatStore.parseHexColor(maskHex, fallback: CatPalette.colInk)
            ctx.setFillColor(c)
            let s = max(0.4, min(1.5, patches.faceMaskScale ?? 1.0))
            let maskP = CatRigSolver.projectRigYDown(rig.head + hz * 10.5 - hy * 1.0)
            let rx = 12.2 * s * min(1.0, max(0.4, forwardDot + 0.35))
            let ry = 10.4 * s
            ctx.fillEllipse(in: CGRect(x: maskP.x - rx, y: maskP.y - ry, width: rx * 2, height: ry * 2))
        }

        if let cheekHex = patches.cheekPatchHex {
            let c = CustomCoatStore.parseHexColor(cheekHex, fallback: CatPalette.colInk)
            ctx.setFillColor(c)
            let sideStr = (patches.cheekPatchSide ?? "left").lowercased()
            let sides: [Double] = sideStr == "both" ? [1.0, -1.0] : (sideStr == "right" ? [-1.0] : [1.0])
            for s in sides {
                let cheekP = CatRigSolver.projectRigYDown(rig.head + hx * (8.5 * s) + hy * 4.5 + hz * 3.5)
                ctx.fillEllipse(in: CGRect(x: cheekP.x - 9.5, y: cheekP.y - 9.5, width: 19.0, height: 19.0))
            }
        }

        if let leftHex = patches.earLeftHex {
            let c = CustomCoatStore.parseHexColor(leftHex, fallback: CatPalette.colInk)
            ctx.setFillColor(c)
            let earMid = rig.earL.base.lerped(to: rig.earL.tip, t: 0.45)
            let p = CatRigSolver.projectRigYDown(earMid)
            ctx.fillEllipse(in: CGRect(x: p.x - 8.5, y: p.y - 9.5, width: 17.0, height: 19.0))
        }
        if let rightHex = patches.earRightHex {
            let c = CustomCoatStore.parseHexColor(rightHex, fallback: CatPalette.colInk)
            ctx.setFillColor(c)
            let earMid = rig.earR.base.lerped(to: rig.earR.tip, t: 0.45)
            let p = CatRigSolver.projectRigYDown(earMid)
            ctx.fillEllipse(in: CGRect(x: p.x - 8.5, y: p.y - 9.5, width: 17.0, height: 19.0))
        }

        if let tipHex = patches.tailTipHex, rig.tail.count >= 4 {
            let c = CustomCoatStore.parseHexColor(tipHex, fallback: CatPalette.colSticker)
            ctx.setFillColor(c)
            for idx in max(0, rig.tail.count - 3)..<rig.tail.count {
                let p = CatRigSolver.projectRigYDown(rig.tail[idx])
                ctx.fillEllipse(in: CGRect(x: p.x - 4.4, y: p.y - 4.4, width: 8.8, height: 8.8))
            }
        }
    }

    /// Renders bold, clean rounded-dome inner-ear bowls on the front face of chibi Frenchie bat ears.
    private static func drawFrenchieInnerEars(
        in ctx: CGContext,
        rig: SolvedCatRig,
        pose: CatPose,
        proportion: CatProportion,
        innerColor: CGColor
    ) {
        let m = CatRigSpec.ProportionMetrics.metrics(for: proportion, species: .frenchie)
        let sinE = CatRigSpec.sinElev
        let cosE = CatRigSpec.cosElev
        let hz = rig.headAxisZ.normalized()
        let hx = rig.headAxisX.normalized()
        let hy = rig.headAxisY.normalized()

        let earSpecs: [(Double, CatPose.Ear)] = [(1.0, pose.earL), (-1.0, pose.earR)]
        for (side, earParam) in earSpecs {
            let earNormal = (hz * 0.92 + hx * (side * 0.22) + hy * 0.08).normalized()
            let facing = earNormal.y * sinE + earNormal.z * cosE
            let vis = smooth(0.05, 0.34, facing)
            guard vis > 0.02 else { continue }

            // Sample full lush rounded-dome inner-ear oval leaving an even crisp fur border all around
            let steps = 14
            var leftEdge: [CGPoint] = []
            var rightEdge: [CGPoint] = []
            leftEdge.reserveCapacity(steps)
            rightEdge.reserveCapacity(steps)

            for i in 0..<steps {
                let t = Double(i) / Double(steps - 1)
                let u = 0.07 + 0.72 * t
                let wa = m.earH * u
                let sl = CatRigSolver.earSlice(side: side, ear: earParam, depth: wa, proportion: proportion, species: .frenchie)
                // Broad lush rounded-dome inner ear oval leaving an even crisp fur border all around
                let dome = pow(max(0.0, sin(t * .pi)), 0.28)
                let innerHW = sl.hw * (0.74 * dome)
                let zFront = sl.z + sl.th * 0.54

                let pIn = CatRigSolver.projectRigYDown(rig.headPoint(sl.x - side * innerHW, sl.y, zFront))
                let pOut = CatRigSolver.projectRigYDown(rig.headPoint(sl.x + side * innerHW, sl.y, zFront))
                leftEdge.append(CGPoint(x: pIn.x, y: pIn.y))
                rightEdge.append(CGPoint(x: pOut.x, y: pOut.y))
            }

            ctx.saveGState()
            ctx.setAlpha(CGFloat(vis))
            ctx.setFillColor(innerColor)
            ctx.beginPath()
            for (i, pt) in leftEdge.enumerated() {
                if i == 0 { ctx.move(to: pt) } else { ctx.addLine(to: pt) }
            }
            for pt in rightEdge.reversed() {
                ctx.addLine(to: pt)
            }
            ctx.closePath()
            ctx.fillPath()
            ctx.restoreGState()
        }
    }

    // MARK: - 3D Geodesic Skull Decals (`CV`, `BV`, `DV`)

    private struct DecalPoint {
        let u: Double
        let v: Double
        let f: Double
        let ok: Bool
    }

    private static func makeSkullDecal(
        ws: RigWorkspace,
        rig: SolvedCatRig,
        az: Double,
        el: Double,
        proportion: CatProportion = .classic,
        species: PetSpecies = .cat,
        depthBias: Double = 0.3
    ) -> (Double, Double) -> DecalPoint {
        let sk = CatRigSpec.ProportionMetrics.metrics(for: proportion, species: species).skull
        let hx = rig.headAxisX
        let hy = rig.headAxisY
        let hz = rig.headAxisZ
        let sinE = CatRigSpec.sinElev
        let cosE = CatRigSpec.cosElev

        let h = sin(az) * cos(el)
        let g = sin(el)
        let e = cos(az) * cos(el)
        let s = 1.0 / ((h / sk.0) * (h / sk.0) + (g / sk.1) * (g / sk.1) + (e / sk.2) * (e / sk.2)).squareRoot()
        let gx = h * s, gy = g * s, gz = e * s
        let normal = Vec3(gx / (sk.0 * sk.0), gy / (sk.1 * sk.1), gz / (sk.2 * sk.2)).normalized()
        let tangentU = Vec3(normal.z, 0, -normal.x).normalized(fallback: Vec3(1, 0, 0))
        let tangentV = normal.cross(tangentU)

        return { b, d in
            var tx = gx + tangentU.x * b + tangentV.x * d
            var ty = gy + tangentU.y * b + tangentV.y * d
            var tz = gz + tangentU.z * b + tangentV.z * d
            let p = 1.0 / ((tx / sk.0) * (tx / sk.0) + (ty / sk.1) * (ty / sk.1) + (tz / sk.2) * (tz / sk.2)).squareRoot()
            tx *= p; ty *= p; tz *= p
            let nx = tx / (sk.0 * sk.0)
            let ny = ty / (sk.1 * sk.1)
            let nz = tz / (sk.2 * sk.2)
            let nLen = hypot(hypot(nx, ny), nz)
            let ky = hx.y * nx + hy.y * ny + hz.y * nz
            let kz = hx.z * nx + hy.z * ny + hz.z * nz
            let world = rig.headPoint(tx, ty, tz)
            let facing = (ky * sinE + kz * cosE) / max(1e-9, nLen) / CatRigSpec.headScale
            let u = world.x
            let v = world.z * sinE - world.y * cosE
            let depth = world.z * cosE + world.y * sinE
            let ok = facing > 0.06 && ws.depthAt(x: u, y: v, skipMask: 1 << RigWorkspace.partSkull) < depth + depthBias
            return DecalPoint(u: u, v: v, f: facing, ok: ok)
        }
    }

    private static func strokeDecal(
        in ctx: CGContext,
        pts: [DecalPoint],
        closed: Bool,
        width: Double,
        minWidth: Double
    ) {
        let count = pts.count
        var fSum = 0.0
        var okCount = 0
        for p in pts where p.ok {
            fSum += p.f
            okCount += 1
        }
        guard okCount >= 2 else { return }
        ctx.setLineWidth(CGFloat(max(minWidth, width * (0.45 + 0.55 * clamp(fSum / Double(okCount) * 1.15, 0, 1)))))
        ctx.beginPath()
        if closed && okCount == count {
            for (i, p) in pts.enumerated() {
                let pt = CGPoint(x: p.u, y: p.v)
                if i == 0 { ctx.move(to: pt) } else { ctx.addLine(to: pt) }
            }
            ctx.closePath()
        } else {
            var start = 0
            if closed {
                while start < count && pts[start].ok { start += 1 }
            }
            var drawing = false
            for i in 0..<count {
                let p = pts[(start + i) % count]
                if p.ok {
                    let pt = CGPoint(x: p.u, y: p.v)
                    if drawing { ctx.addLine(to: pt) } else { ctx.move(to: pt) }
                    drawing = true
                } else {
                    drawing = false
                }
            }
        }
        ctx.strokePath()
    }

    /// 3D geodesic flat-vector chibi Frenchie face:
    /// Big dark round eyes framed by a crisp pale-cream sclera ring (zero busy glints or hard strokes),
    /// clean single pebble-oval button nose atop the 3-lobed peanut muzzle cloud, and a cute pink tongue on WOOF!/happy!
    private static func drawCustomFrenchieFace(
        in ctx: CGContext,
        ws: RigWorkspace,
        rig: SolvedCatRig,
        pose: CatPose,
        palette: CatPalette,
        proportion: CatProportion = .classic,
        effScale: Double,
        hi: Bool
    ) {
        let pm = CatRigSpec.ProportionMetrics.metrics(for: proportion, species: .frenchie)
        let eyes = pose.eyes
        let minW = 0.95 / effScale
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        let openVal = clamp(eyes.open, 0.0, 1.25)
        let happyVal = clamp(eyes.happy, 0.0, 1.0)
        let dizzyVal = clamp(eyes.dizzy, 0.0, 1.0)

        // 1. Wide-set flat-vector cream-ring chibi eyes (left +1, right -1)
        for side in [1.0, -1.0] {
            let decal = makeSkullDecal(
                ws: ws, rig: rig,
                az: side * pm.eyeAz + clamp(eyes.lookX, -1, 1) * 0.09,
                el: pm.eyeEl + clamp(eyes.lookY, -1, 1) * 0.09,
                proportion: proportion,
                species: .frenchie,
                depthBias: 2.2
            )
            let vis = smooth(0.06, 0.24, decal(0, 0).f)
            if vis <= 0 { continue }

            ctx.saveGState()
            ctx.setAlpha(CGFloat(vis))

            let ringColor = (side < 0 ? (palette.rightEye ?? palette.eye) : palette.eye)
            let closedArcColor = palette.lid

            if dizzyVal > 0.5 {
                ctx.setStrokeColor(closedArcColor)
                let segs = hi ? 44 : 30
                let phase = eyes.phase * side
                let maxR = pm.eyeR + 0.4
                var pts: [DecalPoint] = []
                pts.reserveCapacity(segs + 1)
                for i in 0...segs {
                    let u = Double(i) / Double(segs)
                    let ang = u * tau * 2.15 + phase
                    let rad = maxR * (0.06 + 0.94 * u)
                    pts.append(decal(cos(ang) * rad * side, sin(ang) * rad))
                }
                strokeDecal(in: ctx, pts: pts, closed: false, width: CatRigSpec.eyeW * 0.96, minWidth: minW)
                ctx.restoreGState()
                continue
            }

            let radius = pm.eyeR * mix(1.0, 0.75, dizzyVal * 2.0)
            let segs = hi ? 40 : 26
            let p = min(openVal, 1.0)
            var topLift = p > 0.12 ? mix(0.3, 1.0, (p - 0.12) / 0.88) : mix(-0.5, 0.3, p / 0.12)
            var botDrop = mix(-0.5, -1.0, min(1.0, p / 0.3))
            if openVal > 1.0 {
                topLift = openVal
                botDrop = -openVal
            }
            topLift = mix(topLift, 0.62, happyVal)
            botDrop = mix(botDrop, 0.62, happyVal)
            let yOff = mix(mix(1.2, 0.0, p), -2.0, happyVal)
            let xScale = mix(1.0, 1.04, max(happyVal, 1.0 - p))

            let aperture = max(0.0, topLift - botDrop)
            let pupilAlpha = smooth(0.20, 0.46, aperture)
            let closedAlpha = 1.0 - smooth(0.24, 0.54, aperture)

            func buildEyeLoop(scaleR: Double) -> [DecalPoint] {
                var out: [DecalPoint] = []
                out.reserveCapacity(segs)
                let r = radius * scaleR
                for k in 0..<segs {
                    let ang = Double(k) / Double(segs) * tau
                    let sv = sin(ang), cv = cos(ang)
                    let lx = cv * r * xScale
                    let ly = yOff + r * (sv > 0 ? topLift * sv : -botDrop * sv)
                    out.append(decal(lx, ly))
                }
                return out
            }

            func fillEyeLoop(_ pts: [DecalPoint], color: CGColor, alpha: Double) {
                let visible = pts.filter(\.ok)
                guard visible.count >= 3, alpha > 0.01 else { return }
                ctx.saveGState()
                ctx.setAlpha(CGFloat(vis * alpha))
                ctx.setFillColor(color)
                ctx.beginPath()
                for (i, pt) in visible.enumerated() {
                    let cg = CGPoint(x: pt.u, y: pt.v)
                    if i == 0 { ctx.move(to: cg) } else { ctx.addLine(to: cg) }
                }
                ctx.closePath()
                ctx.fillPath()
                ctx.restoreGState()
            }

            // Flat-vector sticker eye: crisp pale-cream outer ring disc + big solid dark-espresso inner circle!
            if pupilAlpha > 0.01 {
                fillEyeLoop(buildEyeLoop(scaleR: 1.24), color: ringColor, alpha: pupilAlpha)
                fillEyeLoop(buildEyeLoop(scaleR: 0.92), color: palette.pupil ?? CatPalette.colInk, alpha: pupilAlpha)
            }

            // Smooth closed/sleepy/happy eyelid arc ONLY when eye is closing or smiling!
            if closedAlpha > 0.02 {
                let arcPts = buildEyeLoop(scaleR: 1.0)
                ctx.saveGState()
                ctx.setAlpha(CGFloat(vis * closedAlpha))
                ctx.setStrokeColor(closedArcColor)
                strokeDecal(in: ctx, pts: arcPts, closed: true, width: CatRigSpec.eyeW * mix(1.05, 1.22, happyVal), minWidth: minW)
                ctx.restoreGState()
            }
            ctx.restoreGState()
        }

        // 2. Clean single pebble-oval button nose + optional WOOF!/happy pink tongue (ZERO wrinkles or mouth lines!)
        let muzzleDecal = makeSkullDecal(
            ws: ws, rig: rig,
            az: 0.0, el: -0.14,
            proportion: proportion,
            species: .frenchie,
            depthBias: 5.4
        )
        let muzzleVis = smooth(0.02, 0.22, muzzleDecal(0, 0).f)
        if muzzleVis > 0.02 {
            let s = pm.skull.0 / 38.6
            ctx.saveGState()
            ctx.setAlpha(CGFloat(muzzleVis))

            // 2a. Open mouth / happy pink tongue peeking cleanly from the bottom of the peanut muzzle cloud
            let barkOpen = clamp(pose.mouth.open, 0.0, 1.15)
            let happyPant = smooth(0.35, 0.85, happyVal) * 0.52
            let tongueShow = max(barkOpen, happyPant)
            if tongueShow > 0.05 {
                let segs = hi ? 28 : 18
                func fillMuzzlePoly(_ coords: [(Double, Double)], color: CGColor) {
                    let mapped = coords.map { muzzleDecal($0.0, $0.1) }.filter(\.ok)
                    guard mapped.count >= 3 else { return }
                    ctx.setFillColor(color)
                    ctx.beginPath()
                    for (i, pt) in mapped.enumerated() {
                        let cg = CGPoint(x: pt.u, y: pt.v)
                        if i == 0 { ctx.move(to: cg) } else { ctx.addLine(to: cg) }
                    }
                    ctx.closePath()
                    ctx.fillPath()
                }

                if barkOpen > 0.08 {
                    let bw = mix(3.4, 7.2, min(1.0, barkOpen).squareRoot()) * s
                    let bh = 8.4 * barkOpen * s
                    var cavity: [(Double, Double)] = []
                    for i in 0..<segs {
                        let ang = Double(i) / Double(segs) * tau
                        let su = sin(ang), cu = cos(ang)
                        cavity.append((cu * bw, (-7.4 - bh * 0.25) * s + su * (su > 0 ? bh * 0.35 : bh * 0.65)))
                    }
                    fillMuzzlePoly(cavity, color: palette.mouth)
                }

                let tw = mix(2.8, 4.8, min(1.0, tongueShow)) * s
                let th = mix(3.0, 6.2, min(1.0, tongueShow)) * s
                var tongue: [(Double, Double)] = []
                for i in 0..<segs {
                    let ang = Double(i) / Double(segs) * tau
                    let su = sin(ang), cu = cos(ang)
                    let widen = su < 0 ? 1.08 : 0.86
                    tongue.append((cu * tw * widen, (-8.0 - th * 0.35) * s + su * th * 0.55))
                }
                fillMuzzlePoly(tongue, color: CGColor(srgbRed: 0.955, green: 0.52, blue: 0.56, alpha: 1.0))
            }

            // 2b. Single clean plump pebble-oval button nose centered near top of peanut muzzle cloud
            let noseFill = CGColor(srgbRed: 0.20, green: 0.125, blue: 0.088, alpha: 1.0)
            let noseSegs = hi ? 28 : 20
            var nosePts: [DecalPoint] = []
            nosePts.reserveCapacity(noseSegs)
            let nRx = 5.8 * s
            let nRy = 3.8 * s
            let nCy = 4.8 * s
            for i in 0..<noseSegs {
                let ang = Double(i) / Double(noseSegs) * tau
                let ca = cos(ang), sa = sin(ang)
                let xW = sa > 0 ? 1.04 : 0.88
                let pt = muzzleDecal(ca * nRx * xW, nCy + sa * nRy)
                if pt.ok { nosePts.append(pt) }
            }
            if nosePts.count >= 4 {
                ctx.setFillColor(noseFill)
                ctx.beginPath()
                for (i, pt) in nosePts.enumerated() {
                    let cg = CGPoint(x: pt.u, y: pt.v)
                    if i == 0 { ctx.move(to: cg) } else { ctx.addLine(to: cg) }
                }
                ctx.closePath()
                ctx.fillPath()
            }
            ctx.restoreGState()
        }

        // 3. Forehead 8-spoke loading spinner
        let sinE = CatRigSpec.sinElev
        let cosE = CatRigSpec.cosElev
        let spinVis = clamp(pose.spinner.alpha, 0.0, 1.0) * smooth(-0.5, -0.15, rig.headAxisZ.y * sinE + rig.headAxisZ.z * cosE)
        if spinVis > 0.01 {
            let decal = makeSkullDecal(ws: ws, rig: rig, az: 0, el: CatRigSpec.spinEl, proportion: proportion, species: .frenchie, depthBias: 5.0)
            let spinR = CatRigSpec.spinR
            let halfSeg = (CatRigSpec.spokeL - CatRigSpec.spokeW) * 0.5
            let capR = CatRigSpec.spokeW * 0.5
            let phase = pose.spinner.phase - floor(pose.spinner.phase)

            for q in 0..<8 {
                let ang = Double(q) / 8.0 * tau
                let sa = sin(ang), ca = cos(ang)
                @inline(__always) func spokePt(_ o: Double, _ oa: Double) -> DecalPoint {
                    decal(-(sa * o) - ca * oa, ca * o - sa * oa)
                }
                let centerPt = spokePt(spinR, 0)
                let spokeVis = centerPt.ok ? smooth(0.16, 0.42, centerPt.f) : 0.0
                if spokeVis < 0.02 { continue }

                let k = (phase - Double(q) / 8.0) - floor(phase - Double(q) / 8.0)
                let shade = smooth(0.12, 0.98, k)
                let r = mix(palette.spinLight.0, palette.spinDark.0, shade) / 255.0
                let g = mix(palette.spinLight.1, palette.spinDark.1, shade) / 255.0
                let b = mix(palette.spinLight.2, palette.spinDark.2, shade) / 255.0
                ctx.setFillColor(CGColor(srgbRed: CGFloat(r), green: CGFloat(g), blue: CGFloat(b), alpha: CGFloat(spinVis * spokeVis)))
                ctx.beginPath()
                for o in 0..<14 {
                    let dir: Double = o < 7 ? 1.0 : -1.0
                    let capAng = Double(o % 7) / 6.0 * .pi - .pi * 0.5 + (dir < 0 ? .pi : 0.0)
                    let pt = spokePt(spinR + dir * halfSeg + cos(capAng) * capR, sin(capAng) * capR)
                    let cg = CGPoint(x: pt.u, y: pt.v)
                    if o == 0 { ctx.move(to: cg) } else { ctx.addLine(to: cg) }
                }
                ctx.closePath()
                ctx.fillPath()
            }
        }
    }

    private static func drawFace(
        in ctx: CGContext,
        ws: RigWorkspace,
        rig: SolvedCatRig,
        pose: CatPose,
        palette: CatPalette,
        customPatches: PatchMarkingSpec? = nil,
        proportion: CatProportion = .classic,
        effScale: Double,
        hi: Bool
    ) {
        let pm = CatRigSpec.ProportionMetrics.metrics(for: proportion)
        let eyes = pose.eyes
        let minW = 0.95 / effScale
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        let openVal = clamp(eyes.open, 0.0, 1.25)
        let happyVal = clamp(eyes.happy, 0.0, 1.0)
        let dizzyVal = clamp(eyes.dizzy, 0.0, 1.0)

        // 1. Eyes (left +1, right -1)
        for side in [1.0, -1.0] {
            let decal = makeSkullDecal(
                ws: ws, rig: rig,
                az: side * pm.eyeAz + clamp(eyes.lookX, -1, 1) * 0.09,
                el: pm.eyeEl + clamp(eyes.lookY, -1, 1) * 0.09,
                proportion: proportion
            )
            let vis = smooth(0.08, 0.26, decal(0, 0).f)
            if vis <= 0 { continue }

            ctx.saveGState()
            ctx.setAlpha(CGFloat(vis))

            let irisColor = (side < 0 ? (palette.rightEye ?? palette.eye) : palette.eye)

            if dizzyVal > 0.5 {
                ctx.setStrokeColor(palette.lid)
                let segs = hi ? 44 : 30
                let phase = eyes.phase * side
                let maxR = pm.eyeR + 0.5
                var pts: [DecalPoint] = []
                pts.reserveCapacity(segs + 1)
                for i in 0...segs {
                    let u = Double(i) / Double(segs)
                    let ang = u * tau * 2.15 + phase
                    let rad = maxR * (0.06 + 0.94 * u)
                    pts.append(decal(cos(ang) * rad * side, sin(ang) * rad))
                }
                strokeDecal(in: ctx, pts: pts, closed: false, width: CatRigSpec.eyeW * 0.92, minWidth: minW)
                ctx.restoreGState()
                continue
            }

            let radius = pm.eyeR * mix(1.0, 0.75, dizzyVal * 2.0)
            let segs = hi ? 40 : 26
            let p = min(openVal, 1.0)
            var topLift = p > 0.12 ? mix(0.3, 1.0, (p - 0.12) / 0.88) : mix(-0.5, 0.3, p / 0.12)
            var botDrop = mix(-0.5, -1.0, min(1.0, p / 0.3))
            let tilt = 0.16 * smooth(0.0, 0.3, p) * (1.0 - smooth(0.45, 0.95, p)) * (1.0 - happyVal) * side
            if openVal > 1.0 {
                topLift = openVal
                botDrop = -openVal
            }
            topLift = mix(topLift, 0.62, happyVal)
            botDrop = mix(botDrop, 0.62, happyVal)
            let yOff = mix(mix(1.2, 0.0, p), -2.0, happyVal)
            let xScale = mix(1.0, 1.04, max(happyVal, 1.0 - p))

            // Measure the actual geometric eye opening so pupil fill and iris->lid color transition
            // track the true closed state instead of dropping the pupil while the eye is still open!
            // Once aperture drops below ~0.28, the ±eyeW/2 strokes already overlap into a closed arc.
            let aperture = max(0.0, topLift - botDrop)
            let lidBlend = 1.0 - smooth(0.28, 0.58, aperture)
            let pupilAlpha = smooth(0.18, 0.42, aperture)

            var pts: [DecalPoint] = []
            pts.reserveCapacity(segs)
            for k in 0..<segs {
                let ang = Double(k) / Double(segs) * tau
                let sv = sin(ang)
                let cv = cos(ang)
                let lx = cv * radius * xScale
                let ly = yOff + radius * ((sv > 0 ? topLift * sv : -botDrop * sv) - (sv > 0 ? tilt * cv * sv : 0.0))
                pts.append(decal(lx, ly))
            }

            if let pupilColor = palette.pupil, pupilAlpha > 0.01 {
                let visible = pts.filter(\.ok)
                if visible.count >= 3 {
                    ctx.saveGState()
                    ctx.setAlpha(CGFloat(vis * pupilAlpha))
                    ctx.setFillColor(pupilColor)
                    ctx.beginPath()
                    for (i, pt) in visible.enumerated() {
                        let cg = CGPoint(x: pt.u, y: pt.v)
                        if i == 0 { ctx.move(to: cg) } else { ctx.addLine(to: cg) }
                    }
                    ctx.closePath()
                    ctx.fillPath()
                    ctx.restoreGState()
                }
            }
            ctx.setStrokeColor(Self.blendColor(irisColor, palette.lid, t: lidBlend))
            strokeDecal(in: ctx, pts: pts, closed: true, width: CatRigSpec.eyeW * mix(1.0, 1.12, happyVal), minWidth: minW)
            ctx.restoreGState()
        }

        // 1.5 Optional 3D geodesic Xianchan (衔蝉) mouth marking & dainty nose tip on the muzzle
        if let patches = customPatches, (patches.mouthPatchHex != nil || patches.noseHex != nil) {
            let mOpen = clamp(pose.mouth.open, 0.0, 1.15)
            let mouthFade = 1.0 - smooth(0.05, 0.30, mOpen)
            let decal = makeSkullDecal(ws: ws, rig: rig, az: 0, el: -0.22, proportion: proportion, depthBias: 0.7)
            let vis = smooth(0.06, 0.24, decal(0, 0).f)
            if vis > 0.01 {
                let s = max(0.5, min(1.6, patches.mouthPatchScale ?? 1.0))
                let segs = hi ? 24 : 16

                func fillDecalOval(cx: Double, cy: Double, rx: Double, ry: Double, angle: Double, color: CGColor, alpha: Double) {
                    guard alpha > 0.01 else { return }
                    let ca = cos(angle), sa = sin(angle)
                    var mapped: [DecalPoint] = []
                    mapped.reserveCapacity(segs)
                    for i in 0..<segs {
                        let ang = Double(i) / Double(segs) * tau
                        let lx = cos(ang) * rx
                        let ly = sin(ang) * ry
                        let pt = decal(cx + lx * ca - ly * sa, cy + lx * sa + ly * ca)
                        if pt.ok { mapped.append(pt) }
                    }
                    guard mapped.count >= 3 else { return }
                    ctx.saveGState()
                    ctx.setAlpha(CGFloat(vis * alpha))
                    ctx.setFillColor(color)
                    ctx.beginPath()
                    for (i, pt) in mapped.enumerated() {
                        let cg = CGPoint(x: pt.u, y: pt.v)
                        if i == 0 { ctx.move(to: cg) } else { ctx.addLine(to: cg) }
                    }
                    ctx.closePath()
                    ctx.fillPath()
                    ctx.restoreGState()
                }

                // Classic Chinese Xianchan (衔蝉) marking: twin organic whisker-pad spots flanking the upper lip
                // (cat's left pad slightly fuller, tapering cleanly toward the nose philtrum like holding a cicada)
                if let mouthHex = patches.mouthPatchHex, mouthFade > 0.01 {
                    let col = CustomCoatStore.parseHexColor(mouthHex, fallback: CatPalette.colInk)
                    fillDecalOval(cx: 3.35 * s, cy: -0.85 * s, rx: 3.15 * s, ry: 2.35 * s, angle: -0.28, color: col, alpha: mouthFade)
                    fillDecalOval(cx: -2.65 * s, cy: -0.65 * s, rx: 2.30 * s, ry: 1.85 * s, angle: 0.24, color: col, alpha: mouthFade)
                    fillDecalOval(cx: 0.15 * s, cy: 0.05 * s, rx: 1.15 * s, ry: 0.95 * s, angle: 0.0, color: col, alpha: mouthFade)
                }

                // Dainty rounded inverted-triangle cat nose right above the Xianchan cleft
                if let noseHex = patches.noseHex {
                    let noseCol = CustomCoatStore.parseHexColor(noseHex, fallback: CGColor(srgbRed: 0.82, green: 0.48, blue: 0.43, alpha: 1.0))
                    let noseFade = 1.0 - smooth(0.25, 0.65, mOpen)
                    if noseFade > 0.01 {
                        let triCoords: [(Double, Double)] = [
                            (-1.85 * s, 1.95 * s),
                            (0.0, 2.20 * s),
                            (1.85 * s, 1.95 * s),
                            (1.55 * s, 1.05 * s),
                            (0.0, 0.25 * s),
                            (-1.55 * s, 1.05 * s)
                        ]
                        let mapped = triCoords.map { decal($0.0, $0.1) }.filter(\.ok)
                        if mapped.count >= 3 {
                            ctx.saveGState()
                            ctx.setAlpha(CGFloat(vis * noseFade))
                            ctx.setFillColor(noseCol)
                            ctx.beginPath()
                            for (i, pt) in mapped.enumerated() {
                                let cg = CGPoint(x: pt.u, y: pt.v)
                                if i == 0 { ctx.move(to: cg) } else { ctx.addLine(to: cg) }
                            }
                            ctx.closePath()
                            ctx.fillPath()
                            ctx.restoreGState()
                        }
                    }
                }
            }
        }

        // 2. Open mouth with tongue & twin white fangs (`m > 0.03`)
        let m = clamp(pose.mouth.open, 0.0, 1.15)
        if m > 0.03 {
            let decal = makeSkullDecal(ws: ws, rig: rig, az: 0, el: -0.3, proportion: proportion, depthBias: 0.6)
            let vis = smooth(0.06, 0.24, decal(0, 0).f)
            if vis > 0 {
                let b = mix(2.8, 8.0, min(1.0, m).squareRoot())
                let depth = 12.5 * m
                let topY = 3.2
                let segs = hi ? 36 : 22

                func fillPoly(_ coords: [(Double, Double)], color: CGColor) {
                    let mapped = coords.map { decal($0.0, $0.1) }.filter(\.ok)
                    guard mapped.count >= 3 else { return }
                    ctx.setFillColor(color)
                    ctx.beginPath()
                    for (i, pt) in mapped.enumerated() {
                        let cg = CGPoint(x: pt.u, y: pt.v)
                        if i == 0 { ctx.move(to: cg) } else { ctx.addLine(to: cg) }
                    }
                    ctx.closePath()
                    ctx.fillPath()
                }

                ctx.saveGState()
                ctx.setAlpha(CGFloat(vis))

                var cavity: [(Double, Double)] = []
                var tongue: [(Double, Double)] = []
                cavity.reserveCapacity(segs)
                tongue.reserveCapacity(segs)
                for i in 0..<segs {
                    let u = Double(i) / Double(segs) * tau
                    let su = sin(u)
                    let cu = cos(u)
                    cavity.append((
                        cu * b * (su < 0 ? (1.0 - 0.1 * su * su) : 1.0),
                        topY - 1.6 * m + su * (su > 0 ? 2.2 * m : depth)
                    ))
                    tongue.append((
                        cu * b * 0.62,
                        topY - 1.6 * m - depth * 0.72 + su * depth * (su > 0 ? 0.26 : 0.2)
                    ))
                }

                fillPoly(cavity, color: palette.mouth)
                fillPoly(tongue, color: CGColor(srgbRed: 0.949, green: 0.529, blue: 0.549, alpha: 1.0)) // #F2878C
                if m > 0.35 {
                    let white = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
                    for side in [1.0, -1.0] {
                        fillPoly([
                            (side * b * 0.74, topY - 0.5 * m),
                            (side * b * 0.34, topY + 0.3 * m),
                            (side * b * 0.52, topY - 4.2 * m)
                        ], color: white)
                    }
                }
                ctx.restoreGState()
            }
        }

        // 3. Forehead 8-spoke loading spinner
        let sinE = CatRigSpec.sinElev
        let cosE = CatRigSpec.cosElev
        let spinVis = clamp(pose.spinner.alpha, 0.0, 1.0) * smooth(-0.5, -0.15, rig.headAxisZ.y * sinE + rig.headAxisZ.z * cosE)
        if spinVis > 0.01 {
            let decal = makeSkullDecal(ws: ws, rig: rig, az: 0, el: CatRigSpec.spinEl, depthBias: 5.0)
            let spinR = CatRigSpec.spinR
            let halfSeg = (CatRigSpec.spokeL - CatRigSpec.spokeW) * 0.5
            let capR = CatRigSpec.spokeW * 0.5
            let phase = pose.spinner.phase - floor(pose.spinner.phase)

            for q in 0..<8 {
                let ang = Double(q) / 8.0 * tau
                let sa = sin(ang), ca = cos(ang)
                @inline(__always) func spokePt(_ o: Double, _ oa: Double) -> DecalPoint {
                    decal(-(sa * o) - ca * oa, ca * o - sa * oa)
                }
                let centerPt = spokePt(spinR, 0)
                let spokeVis = centerPt.ok ? smooth(0.16, 0.42, centerPt.f) : 0.0
                if spokeVis < 0.02 { continue }

                let k = (phase - Double(q) / 8.0) - floor(phase - Double(q) / 8.0)
                let shade = smooth(0.12, 0.98, k)
                let r = mix(palette.spinLight.0, palette.spinDark.0, shade) / 255.0
                let g = mix(palette.spinLight.1, palette.spinDark.1, shade) / 255.0
                let b = mix(palette.spinLight.2, palette.spinDark.2, shade) / 255.0
                ctx.setFillColor(CGColor(srgbRed: CGFloat(r), green: CGFloat(g), blue: CGFloat(b), alpha: CGFloat(spinVis * spokeVis)))
                ctx.beginPath()
                for o in 0..<14 {
                    let dir: Double = o < 7 ? 1.0 : -1.0
                    let capAng = Double(o % 7) / 6.0 * .pi - .pi * 0.5 + (dir < 0 ? .pi : 0.0)
                    let pt = spokePt(spinR + dir * halfSeg + cos(capAng) * capR, sin(capAng) * capR)
                    let cg = CGPoint(x: pt.u, y: pt.v)
                    if o == 0 { ctx.move(to: cg) } else { ctx.addLine(to: cg) }
                }
                ctx.closePath()
                ctx.fillPath()
            }
        }
    }

    // MARK: - Comic & Atmospheric FX (`qV`, `yV`, `cV`, `AV`)

    private static let letterGlyphs: [Character: (width: Double, strokes: [[(Double, Double)]])] = [
        "M": (10.6, [[(0.2, 10.3), (0.9, 0.1), (4.7, 6.6), (8.5, -0.3), (9.5, 10.0)]]),
        "E": (6.6, [[(6.3, 0.2), (0.5, 0.0), (0.0, 9.8), (6.6, 10.1)], [(-0.3, 5.1), (5.3, 4.6)]]),
        "F": (6.4, [[(6.1, 0.2), (0.5, 0.0), (0.0, 10.0)], [(-0.2, 5.0), (5.0, 4.6)]]),
        "O": (9.4, [[(5.4, -0.2), (1.5, 0.9), (-0.1, 5.2), (1.8, 9.4), (5.2, 10.1), (8.8, 8.0), (9.3, 4.0), (7.3, 0.6), (4.0, 0.1)]]),
        "W": (12.0, [[(0.0, -0.2), (2.8, 10.1), (6.0, 2.6), (8.9, 9.8), (12.1, -0.6)]]),
        "!": (1.2, [[(0.9, -0.9), (0.4, 6.3)], [(0.1, 9.7), (0.4, 10.0)]])
    ]

    private static let letterJitter: [(Double, Double)] = [
        (-7, 0.7), (4, -0.8), (-3, 0.5), (6, -0.3), (9, -0.9)
    ]

    @inline(__always)
    private static func hashNoise(_ e: Double) -> Double {
        let r = sin(e * 127.1 + 3.7) * 43758.5453
        return (r - floor(r)) * 2.0 - 1.0
    }

    private static func drawTaperedInkLine(in ctx: CGContext, pts: [(Double, Double)], widthAt: (Double) -> Double) {
        let n = pts.count
        guard n >= 2 else { return }
        var sideA: [CGPoint] = []
        var sideB: [CGPoint] = []
        sideA.reserveCapacity(n)
        sideB.reserveCapacity(n)
        for i in 0..<n {
            let pPrev = pts[max(0, i - 1)]
            let pNext = pts[min(n - 1, i + 1)]
            let len = max(1e-6, hypot(pNext.0 - pPrev.0, pNext.1 - pPrev.1))
            let hw = widthAt(Double(i) / Double(n - 1)) * 0.5
            let nx = -(pNext.1 - pPrev.1) / len * hw
            let ny = (pNext.0 - pPrev.0) / len * hw
            sideA.append(CGPoint(x: pts[i].0 + nx, y: pts[i].1 + ny))
            sideB.append(CGPoint(x: pts[i].0 - nx, y: pts[i].1 - ny))
        }
        ctx.beginPath()
        for (i, pt) in sideA.enumerated() {
            if i == 0 { ctx.move(to: pt) } else { ctx.addLine(to: pt) }
        }
        for pt in sideB.reversed() {
            ctx.addLine(to: pt)
        }
        ctx.closePath()
        ctx.fillPath()

        for (pt, u) in [(pts[0], 0.0), (pts[n - 1], 1.0)] {
            let r = widthAt(u) * 0.5
            ctx.beginPath()
            ctx.addArc(center: CGPoint(x: pt.0, y: pt.1), radius: CGFloat(r), startAngle: 0, endAngle: CGFloat(tau), clockwise: false)
            ctx.fillPath()
        }
    }

    private static func drawStickerShape(
        in ctx: CGContext,
        buildPath: () -> Void,
        fillColor: CGColor?,
        strokeColor: CGColor?,
        strokeWidth: Double
    ) {
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)
        ctx.setStrokeColor(CatPalette.colSticker)
        ctx.setLineWidth(CGFloat((strokeColor != nil ? strokeWidth : 0.0) + 2.6))
        buildPath()
        ctx.strokePath()
        if let fill = fillColor {
            ctx.setFillColor(fill)
            buildPath()
            ctx.fillPath()
        }
        if let stroke = strokeColor {
            ctx.setStrokeColor(stroke)
            ctx.setLineWidth(CGFloat(strokeWidth))
            buildPath()
            ctx.strokePath()
        }
    }

    private static func drawMeowBubble(
        in ctx: CGContext,
        rig: SolvedCatRig,
        fx: CatFXState,
        species: PetSpecies = .cat,
        stickerTop: Double? = nil,
        viewBounds: (Double, Double, Double, Double)?
    ) {
        let loud = clamp(fx.loud, 0.0, 1.0)
        let meowVal = clamp(fx.meow, 0.0, 1.0)
        let baseWord = (species == .frenchie) ? "WOOF" : "MEOW"
        let word = loud > 0.5 ? "\(baseWord)!" : baseWord
        let spacing = 3.1
        let boilSeed = fx.boil * 31.0
        var scale = mix(0.72, 1.0, loud) * mix(0.35, 1.0, meowVal)
        if let top = stickerTop, let bounds = viewBounds {
            scale = min(scale, max(0.45, (top - bounds.1 - 5) / 30))
        }

        let chars = Array(word)
        var textWidth = -spacing
        for ch in chars {
            textWidth += (letterGlyphs[ch]?.width ?? 8.0) + spacing
        }
        let rx = (textWidth * 0.5 + 10.5) * scale
        let ry = 13.6 * scale
        let head2D = CatRigSolver.projectRigYDown(rig.head)
        let biasX = clamp(rig.headAxisZ.x / CatRigSpec.headScale * 1.5, -1.0, 1.0)
        var bx = head2D.x + biasX * 24.0
        var by = head2D.y - (species == .frenchie ? 66.5 : 53.5) - 4.0 * loud
        if let top = stickerTop { by = min(by, top - ry - 4) }
        if let vb = viewBounds {
            bx = clamp(bx, vb.0 + rx + 5.0, max(vb.0 + rx + 5.0, vb.2 - rx - 5.0))
            by = clamp(by, vb.1 + ry + 4.5, max(vb.1 + ry + 4.5, vb.3))
        }

        func wobblePt(_ cx: Double, _ cy: Double, _ k: Double, _ n: Double, _ ang: Double, _ seed: Double, _ amp: Double) -> (Double, Double) {
            let ca = cos(ang), sa = sin(ang)
            let w = 1.0 + amp * (sin(2.0 * ang + seed) * 0.5 + sin(3.0 * ang + seed * 1.7) * 0.35 + sin(5.0 * ang + seed * 2.3) * 0.18)
            let expP = k > 9.0 * scale ? 0.86 : 1.0
            let sx = (ca < 0 ? -1.0 : (ca > 0 ? 1.0 : 0.0)) * pow(abs(ca), expP)
            let sy = (sa < 0 ? -1.0 : (sa > 0 ? 1.0 : 0.0)) * pow(abs(sa), expP)
            return (cx + sx * k * w, cy + sy * n * w)
        }

        func drawBubbleOval(_ cx: Double, _ cy: Double, _ k: Double, _ n: Double, _ seed: Double, _ amp: Double, _ overlap: Double, _ inkW: Double) {
            let segs = k > 9.0 * scale ? 64 : 24
            let startA = -2.2
            ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
            ctx.beginPath()
            for i in 0..<segs {
                let pt = wobblePt(cx, cy, k, n, startA + Double(i) / Double(segs) * tau, seed, amp)
                if i == 0 { ctx.move(to: CGPoint(x: pt.0, y: pt.1)) } else { ctx.addLine(to: CGPoint(x: pt.0, y: pt.1)) }
            }
            ctx.closePath()
            if k < 9.0 * scale {
                ctx.saveGState()
                ctx.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
                ctx.setLineWidth(CGFloat(inkW + 3.0 * scale))
                ctx.drawPath(using: .fillStroke)
                ctx.restoreGState()
            } else {
                ctx.fillPath()
            }

            var outlinePts: [(Double, Double)] = []
            outlinePts.reserveCapacity(segs + 1)
            for i in 0...segs {
                let u = Double(i) / Double(segs)
                let pt = wobblePt(cx, cy, k, n, startA + u * (tau + overlap), seed, amp)
                let grow = 1.0 + amp * 1.5 * (smooth(0.8, 1.0, u) - smooth(0.86, 1.0, 1.0 - u) * 0.5)
                outlinePts.append((cx + (pt.0 - cx) * grow, cy + (pt.1 - cy) * grow))
            }
            ctx.setFillColor(CatPalette.colInk)
            drawTaperedInkLine(in: ctx, pts: outlinePts) { u in
                inkW * (0.8 + 0.3 * sin(u * 9.0 + seed) * sin(u * 4.0 + 1.0)) * (0.45 + 0.55 * smooth(0.0, 0.09, min(u, 1.0 - u)))
            }
        }

        ctx.saveGState()
        ctx.setAlpha(CGFloat(smooth(0.05, 0.4, meowVal)))
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)

        let qx = head2D.x + biasX * 5.0
        let mx = bx + clamp((qx - bx) * 0.55, -rx * 0.62, rx * 0.62)
        let ratio = (mx - bx) / max(1e-6, rx)
        let py = ry * max(0.0, 1.0 - ratio * ratio).squareRoot() + 1.2 * scale
        let jx = clamp(qx - mx, -8.0, 8.0) * scale

        drawBubbleOval(mx + jx * 0.35, by + py + 4.6 * scale, 3.9 * scale, 3.0 * scale, 1.3 + boilSeed, 0.1, 0.4, 1.7 * scale)
        drawBubbleOval(mx + jx, by + py + 11.2 * scale, 2.2 * scale, 1.8 * scale, 4.1 + boilSeed, 0.1, 0.4, 1.4 * scale)
        drawBubbleOval(bx, by, rx, ry, 0.6 + boilSeed * 0.4, 0.045, 0.3, 3.0 * scale)

        ctx.setStrokeColor(CatPalette.colInk)
        var cursorX = bx - textWidth * 0.5 * scale
        for (uIdx, ch) in chars.enumerated() {
            guard let glyph = letterGlyphs[ch] else { continue }
            let jit = letterJitter[uIdx % letterJitter.count]
            let rot = (jit.0 + 1.6 * hashNoise(Double(uIdx) + boilSeed)) * .pi / 180.0
            let cr = cos(rot), sr = sin(rot)
            for (sIdx, stroke) in glyph.strokes.enumerated() {
                var pts: [CGPoint] = []
                pts.reserveCapacity(stroke.count)
                for (dIdx, rawPt) in stroke.enumerated() {
                    let seed = Double(uIdx * 40 + sIdx * 9 + dIdx) + boilSeed
                    let lx = (rawPt.0 - glyph.width * 0.5 + hashNoise(seed) * 0.32) * scale
                    let ly = (rawPt.1 - 5.0 + hashNoise(seed + 0.5) * 0.32) * scale
                    pts.append(CGPoint(
                        x: cursorX + glyph.width * 0.5 * scale + lx * cr - ly * sr,
                        y: by + jit.1 * scale + lx * sr + ly * cr
                    ))
                }
                ctx.setLineWidth(CGFloat((2.45 + 0.35 * hashNoise(Double(uIdx * 3 + sIdx))) * scale))
                ctx.beginPath()
                ctx.move(to: pts[0])
                for r in 1..<pts.count {
                    let prev = pts[r - 1]
                    let curr = pts[r]
                    if ch == "O" {
                        if r + 1 < pts.count {
                            let nxt = pts[r + 1]
                            ctx.addQuadCurve(to: CGPoint(x: (curr.x + nxt.x) * 0.5, y: (curr.y + nxt.y) * 0.5), control: curr)
                        } else {
                            ctx.addLine(to: curr)
                        }
                    } else {
                        let bend = 0.045 * hashNoise(Double(uIdx * 7 + sIdx * 3 + r))
                        let ctrl = CGPoint(
                            x: (prev.x + curr.x) * 0.5 - (curr.y - prev.y) * CGFloat(bend),
                            y: (prev.y + curr.y) * 0.5 + (curr.x - prev.x) * CGFloat(bend)
                        )
                        ctx.addQuadCurve(to: curr, control: ctrl)
                    }
                }
                ctx.strokePath()
            }
            cursorX += (glyph.width + spacing) * scale
        }
        ctx.restoreGState()
    }

    private static func drawFX(
        in ctx: CGContext,
        rig: SolvedCatRig,
        pose: CatPose,
        layer: FXLayer,
        species: PetSpecies = .cat,
        stickerTop: Double? = nil,
        viewBounds: (Double, Double, Double, Double)?
    ) {
        let fx = pose.fx
        guard fx.zzz > 0.01 || fx.hearts > 0.01 || fx.stars > 0.01 ||
              fx.impactL > 0.01 || fx.impactR > 0.01 || fx.purr > 0.01 || fx.meow > 0.01 else {
            return
        }
        let gPhase = fx.phase - floor(fx.phase)
        let isFront = layer == .front
        let isBack = layer == .back
        let head2D = CatRigSolver.projectRigYDown(rig.head)

        ctx.saveGState()
        defer { ctx.restoreGState() }

        // 1. Orbiting 3D dizzy stars (depth-split across back & front layers!)
        if fx.stars > 0.01 {
            let orbitR = 24.0 * (0.7 + 0.3 * fx.stars)
            let starY = rig.head.y + 40.0
            var stars: [Vec3] = []
            stars.reserveCapacity(5)
            for i in 0..<5 {
                let ang = (Double(i) / 5.0 + gPhase) * tau
                stars.append(Vec3(rig.head.x + cos(ang) * orbitR, starY + 1.5 * sin(ang * 2.0), rig.head.z + sin(ang) * orbitR))
            }
            stars.sort { $0.z < $1.z }
            for st in stars {
                let behindHead = st.z < rig.head.z
                if behindHead ? !isBack : !isFront { continue }
                let pt = CatRigSolver.projectRigYDown(st)
                let rad = 4.1 * (0.85 + 0.15 * (st.z - rig.head.z) / orbitR) * mix(0.4, 1.0, fx.stars)
                ctx.saveGState()
                ctx.setAlpha(CGFloat(clamp(fx.stars * 1.5, 0, 1)))
                drawStickerShape(in: ctx, buildPath: {
                    ctx.beginPath()
                    for d in 0..<10 {
                        let ang = -.pi * 0.5 + Double(d) * .pi / 5.0
                        let r = (d & 1) != 0 ? rad * 0.52 : rad
                        let cg = CGPoint(x: pt.x + cos(ang) * r, y: pt.y + sin(ang) * r)
                        if d == 0 { ctx.move(to: cg) } else { ctx.addLine(to: cg) }
                    }
                    ctx.closePath()
                }, fillColor: CatPalette.colAmber, strokeColor: nil, strokeWidth: 0)
                ctx.restoreGState()
            }
        }

        // 2. Sleep Zzz (front layer)
        if isFront && fx.zzz > 0.01 {
            let zStroke = CGColor(srgbRed: 0.227, green: 0.227, blue: 0.227, alpha: 1.0) // #3a3a3a
            for b in 0..<3 {
                let u = (gPhase + Double(b) / 3.0).truncatingRemainder(dividingBy: 1.0)
                let alpha = smooth(0.0, 0.18, u) * (1.0 - smooth(0.72, 1.0, u)) * fx.zzz
                if alpha < 0.02 { continue }
                let sz = mix(2.4, 5.4, u)
                let px = head2D.x + 17.0 + u * 17.0 + sin(u * 7.0) * 2.2
                let py = min(head2D.y - 20.0, stickerTop ?? .infinity) - u * 30.0
                let rot = -0.14 + 0.1 * sin(u * 6.0)
                ctx.saveGState()
                ctx.setAlpha(CGFloat(alpha))
                ctx.translateBy(x: CGFloat(px), y: CGFloat(py))
                ctx.rotate(by: CGFloat(rot))
                drawStickerShape(in: ctx, buildPath: {
                    ctx.beginPath()
                    ctx.move(to: CGPoint(x: -sz * 0.8, y: -sz))
                    ctx.addLine(to: CGPoint(x: sz * 0.8, y: -sz))
                    ctx.addLine(to: CGPoint(x: -sz * 0.8, y: sz))
                    ctx.addLine(to: CGPoint(x: sz * 0.8, y: sz))
                }, fillColor: nil, strokeColor: zStroke, strokeWidth: mix(1.5, 2.2, u))
                ctx.restoreGState()
            }
        }

        // 3. Rising golden hearts (front layer)
        if isFront && fx.hearts > 0.01 {
            for b in 0..<3 {
                let u = (gPhase + Double(b) / 3.0).truncatingRemainder(dividingBy: 1.0)
                let alpha = smooth(0.0, 0.15, u) * (1.0 - smooth(0.7, 1.0, u)) * fx.hearts
                if alpha < 0.02 { continue }
                let side: Double = b == 1 ? -1.0 : 1.0
                let sz = mix(2.6, 4.8, smooth(0.0, 0.5, u))
                let px = head2D.x + side * (22.0 + 9.0 * u + 2.5 * sin(u * 9.0 + Double(b)))
                let py = head2D.y - 14.0 - u * 32.0
                let rot = 0.16 * sin(u * 8.0 + Double(b))
                ctx.saveGState()
                ctx.setAlpha(CGFloat(alpha))
                ctx.translateBy(x: CGFloat(px), y: CGFloat(py))
                ctx.rotate(by: CGFloat(rot))
                ctx.scaleBy(x: CGFloat(sz), y: CGFloat(sz))
                let heartPath = CGMutablePath()
                heartPath.move(to: CGPoint(x: 0, y: 1))
                heartPath.addCurve(to: CGPoint(x: -0.5, y: -1.05), control1: CGPoint(x: -1.5, y: -0.05), control2: CGPoint(x: -1.15, y: -1.15))
                heartPath.addCurve(to: CGPoint(x: 0, y: -0.5), control1: CGPoint(x: -0.2, y: -1.0), control2: CGPoint(x: 0, y: -0.75))
                heartPath.addCurve(to: CGPoint(x: 0.5, y: -1.05), control1: CGPoint(x: 0, y: -0.75), control2: CGPoint(x: 0.2, y: -1.0))
                heartPath.addCurve(to: CGPoint(x: 0, y: 1), control1: CGPoint(x: 1.15, y: -1.15), control2: CGPoint(x: 1.5, y: -0.05))
                heartPath.closeSubpath()

                ctx.setLineJoin(.round)
                ctx.setStrokeColor(CatPalette.colSticker)
                ctx.setLineWidth(CGFloat(2.6 / sz))
                ctx.addPath(heartPath)
                ctx.strokePath()
                ctx.setFillColor(CatPalette.colAmber)
                ctx.addPath(heartPath)
                ctx.fillPath()
                ctx.restoreGState()
            }
        }

        // 4. Hand-drawn MEOW! / WOOF! speech bubble (front layer)
        if isFront && fx.meow > 0.01 {
            drawMeowBubble(in: ctx, rig: rig, fx: fx, species: species, stickerTop: stickerTop, viewBounds: viewBounds)
        }

        // 5. Flanking purr vibration arcs (back layer)
        if isBack && fx.purr > 0.01 {
            let body2D = CatRigSolver.projectRigYDown(rig.chest.lerped(to: rig.head, t: 0.15))
            let leftEdge = min(rig.pelvis.x - 17.0, min(rig.chest.x - 18.0, head2D.x - 24.0))
            let rightEdge = max(rig.pelvis.x + 17.0, max(rig.chest.x + 18.0, head2D.x + 24.0))
            ctx.setLineCap(.round)
            let span = 0.3
            for side in [-1.0, 1.0] {
                for j in 0..<3 {
                    let u = (gPhase * 2.0 + Double(j) / 3.0).truncatingRemainder(dividingBy: 1.0)
                    let rad = 29.0 + u * 11.0
                    let alpha = smooth(0.0, 0.25, u) * (1.0 - smooth(0.55, 1.0, u)) * fx.purr
                    if alpha < 0.02 { continue }
                    ctx.saveGState()
                    ctx.setAlpha(CGFloat(alpha))
                    ctx.setStrokeColor(CatPalette.colGrey)
                    ctx.setLineWidth(1.5)
                    ctx.beginPath()
                    ctx.addArc(
                        center: CGPoint(x: side > 0 ? rightEdge - 24.0 : leftEdge + 24.0, y: body2D.y),
                        radius: CGFloat(rad),
                        startAngle: CGFloat(side > 0 ? -span : .pi - span),
                        endAngle: CGFloat(side > 0 ? span : .pi + span),
                        clockwise: false
                    )
                    ctx.strokePath()
                    ctx.restoreGState()
                }
            }
        }

        // 6. Radial paw-strike impact lines (layer chosen by facing Z)
        let fwdW = rig.frame.dir(Vec3(0, 0, 1))
        let impL = fx.impactL
        let impR = fx.impactR
        let both = impL > 0.01 && impR > 0.01
        if fwdW.z > 0.1 ? isFront : isBack {
            let strikes: [(Double, Vec3)] = both
                ? [(max(impL, impR), rig.legFL.foot.lerped(to: rig.legFR.foot, t: 0.5))]
                : [(impL, rig.legFL.foot), (impR, rig.legFR.foot)]
            let sinE = CatRigSpec.sinElev
            let cosE = CatRigSpec.cosElev
            let coreInk = CGColor(srgbRed: 0.169, green: 0.169, blue: 0.169, alpha: 1.0) // #2b2b2b

            for (strength, foot) in strikes where strength >= 0.01 {
                let rootY = pose.root.y
                let innerR = (both ? 17.0 : 11.0) + (1.0 - strength) * 7.0
                let rayLen = (3.0 + 5.0 * strength) * (both ? 1.15 : 1.0)
                let baseAng = atan2(fwdW.x, fwdW.z)

                ctx.saveGState()
                ctx.setAlpha(CGFloat(clamp(strength * 1.8, 0.0, 1.0)))
                ctx.setLineCap(.round)
                for pass in 0...1 {
                    ctx.beginPath()
                    for d in -2...2 {
                        let ang = baseAng + Double(d) * 0.62
                        let lenScale = (d & 1) != 0 ? 0.6 : 1.0
                        let sa = sin(ang), ca = cos(ang)
                        let r1 = innerR + rayLen * lenScale
                        ctx.move(to: CGPoint(x: foot.x + sa * innerR, y: (foot.z + ca * innerR) * sinE - rootY * cosE))
                        ctx.addLine(to: CGPoint(x: foot.x + sa * r1, y: (foot.z + ca * r1) * sinE - rootY * cosE))
                    }
                    ctx.setStrokeColor(pass == 1 ? coreInk : CatPalette.colSticker)
                    ctx.setLineWidth(pass == 1 ? 2.0 : 4.4)
                    ctx.strokePath()
                }
                ctx.restoreGState()
            }
        }
    }

    // MARK: - 5-Color Skeleton Debug Overlay (`xV`)

    private static func drawBones(in ctx: CGContext, rig: SolvedCatRig, scale: Double) {
        let invScale = 1.0 / max(0.25, scale)
        ctx.saveGState()
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        let cyan = CGColor(srgbRed: 0.200, green: 0.710, blue: 0.898, alpha: 1.0)     // #33b5e5
        let pink = CGColor(srgbRed: 1.000, green: 0.365, blue: 0.451, alpha: 1.0)     // #ff5d73
        let violet = CGColor(srgbRed: 0.690, green: 0.486, blue: 1.000, alpha: 1.0)   // #b07cff
        let mint = CGColor(srgbRed: 0.373, green: 0.827, blue: 0.553, alpha: 1.0)     // #5fd38d
        let amber = CatPalette.colAmber                                                // #EAB73C
        let white = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)

        func chain(_ pts: [Vec3], color: CGColor) {
            ctx.setStrokeColor(color)
            ctx.setLineWidth(CGFloat(max(1.1, 1.4 * invScale)))
            ctx.beginPath()
            for (i, v) in pts.enumerated() {
                let p = CatRigSolver.projectRigYDown(v)
                if i == 0 { ctx.move(to: CGPoint(x: p.x, y: p.y)) } else { ctx.addLine(to: CGPoint(x: p.x, y: p.y)) }
            }
            ctx.strokePath()

            let r = CGFloat(max(1.15, 1.5 * invScale))
            ctx.setFillColor(white)
            ctx.setLineWidth(CGFloat(max(0.5, 0.7 * invScale)))
            for v in pts {
                let p = CatRigSolver.projectRigYDown(v)
                ctx.beginPath()
                ctx.addArc(center: CGPoint(x: p.x, y: p.y), radius: r, startAngle: 0, endAngle: CGFloat(tau), clockwise: false)
                ctx.drawPath(using: .fillStroke)
            }
        }

        chain([rig.chest, rig.legFL.hip, rig.legFL.knee, rig.legFL.paw, rig.legFL.toe], color: cyan)
        chain([rig.pelvis, rig.legBL.hip, rig.legBL.knee, rig.legBL.paw, rig.legBL.toe], color: cyan)
        chain([rig.chest, rig.legFR.hip, rig.legFR.knee, rig.legFR.paw, rig.legFR.toe], color: pink)
        chain([rig.pelvis, rig.legBR.hip, rig.legBR.knee, rig.legBR.paw, rig.legBR.toe], color: pink)
        chain([rig.pelvis] + rig.tail, color: violet)
        chain([rig.head, rig.earL.base, rig.earL.tip], color: mint)
        chain([rig.head, rig.earR.base, rig.earR.tip], color: mint)
        chain([rig.pelvis, rig.spine, rig.chest, rig.neck, rig.head], color: amber)
        ctx.restoreGState()
    }
}

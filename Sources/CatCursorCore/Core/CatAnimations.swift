import Foundation

/// Procedural 3D animation clip evaluator ported 1:1 from cat-cursor-xi.vercel.app (`clips.js`).
public enum CatAnimations {
    private static let deg: Double = .pi / 180.0
    private static let tau: Double = .pi * 2.0
    private static let defaultPreviewYaw: Double = -45.0 * (.pi / 180.0)

    /// Evaluates a `CatPose` for any clip at normalized phase `progress` (`0.0 ... 1.0`).
    /// - Parameters:
    ///   - clip: The animation clip to evaluate.
    ///   - progress: Normalized progress `0...1` (wrapped for looping clips, clamped for one-shots).
    ///   - yaw: Current facing yaw in radians (used by `leftPaw`, `rightPaw`, `bothPaws` for silhouette-aware windups).
    ///   - ambientTime: Optional clock (unused by deterministic clips; kept for call-site compatibility).
    public static func evaluate(
        clip: CatClip,
        progress: Double,
        yaw: Double = -45.0 * (.pi / 180.0),
        ambientTime: Double = 0
    ) -> CatPose {
        let t: Double
        if clip.loops {
            t = frac(progress)
        } else {
            t = clamp(progress, 0.0, 1.0)
        }

        switch clip {
        case .idle:
            return evalIdle(t)
        case .walk:
            return evalWalk(t)
        case .run:
            return evalRun(t)
        case .sit:
            var seated = evalSit(t)
            seated.seatedWeight = 1
            return seated
        case .loaf:
            return evalLoaf(t)
        case .loading:
            return evalLoading(t)
        case .lieDown:
            return evalLieDown(t)
        case .sleep:
            return evalSleep(t)
        case .wakeUp:
            return evalWake(t)
        case .leftPaw:
            return evalPawLeft(t, yaw: yaw)
        case .rightPaw:
            return evalPawRight(t, yaw: yaw)
        case .bothPaws:
            return evalPawBoth(t, yaw: yaw)
        case .drag:
            return evalDrag(t)
        case .spinAndFall:
            return evalSpinFall(t)
        case .purrAndTurn:
            return evalPurr360(t)
        case .stretch:
            return evalStretch(t)
        case .meow:
            return evalMeow(t)
        case .roll:
            return evalRollCycle(t)
        case .wash:
            return evalWash(t, yaw: yaw)
        case .lick:
            return evalLick(t, yaw: yaw)
        case .brake:
            var p = evalIdle(t * 0.13)
            let skid = sin(.pi * pow(t, 0.62))
            p.root.z += 9 * skid
            p.root.squash -= 0.14 * skid
            p.pelvis.y -= 7 * skid
            p.chest.z -= 5 * skid
            p.head.pitch -= 0.26 * skid
            p.legFL.z += 12 * skid
            p.legFR.z += 12 * skid
            p.tail.lift += 0.55 * sinTau(t) * (1 - t)
            p.earL.splay += 0.65 * skid
            p.earR.splay += 0.65 * skid
            return p
        case .peek:
            var p = evalIdle(t * 0.4)
            let lean = win(t, 0, 1, 0.32)
            p.chest.z += 6 * lean
            p.head.z += 13 * lean
            p.head.y += 4 * lean
            p.head.roll += 0.32 * lean * sinTau(t)
            p.head.yaw += 0.33 * lean * sinTau(t - 0.24)
            p.tail.curlSide += 0.65 * lean
            return p
        }
    }

    /// Interpolates smoothly between two poses (`CatPose.lerp`).
    public static func blend(_ a: CatPose, _ b: CatPose, weight rawW: Double) -> CatPose {
        let w = clamp(rawW, 0.0, 1.0)
        if w <= 0.0005 { return a }
        if w >= 0.9995 { return b }
        return CatPose.lerp(a, b, t: w)
    }

    // MARK: - Math Helpers (Exact `clips.js` primitives)

    @inline(__always)
    private static func sinTau(_ q: Double) -> Double { sin(q * tau) }

    @inline(__always)
    private static func cosTau(_ q: Double) -> Double { cos(q * tau) }

    @inline(__always)
    private static func clamp(_ q: Double, _ lo: Double = 0.0, _ hi: Double = 1.0) -> Double {
        q < lo ? lo : (q > hi ? hi : q)
    }

    @inline(__always)
    private static func mix(_ a: Double, _ b: Double, _ t: Double) -> Double {
        a + (b - a) * t
    }

    @inline(__always)
    private static func ss(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
        let u = clamp((x - e0) / (e1 - e0), 0.0, 1.0)
        return u * u * (3.0 - 2.0 * u)
    }

    @inline(__always)
    private static func frac(_ q: Double) -> Double {
        q - floor(q)
    }

    @inline(__always)
    private static func bump(_ q: Double, _ center: Double, _ halfW: Double) -> Double {
        let a = abs(q - center) / halfW
        return a >= 1.0 ? 0.0 : (1.0 + cos(a * .pi)) * 0.5
    }

    @inline(__always)
    private static func win(_ q: Double, _ start: Double, _ end: Double, _ ramp: Double) -> Double {
        ss(start, start + ramp, q) * (1.0 - ss(end - ramp, end, q))
    }

    private static func over(_ base: CatPose, _ mutate: (inout CatPose) -> Void) -> CatPose {
        var copy = base
        mutate(&copy)
        return copy
    }

    // MARK: - Monotone Cubic Hermite Keyframe Sequencer (`Iq` in `clips.js`)

    private enum PosePart: Int, CaseIterable {
        case root = 0, pelvis, chest, head, earL, earR
        case legFL, legFR, legBL, legBR
        case tail, eyes, mouth, spinner, shadow, fx
    }

    /// Flat 70-channel serialization of `CatPose` preserving exact part groupings for follow-through lag.
    private static func packPose(_ p: CatPose) -> [Double] {
        [
            p.root.x, p.root.y, p.root.z, p.root.yaw, p.root.pitch, p.root.roll, p.root.pivotY, p.root.squash,
            p.pelvis.x, p.pelvis.y, p.pelvis.z, p.pelvis.roll,
            p.chest.x, p.chest.y, p.chest.z, p.chest.roll,
            p.head.x, p.head.y, p.head.z, p.head.yaw, p.head.pitch, p.head.roll,
            p.earL.pitch, p.earL.splay,
            p.earR.pitch, p.earR.splay,
            p.legFL.x, p.legFL.y, p.legFL.z, p.legFL.curl,
            p.legFR.x, p.legFR.y, p.legFR.z, p.legFR.curl,
            p.legBL.x, p.legBL.y, p.legBL.z, p.legBL.curl,
            p.legBR.x, p.legBR.y, p.legBR.z, p.legBR.curl,
            p.tail.lift, p.tail.side, p.tail.curlUp, p.tail.curlSide, p.tail.wave, p.tail.phase, p.tail.ground,
            p.eyes.open, p.eyes.lookX, p.eyes.lookY, p.eyes.happy, p.eyes.dizzy, p.eyes.phase,
            p.mouth.open,
            p.spinner.alpha, p.spinner.phase,
            p.shadow.alpha, p.shadow.scale,
            p.fx.zzz, p.fx.hearts, p.fx.stars, p.fx.impactL, p.fx.impactR, p.fx.purr, p.fx.meow, p.fx.loud, p.fx.boil, p.fx.phase
        ]
    }

    private static func unpackPose(_ v: [Double]) -> CatPose {
        CatPose(
            root: .init(x: v[0], y: v[1], z: v[2], yaw: v[3], pitch: v[4], roll: v[5], pivotY: v[6], squash: v[7]),
            pelvis: .init(x: v[8], y: v[9], z: v[10], roll: v[11]),
            chest: .init(x: v[12], y: v[13], z: v[14], roll: v[15]),
            head: .init(x: v[16], y: v[17], z: v[18], yaw: v[19], pitch: v[20], roll: v[21]),
            earL: .init(pitch: v[22], splay: v[23]),
            earR: .init(pitch: v[24], splay: v[25]),
            legFL: .init(x: v[26], y: v[27], z: v[28], curl: v[29]),
            legFR: .init(x: v[30], y: v[31], z: v[32], curl: v[33]),
            legBL: .init(x: v[34], y: v[35], z: v[36], curl: v[37]),
            legBR: .init(x: v[38], y: v[39], z: v[40], curl: v[41]),
            tail: .init(lift: v[42], side: v[43], curlUp: v[44], curlSide: v[45], wave: v[46], phase: v[47], ground: v[48]),
            eyes: .init(open: v[49], lookX: v[50], lookY: v[51], happy: v[52], dizzy: v[53], phase: v[54]),
            mouth: .init(open: v[55]),
            spinner: .init(alpha: v[56], phase: v[57]),
            shadow: .init(alpha: v[58], scale: v[59]),
            fx: CatFXState(
                zzz: v[60], hearts: v[61], stars: v[62],
                impactL: v[63], impactR: v[64], purr: v[65],
                meow: v[66], loud: v[67], boil: v[68], phase: v[69]
            )
        )
    }

    private struct Keyframe {
        let t: Double
        let pose: CatPose
        let isHit: Bool
        init(_ t: Double, _ pose: CatPose, hit: Bool = false) {
            self.t = t
            self.pose = pose
            self.isHit = hit
        }
    }

    private struct HermiteSequence: Sendable {
        let times: [Double]
        // Per channel: values, incoming tangents (mi), outgoing tangents (mo)
        let values: [[Double]]
        let mi: [[Double]]
        let mo: [[Double]]
        let partLag: [Double] // indexed by PosePart.rawValue

        init(_ keys: [Keyframe], lag: [PosePart: Double] = [:]) {
            let n = keys.count
            let ts = keys.map(\.t)
            let packed = keys.map { CatAnimations.packPose($0.pose) }
            let chCount = packed[0].count

            var vals = [[Double]](repeating: [Double](repeating: 0, count: n), count: chCount)
            var inT = [[Double]](repeating: [Double](repeating: 0, count: n), count: chCount)
            var outT = [[Double]](repeating: [Double](repeating: 0, count: n), count: chCount)

            for ch in 0..<chCount {
                var z = [Double](repeating: 0, count: n)
                for k in 0..<n { z[k] = packed[k][ch] }
                vals[ch] = z

                var slopes = [Double](repeating: 0, count: n - 1)
                for k in 0..<(n - 1) {
                    slopes[k] = (z[k + 1] - z[k]) / (ts[k + 1] - ts[k])
                }
                for k in 1..<(n - 1) {
                    if keys[k].isHit {
                        inT[ch][k] = 2.0 * slopes[k - 1]
                        outT[ch][k] = 0.0
                        continue
                    }
                    if slopes[k - 1] * slopes[k] > 0 {
                        let d0 = ts[k] - ts[k - 1]
                        let d1 = ts[k + 1] - ts[k]
                        let w0 = 2.0 * d1 + d0
                        let w1 = d1 + 2.0 * d0
                        let m = (w0 + w1) / (w0 / slopes[k - 1] + w1 / slopes[k])
                        inT[ch][k] = m
                        outT[ch][k] = m
                    }
                }
            }

            var lags = [Double](repeating: 0, count: PosePart.allCases.count)
            for (part, l) in lag {
                lags[part.rawValue] = l
            }

            self.times = ts
            self.values = vals
            self.mi = inT
            self.mo = outT
            self.partLag = lags
        }

        func evaluate(_ j: Double) -> CatPose {
            let n = times.count
            let chCount = values.count
            var out = [Double](repeating: 0, count: chCount)

            // Precompute lagged time per part
            var partTime = [Double](repeating: j, count: PosePart.allCases.count)
            for p in 0..<partTime.count {
                let lag = partLag[p]
                if lag > 0 {
                    partTime[p] = CatAnimations.clamp(
                        j - lag * CatAnimations.ss(0, 3.0 * lag, j) * (1.0 - CatAnimations.ss(1.0 - 3.0 * lag, 1.0, j)),
                        0.0,
                        1.0
                    )
                }
            }

            for ch in 0..<chCount {
                let tEval = partTime[CatAnimations.channelPartFull[ch].rawValue]
                var seg = 0
                while seg < n - 2 && tEval >= times[seg + 1] {
                    seg += 1
                }
                let dt = times[seg + 1] - times[seg]
                let u = CatAnimations.clamp((tEval - times[seg]) / dt, 0.0, 1.0)
                let u2 = u * u
                let u3 = u2 * u
                let v = values[ch]
                let mOut = mo[ch]
                let mIn = mi[ch]
                out[ch] = (2.0 * u3 - 3.0 * u2 + 1.0) * v[seg]
                    + (u3 - 2.0 * u2 + u) * dt * mOut[seg]
                    + (3.0 * u2 - 2.0 * u3) * v[seg + 1]
                    + (u3 - u2) * dt * mIn[seg + 1]
            }
            return CatAnimations.unpackPose(out)
        }
    }

    // 70 channels total (matches packPose/unpackPose exact indices 0...69)
    private static let channelPartFull: [PosePart] = [
        .root, .root, .root, .root, .root, .root, .root, .root,
        .pelvis, .pelvis, .pelvis, .pelvis,
        .chest, .chest, .chest, .chest,
        .head, .head, .head, .head, .head, .head,
        .earL, .earL, .earR, .earR,
        .legFL, .legFL, .legFL, .legFL,
        .legFR, .legFR, .legFR, .legFR,
        .legBL, .legBL, .legBL, .legBL,
        .legBR, .legBR, .legBR, .legBR,
        .tail, .tail, .tail, .tail, .tail, .tail, .tail,
        .eyes, .eyes, .eyes, .eyes, .eyes, .eyes,
        .mouth,
        .spinner, .spinner,
        .shadow, .shadow,
        .fx, .fx, .fx, .fx, .fx, .fx, .fx, .fx, .fx, .fx
    ]

    // MARK: - Canonical Stances (`QV`, `mq`, `Jq`, `Bq`, `pA`, `EV` in `clips.js`)

    private static func standBase(_ mutate: ((inout CatPose) -> Void)? = nil) -> CatPose {
        var p = CatPose.rest()
        p.pelvis.y = 28
        p.pelvis.z = -16.5
        p.chest.y = 29.5
        p.chest.z = 14
        p.head.y = 53
        p.head.z = 23
        mutate?(&p)
        return p
    }

    private static let idleBase: CatPose = standBase { p in
        p.tail.lift = 50.0 * deg
        p.tail.curlUp = 55.0 * deg
        p.tail.side = 0
        p.tail.curlSide = 0
    }

    private static let idleZero: CatPose = evalIdle(0)

    private static let sitBase: CatPose = {
        var p = CatPose.rest()
        p.pelvis.y = 14
        p.pelvis.z = -6
        p.chest.y = 33
        p.chest.z = 3.5
        p.head = .init(x: 0, y: 62.5, z: 12, yaw: 0.47, pitch: -0.04, roll: 0.15)
        p.legFL = .init(x: 7.5, y: 0, z: 18, curl: 0)
        p.legFR = .init(x: -7.5, y: 0, z: 18, curl: 0)
        p.legBL = .init(x: 16, y: 0, z: 8, curl: 0)
        p.legBR = .init(x: -16, y: 0, z: 8, curl: 0)
        p.tail.lift = 0
        p.tail.side = 2.35
        p.tail.curlUp = 0
        p.tail.curlSide = -2.1
        return p
    }()

    private static let loafBase: CatPose = {
        var p = CatPose.rest()
        // Iconic cozy Cat Loaf (农民揣 / 揣手手): low warm torso melted into a soft cat-bread bun,
        // BOTH front paws tucked neatly inward underneath the fluffy chest, upright alert-cozy head,
        // and tail curled snugly around the side!
        p.pelvis = .init(x: 0.4, y: 12.2, z: -13.5, roll: 0)
        p.chest = .init(x: -0.2, y: 15.8, z: 7.5, roll: 0)
        p.head = .init(x: 0.5, y: 36.2, z: 16.5, yaw: 24.0 * deg, pitch: 2.0 * deg, roll: 6.5 * deg)
        p.earL = .init(pitch: 2.0 * deg, splay: 3.0 * deg)
        p.earR = .init(pitch: 2.0 * deg, splay: 3.0 * deg)
        // Both front paws folded snugly inward right underneath the chest!
        p.legFL = .init(x: 5.5, y: 0, z: 12.0, curl: 1.0)
        p.legFR = .init(x: -5.5, y: 0, z: 12.0, curl: 1.0)
        // Hind legs tucked tight beside the haunches
        p.legBL = .init(x: 13.5, y: 0, z: -4.0, curl: 0.85)
        p.legBR = .init(x: -13.5, y: 0, z: -4.0, curl: 0.85)
        // Tail wrapped cleanly around the side on the floor
        p.tail.lift = -6.0 * deg
        p.tail.side = 104.0 * deg
        p.tail.curlUp = 0
        p.tail.curlSide = 96.0 * deg
        p.shadow.scale = 1.06
        return p
    }()

    private static let sleepBase: CatPose = {
        var p = CatPose.rest()
        p.pelvis = .init(x: 6, y: 12, z: -15, roll: 0)
        p.chest = .init(x: -2, y: 12, z: 5, roll: 0)
        p.head = .init(x: 4, y: 14, z: 22, yaw: 52.0 * deg, pitch: 10.0 * deg, roll: 14.0 * deg)
        p.earL = .init(pitch: 8.0 * deg, splay: 6.0 * deg)
        p.earR = .init(pitch: 8.0 * deg, splay: 4.0 * deg)
        p.legFL = .init(x: 13, y: 0, z: 9, curl: 1)
        p.legFR = .init(x: -4, y: 0, z: 16, curl: 1)
        p.legBL = .init(x: 17, y: 0, z: 1, curl: 0.6)
        p.legBR = .init(x: -9, y: 0, z: -10, curl: 0.6)
        p.tail.lift = -10.0 * deg
        p.tail.side = 84.0 * deg
        p.tail.curlUp = 0
        p.tail.curlSide = 140.0 * deg
        p.eyes.open = 0
        p.shadow.scale = 1.05
        return p
    }()

    private static let sleepZero: CatPose = evalSleep(0)

    // MARK: - 1. Idle (`wV`)

    private static func evalIdle(_ q: Double) -> CatPose {
        var v = idleBase
        let c = 0.5 - 0.5 * cosTau(2.0 * q)
        v.chest.y += 0.9 * c
        v.pelvis.y += 0.5 * c
        v.head.y += 1.4 * (0.5 - 0.5 * cosTau(2.0 * q - 0.08))
        v.head.x += 0.9 * sinTau(q)
        v.head.yaw += 6.0 * deg * bump(q, 0.62, 0.2)
        v.head.roll += 4.0 * deg * bump(q, 0.62, 0.22)
        v.pelvis.x += 0.7 * sinTau(q)
        v.chest.x += 0.7 * sinTau(q)
        v.tail.side += 14.0 * deg * sinTau(q)
        v.tail.curlSide += 30.0 * deg * sinTau(q - 0.14)
        v.tail.curlUp += 8.0 * deg * sinTau(2.0 * q - 0.2)
        v.eyes.open = 1.0 - bump(q, 0.3, 0.035)
        let twitch = bump(q, 0.545, 0.022) + 0.7 * bump(q, 0.6, 0.022)
        v.earL.splay += 24.0 * deg * twitch
        v.earL.pitch += 14.0 * deg * twitch
        return v
    }

    // MARK: - 2. Walk (`Eq` + `OA`)

    private static func gaitFoot(_ rawQ: Double, stride: Double, duty: Double, liftH: Double) -> (z: Double, y: Double, curl: Double, swing: Double) {
        let q = frac(rawQ)
        let halfSpan = stride * duty * 0.5
        if q < duty {
            return (halfSpan - stride * q, 0, 0, 0)
        }
        let u = (q - duty) / (1.0 - duty)
        let swingDur = 1.0 - duty
        let vel = -stride * swingDur
        let u2 = u * u
        let u3 = u2 * u
        let z = (2.0 * u3 - 3.0 * u2 + 1.0) * (-halfSpan)
            + (u3 - 2.0 * u2 + u) * vel
            + (3.0 * u2 - 2.0 * u3) * halfSpan
            + (u3 - u2) * vel
        let y = liftH * pow(sin(.pi * pow(u, 0.85)), 1.25)
        let curl = pow(sin(.pi * pow(u, 0.7)), 2.0)
        return (z, y, curl, sin(.pi * u))
    }

    private static func evalWalk(_ q: Double) -> CatPose {
        var v = standBase()
        let strideLen = 40.0
        let duty = 0.62

        let fBL = gaitFoot(q - 0.00, stride: strideLen, duty: duty, liftH: 9.0)
        let fFL = gaitFoot(q - 0.25, stride: strideLen, duty: duty, liftH: 10.5)
        let fBR = gaitFoot(q - 0.50, stride: strideLen, duty: duty, liftH: 9.0)
        let fFR = gaitFoot(q - 0.75, stride: strideLen, duty: duty, liftH: 10.5)

        v.legBL.z += fBL.z; v.legBL.y = fBL.y; v.legBL.curl = 0.8 * fBL.curl; v.legBL.x = 1.0 * (8.6 - 1.4 * fBL.swing)
        v.legFL.z += fFL.z; v.legFL.y = fFL.y; v.legFL.curl = 0.8 * fFL.curl; v.legFL.x = 1.0 * (8.6 - 1.4 * fFL.swing)
        v.legBR.z += fBR.z; v.legBR.y = fBR.y; v.legBR.curl = 0.8 * fBR.curl; v.legBR.x = -1.0 * (8.6 - 1.4 * fBR.swing)
        v.legFR.z += fFR.z; v.legFR.y = fFR.y; v.legFR.curl = 0.8 * fFR.curl; v.legFR.x = -1.0 * (8.6 - 1.4 * fFR.swing)

        v.pelvis.y = 27.4 + 1.3 * cosTau(2.0 * q - 0.62)
        v.chest.y = 29.0 + 1.3 * cosTau(2.0 * q - 0.62 - 0.5)
        v.pelvis.x = 1.6 * cosTau(q - 0.31)
        v.chest.x = 1.4 * cosTau(q - 0.56)
        v.pelvis.roll = 6.0 * deg * cosTau(q - 0.31)
        v.chest.roll = 5.0 * deg * cosTau(q - 0.56)
        v.head.y = 52.0 + 1.2 * cosTau(2.0 * q - 1.28)
        v.head.z = 24.5 + 0.8 * cosTau(2.0 * q - 0.3)
        v.head.x = 1.0 * cosTau(q - 0.62)
        v.head.pitch = 3.0 * deg + 2.2 * deg * cosTau(2.0 * q - 0.2)
        v.head.roll = -2.0 * deg * cosTau(q - 0.6)
        let earP = 5.0 * deg + 3.0 * deg * cosTau(2.0 * q - 0.45)
        v.earL.pitch = earP
        v.earR.pitch = earP
        v.tail.lift = 48.0 * deg + 4.0 * deg * cosTau(2.0 * q - 0.8)
        v.tail.curlUp = 62.0 * deg + 9.0 * deg * cosTau(2.0 * q - 1.05)
        v.tail.side = 12.0 * deg * cosTau(q - 0.45)
        v.tail.curlSide = 30.0 * deg * cosTau(q - 0.68)
        return v
    }

    // MARK: - 3. Run (`DA`)

    private static func evalRun(_ q: Double) -> CatPose {
        var v = standBase()
        let strideLen = 100.0
        let duty = 0.27
        let c = cosTau(q - 0.36)
        let a = 0.5 + 0.5 * cosTau(2.0 * q - 0.74)

        let fBL = gaitFoot(q - 0.00, stride: strideLen, duty: duty, liftH: 12.0)
        let fBR = gaitFoot(q - 0.07, stride: strideLen, duty: duty, liftH: 12.0)
        let fFR = gaitFoot(q - 0.43, stride: strideLen, duty: duty, liftH: 13.0)
        let fFL = gaitFoot(q - 0.51, stride: strideLen, duty: duty, liftH: 13.0)

        v.legBL.z = -16.0 + fBL.z; v.legBL.y = fBL.y; v.legBL.curl = 0.9 * fBL.curl; v.legBL.x = 9.0
        v.legBR.z = -16.0 + fBR.z; v.legBR.y = fBR.y; v.legBR.curl = 0.9 * fBR.curl; v.legBR.x = -9.0
        v.legFR.z = 22.0 + fFR.z;  v.legFR.y = fFR.y; v.legFR.curl = 0.9 * fFR.curl; v.legFR.x = -7.5
        v.legFL.z = 22.0 + fFL.z;  v.legFL.y = fFL.y; v.legFL.curl = 0.9 * fFL.curl; v.legFL.x = 7.5

        v.pelvis.y = 26.0 + 4.0 * a + 4.5 * cosTau(q - 0.86)
        v.chest.y = 27.0 + 4.0 * a + 4.0 * cosTau(q - 0.3)
        v.pelvis.z = -16.0 - 4.5 * c
        v.chest.z = 14.0 + 5.0 * c
        v.head.y = 47.0 + 4.0 * a + 2.6 * cosTau(q - 0.36)
        v.head.z = 27.0 + 5.0 * c
        v.head.pitch = 7.0 * deg - 6.0 * deg * cosTau(q - 0.42)
        let earP = 18.0 * deg + 7.0 * deg * cosTau(q - 0.62)
        v.earL.pitch = earP; v.earR.pitch = earP
        v.earL.splay = 6.0 * deg; v.earR.splay = 6.0 * deg
        v.tail.lift = 20.0 * deg + 13.0 * deg * cosTau(q - 0.16)
        v.tail.curlUp = 12.0 * deg + 28.0 * deg * cosTau(q - 0.42)
        v.tail.side = 5.0 * deg * sinTau(q)
        v.tail.curlSide = 10.0 * deg * sinTau(q - 0.15)
        v.tail.wave = 0.1
        v.tail.phase = -tau * q
        v.shadow.scale = 1.0 - 0.1 * a
        v.shadow.alpha = 1.0 - 0.15 * a
        return v
    }

    // MARK: - 4. Sit (`dA`)

    private static func evalSit(_ q: Double) -> CatPose {
        var v = sitBase
        let c = 0.5 - 0.5 * cosTau(2.0 * q)
        v.chest.y += 0.9 * c
        v.head.y += 1.3 * (0.5 - 0.5 * cosTau(2.0 * q - 0.08))
        v.head.x += 0.5 * sinTau(q)
        v.head.roll += 3.0 * deg * sinTau(q)
        v.tail.curlSide += 16.0 * deg * sinTau(q - 0.1)
        v.tail.side += 4.0 * deg * sinTau(q)
        v.tail.curlUp += 14.0 * deg * bump(q, 0.55, 0.13)
        v.eyes.open = 1.0 - bump(q, 0.4, 0.035)
        let twitch = bump(q, 0.7, 0.025)
        v.earR.splay += 22.0 * deg * twitch
        v.earR.pitch += 12.0 * deg * twitch
        return v
    }

    /// Subtle stand-up perk-up anticipation when exiting Sit on a micro-move.
    public static func evaluateSitStandUpAnticipation(weight: Double) -> CatPose {
        let w = clamp(weight, 0.0, 1.0)
        var p = idleZero
        p.pelvis.y += 1.5
        p.chest.y -= 2.0
        p.chest.z += 3.0
        p.head.y -= 3.0
        p.head.z += 3.5
        p.head.pitch += 4.0 * deg
        p.tail.lift = 18.0 * deg
        p.tail.curlUp = 20.0 * deg
        return blend(idleZero, p, weight: w)
    }

    // MARK: - 4.5 Cozy Cat Loaf (农民揣 / 揣手手)

    private static func evalLoaf(_ q: Double) -> CatPose {
        var v = loafBase
        let c = 0.5 - 0.5 * cosTau(2.0 * q)
        let cLag = 0.5 - 0.5 * cosTau(2.0 * q - 0.08)
        v.root.squash = 1.0 + 0.026 * c
        v.chest.y += 1.0 * c
        v.pelvis.y += 0.6 * c
        v.head.y += 1.1 * cLag
        v.head.x += 0.45 * sinTau(q)
        v.head.roll += 3.2 * deg * sinTau(q)
        v.head.yaw += 5.5 * deg * bump(q, 0.62, 0.22)
        // Gentle contented slow blink & lazy tail-tip curl
        v.eyes.open = 1.0 - bump(q, 0.36, 0.042)
        v.tail.curlSide += 10.0 * deg * sinTau(q - 0.12)
        v.tail.side += 3.0 * deg * sinTau(q)
        let twitch = bump(q, 0.74, 0.025)
        v.earR.splay += 18.0 * deg * twitch
        v.earR.pitch += 10.0 * deg * twitch
        return v
    }

    // MARK: - 5. Loading (`yq`)

    private static func evalLoading(_ q: Double) -> CatPose {
        var v = sitBase
        v.seatedWeight = 1
        let c = 0.5 - 0.5 * cosTau(2.0 * q)
        v.chest.y += 0.8 * c
        v.head.y += 1.3 * (0.5 - 0.5 * cosTau(2.0 * q - 0.08))
        let a = win(q, 0.12, 0.46, 0.09)
        let b = win(q, 0.58, 0.92, 0.09)
        v.head.roll += 9.0 * deg * a - 8.0 * deg * b
        v.head.x += 1.6 * a - 1.4 * b
        v.earL.splay += 5.0 * deg * a
        v.earR.splay += 5.0 * deg * b
        v.eyes.lookX = 0
        v.eyes.open = 1.0 - bump(q, 0.53, 0.03)
        v.tail.curlSide += 16.0 * deg * sinTau(q - 0.1)
        v.tail.side += 4.0 * deg * sinTau(q)
        v.spinner.alpha = 1.0
        v.spinner.phase = frac(0.75 + 4.0 * q)
        return v
    }

    // MARK: - 6. Sleep (`Wq`)

    private static func evalSleep(_ q: Double) -> CatPose {
        var v = sleepBase
        let c = 0.5 - 0.5 * cosTau(q)
        v.root.squash = 1.0 + 0.035 * c
        v.chest.y += 1.3 * c
        v.pelvis.y += 1.0 * c
        v.head.y += 0.7 * (0.5 - 0.5 * cosTau(q - 0.08))
        v.tail.curlSide += 5.0 * deg * c
        let twitch = bump(q, 0.72, 0.03) + 0.6 * bump(q, 0.79, 0.03)
        v.earL.splay += 14.0 * deg * twitch
        v.fx.zzz = 1.0
        v.fx.phase = q
        return v
    }

    // MARK: - 7. Lie down (direct drowsy 农民揣 Loaf -> Sleep without standing up first!)

    private static let lieDownSeq: HermiteSequence = {
        let loafStart = over(loafBase) { p in
            p.head.y = 35.0
            p.head.pitch = 5.5 * deg
            p.eyes.open = 0.42
        }
        let tuckHead = over(loafBase) { p in
            p.pelvis = .init(x: 3.2, y: 12.0, z: -14.2, roll: 0)
            p.chest = .init(x: -1.1, y: 13.4, z: 6.2, roll: 0)
            p.head = .init(x: 2.5, y: 24.0, z: 19.5, yaw: 38.0 * deg, pitch: 8.5 * deg, roll: 11.0 * deg)
            p.earL = .init(pitch: 5.5 * deg, splay: 4.5 * deg)
            p.earR = .init(pitch: 5.5 * deg, splay: 3.5 * deg)
            p.legFL = .init(x: 9.2, y: 0, z: 10.8, curl: 1.0)
            p.legFR = .init(x: -4.8, y: 0, z: 14.2, curl: 1.0)
            p.legBL = .init(x: 15.2, y: 0, z: -1.5, curl: 0.75)
            p.legBR = .init(x: -11.5, y: 0, z: -7.0, curl: 0.75)
            p.tail.lift = -8.0 * deg
            p.tail.side = 94.0 * deg
            p.tail.curlUp = 0
            p.tail.curlSide = 118.0 * deg
            p.eyes.open = 0.16
        }
        let curlIn = over(sleepBase) { p in
            p.pelvis.y = 12.5
            p.chest.y = 12.5
            p.head = .init(x: 4.0, y: 16.5, z: 21.8, yaw: 48.0 * deg, pitch: 9.5 * deg, roll: 13.0 * deg)
            p.eyes.open = 0.03
        }
        let settle = over(sleepZero) { p in
            p.root.squash = 0.96
            p.head.y = 13.4
            p.fx.zzz = 0
        }
        return HermiteSequence(
            [
                Keyframe(0.00, loafStart),
                Keyframe(0.38, tuckHead),
                Keyframe(0.72, curlIn),
                Keyframe(0.88, settle),
                Keyframe(1.00, sleepZero)
            ],
            lag: [.tail: 0.05, .earL: 0.03, .earR: 0.03, .head: 0.02]
        )
    }()

    private static func evalLieDown(_ q: Double) -> CatPose {
        var v = lieDownSeq.evaluate(q)
        v.fx.zzz = ss(0.90, 1.0, q)
        v.fx.phase = 0
        return v
    }

    // MARK: - 8. Wake up (`VV` + `hV` + `lV` head-shake)

    private static let wakeSeq: HermiteSequence = {
        let q = over(sleepBase) { p in
            p.head.y = 24; p.head.x = 8; p.head.yaw = 26.0 * deg; p.head.roll = 4.0 * deg; p.head.pitch = 0
            p.eyes.open = 0.55
            p.fx.zzz = 0
        }
        let q2 = over(q) { $0.head.y = 24.6 }
        let v = over(idleZero) { p in
            p.pelvis.y = 21; p.pelvis.z = -14
            p.chest.y = 19; p.chest.z = 7
            p.head.y = 40; p.head.z = 18; p.head.pitch = 4.0 * deg
            p.legFL.z = 20; p.legFR.z = 20
            p.tail.lift = 30.0 * deg; p.tail.side = 20.0 * deg; p.tail.curlSide = 30.0 * deg
            p.eyes.open = 0.6
        }
        let c = over(idleZero) { p in
            p.pelvis.y = 32; p.pelvis.z = -18
            p.chest.y = 13; p.chest.z = 7
            p.head.y = 27; p.head.z = 21; p.head.pitch = -8.0 * deg
            p.legFL.x = 11; p.legFL.z = 38
            p.legFR.x = -11; p.legFR.z = 38
            p.legBL.x = 11; p.legBL.z = -18
            p.legBR.x = -11; p.legBR.z = -18
            p.earL.pitch = 13.0 * deg; p.earL.splay = 10.0 * deg
            p.earR.pitch = 13.0 * deg; p.earR.splay = 10.0 * deg
            p.tail.lift = 88.0 * deg; p.tail.curlUp = 55.0 * deg
            p.eyes.open = 0
        }
        let a = over(c) { p in
            p.pelvis.y = 33.5; p.pelvis.z = -19
            p.chest.y = 11.5
            p.head.y = 25; p.head.pitch = -14.0 * deg
            p.legFL.z = 40; p.legFR.z = 40
            p.tail.lift = 96.0 * deg; p.tail.curlUp = 40.0 * deg
        }
        let bigC = over(idleZero) { p in
            p.pelvis.y = 27
            p.chest.y = 31; p.chest.z = 15
            p.head.y = 55; p.head.z = 24; p.head.pitch = -3.0 * deg
            p.eyes.open = 0.35
        }
        return HermiteSequence(
            [
                Keyframe(0.00, sleepZero),
                Keyframe(0.13, q),
                Keyframe(0.20, q2),
                Keyframe(0.34, v),
                Keyframe(0.46, c),
                Keyframe(0.60, a),
                Keyframe(0.74, bigC),
                Keyframe(0.90, idleZero),
                Keyframe(1.00, idleZero)
            ],
            lag: [.tail: 0.035, .earL: 0.025, .earR: 0.025]
        )
    }()

    /// Adorable brisk head-shake with flapping ears (`lV` in `clips.js`).
    private static func applyHeadShake(_ p: inout CatPose, q: Double, start: Double, end: Double, cycles: Double) {
        guard q > start && q < end else { return }
        let u = (q - start) / (end - start)
        let env = pow(sin(.pi * u), 1.2)
        let j = sinTau(cycles * u)
        let ea = sinTau(cycles * u - 0.16)
        p.head.roll += 15.0 * deg * env * j
        p.head.yaw += 13.0 * deg * env * j
        p.earL.splay += 20.0 * deg * env * (0.6 - ea)
        p.earR.splay += 20.0 * deg * env * (0.6 + ea)
        p.chest.roll += 4.0 * deg * env * sinTau(cycles * u - 0.1)
        p.tail.curlSide -= 14.0 * deg * env * sinTau(cycles * u - 0.3)
        p.eyes.open *= 1.0 - 0.95 * ss(0, 0.2, u) * (1.0 - ss(0.8, 1.0, u))
    }

    private static func evalWake(_ q: Double) -> CatPose {
        var v = wakeSeq.evaluate(q)
        v.fx.zzz = 1.0 - ss(0, 0.09, q)
        v.fx.phase = 0
        v.legFL.y += 4.0 * bump(q, 0.27, 0.05) + 3.0 * bump(q, 0.40, 0.05) + 5.0 * bump(q, 0.66, 0.05)
        v.legFR.y += 4.0 * bump(q, 0.31, 0.05) + 3.0 * bump(q, 0.43, 0.05) + 5.0 * bump(q, 0.70, 0.05)
        let quiver = win(q, 0.44, 0.62, 0.05) * sin(q * 230.0)
        v.tail.curlSide += 8.0 * deg * quiver
        applyHeadShake(&v, q: q, start: 0.76, end: 0.93, cycles: 3.5)
        v.eyes.open *= 1.0 - bump(q, 0.17, 0.03)
        return v
    }

    // MARK: - 9 & 10. Left Paw / Right Paw (`mA`, `lq`, `IA`, `fA`, `ZA`)

    private static let pawHitTime: Double = 0.4
    private static let pawReachX: Double = 5.0
    private static let pawReachZ: Double = 40.0

    private static func buildSinglePawSeq(base: CatPose, wideTurn: Bool) -> HermiteSequence {
        var windup: CatPose
        if wideTurn {
            windup = over(base) { p in
                p.root.yaw = 24.0 * deg
                p.pelvis.x = 0; p.pelvis.y = 21; p.pelvis.z = -13
                p.chest.x = -4; p.chest.y = 36; p.chest.z = 7; p.chest.roll = 10.0 * deg
                p.head.x = -9; p.head.y = 57; p.head.z = 14
                p.head.yaw = 2.0 * deg; p.head.pitch = 2.0 * deg; p.head.roll = -16.0 * deg
                p.legFL = .init(x: 38, y: 55, z: 10, curl: 0.1)
            }
        } else {
            windup = over(base) { p in
                p.root.yaw = 0
                p.pelvis.x = 0; p.pelvis.y = 21; p.pelvis.z = -15
                p.chest.x = -4; p.chest.y = 36; p.chest.z = 2; p.chest.roll = 10.0 * deg
                p.head.x = -9; p.head.y = 57; p.head.z = 6
                p.head.yaw = 4.0 * deg; p.head.pitch = 2.0 * deg; p.head.roll = -14.0 * deg
                p.legFL = .init(x: 27, y: 47, z: 26, curl: 0.15)
            }
        }
        windup.legFR.z = 16
        windup.earL.pitch = 10.0 * deg
        windup.earR.pitch = 10.0 * deg
        windup.tail.side = -10.0 * deg
        windup.tail.curlSide = -24.0 * deg

        let strike = over(base) { p in
            p.pelvis.x = 0; p.pelvis.y = 26.5; p.pelvis.z = -12
            p.chest.x = 2; p.chest.y = 20.5; p.chest.z = 18; p.chest.roll = 7.0 * deg
            p.head.x = 0; p.head.y = 39; p.head.z = 25
            p.head.yaw = 6.0 * deg; p.head.pitch = 14.0 * deg; p.head.roll = 5.0 * deg
            p.legFL = .init(x: pawReachX, y: 0, z: pawReachZ, curl: 0)
            p.legFR.z = 16
            p.earL.pitch = 24.0 * deg; p.earL.splay = 6.0 * deg
            p.earR.pitch = 24.0 * deg; p.earR.splay = 6.0 * deg
            p.tail.lift = 60.0 * deg; p.tail.side = 4.0 * deg; p.tail.curlSide = 4.0 * deg
        }
        let follow = over(strike) { p in
            p.chest.y = 19.8
            p.head.y = 38
            p.legFL.z = pawReachZ + 0.6
        }
        let recover = over(base) { p in
            p.chest.y = 28; p.chest.z = 14.5
            p.head.y = 50; p.head.z = 23.5; p.head.pitch = 4.0 * deg
            p.legFL = .init(x: 9, y: 7, z: 25, curl: 0.5)
        }

        return HermiteSequence(
            [
                Keyframe(0.00, base),
                Keyframe(0.24, windup),
                Keyframe(pawHitTime, strike, hit: true),
                Keyframe(0.55, follow),
                Keyframe(0.76, recover),
                Keyframe(1.00, base)
            ],
            lag: [.tail: 0.07, .earL: 0.03, .earR: 0.03]
        )
    }

    private static let leftPawWideSeq = buildSinglePawSeq(base: idleZero, wideTurn: true)
    private static let leftPawFrontSeq = buildSinglePawSeq(base: idleZero, wideTurn: false)
    private static let rightPawWideSeq = buildSinglePawSeq(base: idleZero.mirroredX(), wideTurn: true)
    private static let rightPawFrontSeq = buildSinglePawSeq(base: idleZero.mirroredX(), wideTurn: false)

    private static func pawTurnBlend(yaw: Double, side: Double) -> Double {
        max(ss(-0.6, 0.6, -side * sin(yaw)), ss(-0.1, 0.6, -cos(yaw)))
    }

    private static func evalSinglePaw(_ q: Double, yaw: Double, side: Double) -> CatPose {
        let blendW = pawTurnBlend(yaw: yaw, side: side)
        var a: CatPose
        if side > 0 {
            a = CatPose.lerp(leftPawFrontSeq.evaluate(q), leftPawWideSeq.evaluate(q), t: blendW)
        } else {
            a = CatPose.lerp(rightPawFrontSeq.evaluate(q), rightPawWideSeq.evaluate(q), t: blendW)
        }
        let cy = cos(a.root.yaw)
        let sy = sin(a.root.yaw)
        // Pin non-striking feet while upper body twists
        let frX = a.legFR.x, frZ = a.legFR.z
        a.legFR.x = frX * cy - frZ * sy; a.legFR.z = frZ * cy + frX * sy
        let blX = a.legBL.x, blZ = a.legBL.z
        a.legBL.x = blX * cy - blZ * sy; a.legBL.z = blZ * cy + blX * sy
        let brX = a.legBR.x, brZ = a.legBR.z
        a.legBR.x = brX * cy - brZ * sy; a.legBR.z = brZ * cy + brX * sy

        a.fx.impactL = q < pawHitTime ? 0 : pow(clamp(1.0 - (q - pawHitTime) / 0.36), 1.4)
        if q >= pawHitTime {
            a.fx.phase = q < 1.0 ? clamp((q - pawHitTime) / 0.36) : 0
        }
        return side > 0 ? a : a.mirroredX()
    }

    private static func evalPawLeft(_ q: Double, yaw: Double) -> CatPose {
        evalSinglePaw(q, yaw: yaw, side: 1.0)
    }

    private static func evalPawRight(_ q: Double, yaw: Double) -> CatPose {
        evalSinglePaw(q, yaw: yaw, side: -1.0)
    }

    /// Evaluates a living, breathing single-paw press-and-hold pose anchored exactly at the `q = 0.50`
    /// contact phase of `leftPaw` (`side > 0`) or `rightPaw` (`side < 0`), so holding a mouse button
    /// pins the cat's paw firmly on the target with gentle breathing and focused ear/tail micro-motion.
    public static func evaluatePawHold(side: Double, yaw: Double, ambientTime: Double) -> CatPose {
        var p = evalSinglePaw(0.50, yaw: yaw, side: side)
        p.fx.impactL = 0
        p.fx.impactR = 0
        let breath = 0.5 - 0.5 * cos(ambientTime * 2.4)
        let sway = sin(ambientTime * 1.9)
        p.chest.y += 0.65 * breath
        p.pelvis.y += 0.35 * breath
        p.head.y += 0.8 * breath
        p.head.pitch += 2.0 * deg + 1.2 * deg * breath
        p.earL.pitch += 3.5 * deg
        p.earR.pitch += 3.5 * deg
        p.tail.side += 9.0 * deg * sway
        p.tail.curlSide += 16.0 * deg * sin(ambientTime * 1.9 - 0.6)
        // Occasional natural blink even while holding down a button
        let blinkCycle = frac(ambientTime / 4.2)
        p.eyes.open = 1.0 - bump(blinkCycle, 0.72, 0.032)
        return p
    }

    // MARK: - 11. Both Paws (`Mq` + `xq`)

    private static let bothPawsSeq: HermiteSequence = {
        func sym(_ leg: CatPose.LegTarget, _ mutate: (inout CatPose) -> Void) -> CatPose {
            over(idleZero) { p in
                mutate(&p)
                p.legFL = leg
                p.legFR = CatPose.LegTarget(x: -leg.x, y: leg.y, z: leg.z, curl: leg.curl)
            }
        }
        let k1 = sym(.init(x: 11, y: 4, z: 19, curl: 0.5)) { p in
            p.pelvis.y = 22; p.pelvis.z = -15
            p.chest.y = 25; p.chest.z = 9
            p.head.x = 0; p.head.y = 46; p.head.z = 19; p.head.pitch = 6.0 * deg
            p.earL.pitch = 8.0 * deg; p.earR.pitch = 8.0 * deg
        }
        let k2 = sym(.init(x: 39, y: 58, z: 9, curl: 0.1)) { p in
            p.pelvis.x = 0; p.pelvis.y = 21; p.pelvis.z = -13
            p.chest.x = 0; p.chest.y = 43; p.chest.z = 0
            p.head = .init(x: 0, y: 65, z: 6, yaw: 0, pitch: -4.0 * deg, roll: 0)
            p.earL.pitch = 10.0 * deg; p.earL.splay = 8.0 * deg
            p.earR.pitch = 10.0 * deg; p.earR.splay = 8.0 * deg
            p.tail.lift = 25.0 * deg; p.tail.curlUp = 50.0 * deg; p.tail.side = 0; p.tail.curlSide = 0
            p.eyes.open = 1.12
        }
        let k3 = sym(.init(x: 7.5, y: 0, z: pawReachZ, curl: 0)) { p in
            p.pelvis.x = 0; p.pelvis.y = 28; p.pelvis.z = -11
            p.chest.x = 0; p.chest.y = 19.5; p.chest.z = 18
            p.head = .init(x: 0, y: 37, z: 26, yaw: 0, pitch: 16.0 * deg, roll: 0)
            p.earL.pitch = 28.0 * deg; p.earL.splay = 10.0 * deg
            p.earR.pitch = 28.0 * deg; p.earR.splay = 10.0 * deg
            p.tail.lift = 72.0 * deg; p.tail.side = 0; p.tail.curlSide = 0
        }
        let k4 = over(k3) { p in
            p.chest.y = 18.6
            p.head.y = 35.5
        }
        let k5 = sym(.init(x: 9.5, y: 6, z: 25, curl: 0.5)) { p in
            p.chest.y = 28; p.chest.z = 14.5
            p.head.x = 0; p.head.y = 50; p.head.z = 23.5; p.head.pitch = 4.0 * deg
        }
        return HermiteSequence(
            [
                Keyframe(0.00, idleZero),
                Keyframe(0.07, k1),
                Keyframe(0.27, k2),
                Keyframe(pawHitTime, k3, hit: true),
                Keyframe(0.56, k4),
                Keyframe(0.78, k5),
                Keyframe(1.00, idleZero)
            ],
            lag: [.tail: 0.07, .earL: 0.03, .earR: 0.03]
        )
    }()

    private static func evalPawBoth(_ q: Double, yaw: Double) -> CatPose {
        var c = bothPawsSeq.evaluate(q)
        let a = -38.0 * deg * sin(yaw) * ss(0.04, 0.24, q) * (1.0 - ss(0.28, pawHitTime, q))
        c.root.yaw += a
        let ca = cos(a), sa = sin(a)
        let blX = c.legBL.x, blZ = c.legBL.z
        c.legBL.x = blX * ca - blZ * sa; c.legBL.z = blZ * ca + blX * sa
        let brX = c.legBR.x, brZ = c.legBR.z
        c.legBR.x = brX * ca - brZ * sa; c.legBR.z = brZ * ca + brX * sa

        let impact = q < pawHitTime ? 0 : pow(clamp(1.0 - (q - pawHitTime) / 0.36), 1.4)
        c.fx.impactL = impact
        c.fx.impactR = impact
        if q >= pawHitTime {
            c.fx.phase = q < 1.0 ? clamp((q - pawHitTime) / 0.36) : 0
        }
        return c
    }

    // MARK: - 12. Purr and turn (`Hq` + `oq` + `vq`)

    /// Pivoting foot-shuffle helper during in-place turns (`vq` in `clips.js`).
    private static func applyTurnSteps(
        _ p: inout CatPose,
        angle: Double,
        stepSpan: Double,
        duty: Double,
        liftH: Double,
        weight: Double
    ) {
        func stepLeg(_ leg: inout CatPose.LegTarget, phase: Double) {
            let ea = frac(angle / stepSpan - phase)
            var qa: Double
            var fa = 0.0
            var qq = 0.0
            if ea < duty {
                qa = stepSpan * (duty * 0.5 - ea)
            } else {
                let u = (ea - duty) / (1.0 - duty)
                qa = stepSpan * duty * (ss(0, 1, u) - 0.5)
                fa = sin(.pi * u)
                qq = fa * fa
            }
            qa *= weight
            let x0 = leg.x, z0 = leg.z
            let c = cos(qa), s = sin(qa)
            leg.x = x0 * c + z0 * s
            leg.z = z0 * c - x0 * s
            leg.y += liftH * weight * fa
            leg.curl = max(leg.curl, 0.9 * weight * qq)
        }
        stepLeg(&p.legFL, phase: 0.00)
        stepLeg(&p.legBR, phase: 0.04)
        stepLeg(&p.legFR, phase: 0.50)
        stepLeg(&p.legBL, phase: 0.54)
    }

    private static let purrSeq: HermiteSequence = {
        let k1 = over(idleZero) { p in
            p.chest.y = 27
            p.head.y = 49; p.head.pitch = 6.0 * deg
            p.pelvis.y = 26
            p.tail.lift = 60.0 * deg
        }
        let k2 = over(idleZero) { p in
            p.chest.y = 32; p.chest.z = 14
            p.pelvis.y = 29.5
            p.head.y = 57; p.head.z = 22; p.head.pitch = -7.0 * deg
            p.tail.lift = 90.0 * deg; p.tail.curlUp = 6.0 * deg
        }
        let k3 = over(idleZero) { p in
            p.chest.y = 28.5
            p.head.y = 51
        }
        return HermiteSequence(
            [
                Keyframe(0.00, idleZero),
                Keyframe(0.07, k1),
                Keyframe(0.17, k2),
                Keyframe(0.84, k2),
                Keyframe(0.93, k3),
                Keyframe(1.00, idleZero)
            ],
            lag: [.tail: 0.03, .earL: 0.02, .earR: 0.02]
        )
    }()

    private static func evalPurr360(_ q: Double) -> CatPose {
        var v = purrSeq.evaluate(q)
        let c = win(q, 0.07, 0.95, 0.1)
        let a = clamp((q - 0.09) / 0.8)
        let ramp = 0.16
        let yawProg: Double
        if a < ramp {
            yawProg = a * a / (2.0 * ramp)
        } else if a > 1.0 - ramp {
            yawProg = 1.0 - ramp - (1.0 - a) * (1.0 - a) / (2.0 * ramp)
        } else {
            yawProg = a - ramp * 0.5
        }
        let yawAngle = tau * yawProg / (1.0 - ramp)
        v.root.yaw = q >= 0.89 ? tau : yawAngle
        let stepCount = 6.0
        let j = v.root.yaw / tau * stepCount
        applyTurnSteps(&v, angle: v.root.yaw, stepSpan: tau / stepCount, duty: 0.56, liftH: 12.0, weight: win(q, 0.08, 0.92, 0.07))

        let ea = 0.5 - 0.5 * cosTau(2.0 * j - 0.05)
        v.chest.y += 1.9 * c * ea
        v.pelvis.y += 1.6 * c * (0.5 - 0.5 * cosTau(2.0 * j - 0.12))
        v.head.y += 2.0 * c * (0.5 - 0.5 * cosTau(2.0 * j - 0.16))
        v.head.roll += 7.0 * deg * c * sinTau(j - 0.1)
        v.head.yaw += 14.0 * deg * c
        v.chest.roll += 4.0 * deg * c * sinTau(j)
        v.pelvis.roll -= 4.0 * deg * c * sinTau(j)
        v.tail.wave += 0.1 * c
        v.tail.phase = -tau * 9.0 * q
        v.tail.curlSide += 9.0 * deg * c * sin(tau * 17.0 * q) - 10.0 * deg * c * win(q, 0.1, 0.9, 0.15)
        v.eyes.happy = ss(0.09, 0.14, q) * (1.0 - ss(0.9, 0.95, q))
        v.fx.purr = c
        v.fx.hearts = win(q, 0.16, 0.97, 0.1)
        v.fx.phase = q < 1.0 ? frac(q * 2.0) : 0
        return v
    }

    // MARK: - 13. Spin and fall (`mV` + `rV` + `GA` + `aV`)

    private static let spinA: Double = 0.05
    private static let spinB: Double = 0.40
    private static let spinTurns: Double = 3.0

    private static let spinIntegralTable: [Double] = {
        var c = [0.0]
        c.reserveCapacity(201)
        for i in 0..<200 {
            let u = (Double(i) + 0.5) / 200.0
            let vel = min(1.0, u / 0.14) * pow(1.0 - u, 0.75)
            c.append(c[i] + vel)
        }
        return c
    }()

    private static func spinAngleAt(_ q: Double) -> Double {
        let idxFloat = clamp((q - spinA) / (spinB - spinA)) * 200.0
        let i = min(199, Int(floor(idxFloat)))
        let t = idxFloat - Double(i)
        return spinTurns * tau * mix(spinIntegralTable[i], spinIntegralTable[i + 1], t) / spinIntegralTable[200]
    }

    private static let spinFallSeq: HermiteSequence = {
        let wideStance = over(idleZero) { p in
            p.legFL.x = 14; p.legFL.z = 19
            p.legFR.x = -14; p.legFR.z = 19
            p.legBL.x = 14; p.legBL.z = -19
            p.legBR.x = -14; p.legBR.z = -19
        }
        let kV = over(idleZero) { p in
            p.root.yaw = -26.0 * deg
            p.chest.y = 22; p.pelvis.y = 21
            p.head.y = 42; p.head.yaw = -14.0 * deg
            p.tail.side = 20.0 * deg; p.tail.curlSide = 40.0 * deg
            p.earL.pitch = 8.0 * deg; p.earR.pitch = 8.0 * deg
        }
        let kC = over(wideStance) { p in
            p.chest.y = 26; p.pelvis.y = 24
            p.head.y = 48; p.head.pitch = -2.0 * deg
            p.earL.pitch = 8.0 * deg; p.earL.splay = 14.0 * deg
            p.earR.pitch = 8.0 * deg; p.earR.splay = 14.0 * deg
            p.tail.lift = 30.0 * deg; p.tail.curlUp = 10.0 * deg; p.tail.side = -25.0 * deg; p.tail.curlSide = -95.0 * deg
            p.eyes.dizzy = 0.7
        }
        let kA = over(wideStance) { p in
            p.root.roll = -10.0 * deg
            p.chest.x = 6; p.chest.y = 24
            p.pelvis.x = 3; p.pelvis.y = 22
            p.head.x = 12; p.head.y = 44; p.head.roll = -18.0 * deg; p.head.pitch = 4.0 * deg
            p.tail.lift = 45.0 * deg; p.tail.side = 25.0 * deg; p.tail.curlSide = 60.0 * deg
            p.eyes.dizzy = 1
            p.legFR = .init(x: -14, y: 9, z: 21, curl: 0.3)
            p.legBR.y = 4
        }
        let kBigC = over(wideStance) { p in
            p.root.roll = 13.0 * deg; p.root.yaw = -10.0 * deg
            p.chest.x = -6; p.chest.y = 25
            p.pelvis.x = -4; p.pelvis.y = 22
            p.head.x = -14; p.head.y = 45; p.head.roll = 20.0 * deg; p.head.pitch = -6.0 * deg
            p.tail.lift = 60.0 * deg; p.tail.side = -20.0 * deg; p.tail.curlSide = -50.0 * deg
            p.eyes.dizzy = 1
            p.legFL = .init(x: 18, y: 17, z: 22, curl: 0.2)
            p.legBL.y = 9; p.legBL.x = 17
        }
        let kI = over(idleZero) { p in
            p.root.roll = 90.0 * deg; p.root.yaw = -30.0 * deg; p.root.x = 24; p.root.z = 6; p.root.y = 7
            p.chest.y = 25; p.chest.z = 11
            p.pelvis.y = 25
            p.head.x = -2; p.head.y = 38; p.head.z = 27; p.head.yaw = 8.0 * deg; p.head.pitch = 40.0 * deg
            p.legFL = .init(x: 12, y: -6, z: 18, curl: 0)
            p.legFR = .init(x: -6, y: -8, z: 23, curl: 0)
            p.legBL = .init(x: 12, y: -6, z: -18, curl: 0)
            p.legBR = .init(x: -6, y: -8, z: -23, curl: 0)
            p.tail.lift = 25.0 * deg; p.tail.side = -10.0 * deg; p.tail.curlUp = 25.0 * deg; p.tail.curlSide = 0
            p.eyes.dizzy = 1
        }
        let kL = over(kI) { p in
            p.root.roll = 150.0 * deg; p.root.yaw = -35.0 * deg; p.root.x = 12; p.root.z = 9; p.root.y = 9
            p.head.y = 34; p.head.yaw = -25.0 * deg; p.head.pitch = 62.0 * deg
            p.legFL = .init(x: 24, y: -13, z: 13, curl: 0)
            p.legFR = .init(x: -24, y: -9, z: 12, curl: 0)
            p.legBL = .init(x: 26, y: -8, z: -22, curl: 0)
            p.legBR = .init(x: -18, y: -13, z: -22, curl: 0)
            p.tail.side = 0; p.tail.curlUp = -20.0 * deg; p.tail.curlSide = -55.0 * deg
        }
        let kJ = over(kL) { p in
            p.root.roll = 162.0 * deg; p.root.y = 13
            p.head.pitch = 50.0 * deg
            p.legFL = .init(x: 28, y: -14, z: 18, curl: 0)
            p.legBL = .init(x: 30, y: -8, z: -28, curl: 0)
            p.legFR.x = -23; p.legFR.y = -10
            p.legBR.x = -21; p.legBR.y = -14
            p.tail.curlUp = 20.0 * deg
        }
        let kEA = over(idleZero) { p in
            p.root.roll = 34.0 * deg; p.root.yaw = -14.0 * deg; p.root.x = 8; p.root.y = 3
            p.chest.y = 18; p.pelvis.y = 17
            p.head.x = 5; p.head.y = 37; p.head.z = 21; p.head.pitch = 14.0 * deg; p.head.roll = -16.0 * deg
            p.eyes.dizzy = 0.5
            p.legFL.x = 15; p.legFL.z = 20
            p.legFR.x = -6; p.legFR.z = 17
            p.legBL.x = 14
            p.legBR.x = -7
        }
        let kZ = over(wideStance) { p in
            p.chest.y = 25; p.pelvis.y = 23.5
            p.head.y = 46; p.head.pitch = 5.0 * deg
        }

        return HermiteSequence(
            [
                Keyframe(0.000, idleZero),
                Keyframe(0.050, kV),
                Keyframe(0.130, kC),
                Keyframe(0.340, kC),
                Keyframe(0.430, kA),
                Keyframe(0.510, kBigC),
                Keyframe(0.570, kI, hit: true),
                Keyframe(0.610, kJ),
                Keyframe(0.650, kL),
                Keyframe(0.820, kL),
                Keyframe(0.885, kEA),
                Keyframe(0.925, kZ),
                Keyframe(1.000, idleZero)
            ],
            lag: [.tail: 0.02, .earL: 0.012, .earR: 0.012]
        )
    }()

    /// Transfers `root.x/z` into body-local coordinates across `root.roll` (`aV` in `clips.js`).
    private static func bakeRootShiftIntoBody(_ q: inout CatPose) {
        let vx = q.root.x
        let vz = q.root.z
        let cr = cos(q.root.roll)
        let sr = sin(q.root.roll)
        q.root.x = 0
        q.root.z = 0
        let dx = vx * cr
        let dy = -vx * sr
        q.pelvis.x += dx; q.pelvis.y += dy; q.pelvis.z += vz
        q.chest.x += dx;  q.chest.y += dy;  q.chest.z += vz
        q.head.x += dx;   q.head.y += dy;   q.head.z += vz
        q.legFL.x += dx;  q.legFL.y += dy;  q.legFL.z += vz
        q.legFR.x += dx;  q.legFR.y += dy;  q.legFR.z += vz
        q.legBL.x += dx;  q.legBL.y += dy;  q.legBL.z += vz
        q.legBR.x += dx;  q.legBR.y += dy;  q.legBR.z += vz
    }

    private static func evalSpinFall(_ q: Double) -> CatPose {
        var v = spinFallSeq.evaluate(q)
        bakeRootShiftIntoBody(&v)
        let c = clamp((q - spinA) / (spinB - spinA))
        let a = spinAngleAt(q)
        let w = win(q, 0.07, 0.43, 0.05)

        v.root.yaw += a
        applyTurnSteps(&v, angle: a, stepSpan: tau * 0.42, duty: 0.5, liftH: 12.0, weight: w)
        v.root.x += 3.5 * w * sinTau(a / tau)
        v.root.z += 3.5 * w * cosTau(a / tau)
        v.root.roll += 6.0 * deg * w * sinTau(c * 3.0)
        v.head.roll += 9.0 * deg * w * sinTau(c * 3.0 - 0.12)

        let kickEnv = win(q, 0.64, 0.85, 0.05)
        let kickT = (q - 0.64) / 0.115
        v.legFL.z += 3.5 * kickEnv * sinTau(kickT)
        v.legBL.z += 3.0 * kickEnv * sinTau(kickT - 0.3)
        v.legFR.z += 2.0 * kickEnv * sinTau(kickT - 0.5)
        v.legBR.y += 2.0 * kickEnv * sinTau(kickT - 0.2)
        v.head.roll += 7.0 * deg * kickEnv * sinTau(kickT * 0.5)
        v.tail.curlUp += 40.0 * deg * bump(q, 0.745, 0.05)
        v.eyes.dizzy = ss(0.12, 0.2, q) * (1.0 - ss(0.885, 0.9, q))
        applyHeadShake(&v, q: q, start: 0.885, end: 0.985, cycles: 3.0)
        v.eyes.phase = q < 0.92 ? 3.0 * q * tau : 0
        v.fx.stars = ss(0.52, 0.6, q) * (1.0 - ss(0.85, 0.9, q))
        v.fx.phase = q < 0.95 ? frac(q * 3.0) : 0
        return v
    }

    // MARK: - 14. Stretch (`MV` / `stretchAt`) & Drag

    /// Exact `CatClips.stretchAt(q, height)` (`$A` in `clips.js`).
    public static func evalStretchAt(_ q: Double, height: Double = 0) -> CatPose {
        let c = clamp(height / 34.0)
        let a = 0.5 - 0.5 * cosTau(2.0 * q)
        let b = 0.5 - 0.5 * cosTau(q)
        var p = over(idleZero) { v in
            v.pelvis = .init(x: 0, y: 32.0 - 2.0 * c, z: -20.0 - 1.5 * b, roll: 0)
            v.chest = .init(x: 0, y: 15.5 + 8.0 * c + 0.6 * a, z: 11.0 - b, roll: 0)
            v.head = .init(
                x: 0,
                y: 32.0 + 27.0 * c + 0.8 * a,
                z: 21.0 - 9.0 * c - b,
                yaw: 0,
                pitch: (4.0 - 2.0 * c) * deg,
                roll: 3.0 * deg * sinTau(q)
            )
            v.earL = .init(pitch: 14.0 * deg, splay: 8.0 * deg)
            v.earR = .init(pitch: 14.0 * deg, splay: 8.0 * deg)
            v.tail.lift = 74.0 * deg
            v.tail.curlUp = 34.0 * deg
            v.tail.side = 12.0 * deg * sinTau(q)
            v.tail.curlSide = 34.0 * deg * sinTau(q - 0.14)
        }
        p.legFL = .init(x: 6.5 - c, y: height, z: pawReachZ, curl: 0)
        p.legFR = .init(x: -(6.5 - c), y: height, z: pawReachZ, curl: 0)
        p.legBL.z = -22
        p.legBR.z = -22
        p.eyes.open = 1.0 - bump(q, 0.5, 0.05)
        return p
    }

    private static func evalStretch(_ q: Double) -> CatPose {
        evalStretchAt(q, height: 0)
    }

    /// Drag clip matching `controller.js` (`kA` grab blend: `stretchAt` upper body + extended front paws clutching target + walking hind legs!).
    private static func evalDrag(_ q: Double) -> CatPose {
        var walk = evalWalk(q)
        let grip = evalStretchAt(q, height: 2.0)

        walk.pelvis.x = mix(walk.pelvis.x, grip.pelvis.x, 0.85)
        walk.pelvis.y = mix(walk.pelvis.y, grip.pelvis.y, 0.85)
        walk.pelvis.z = mix(walk.pelvis.z, grip.pelvis.z, 0.85)
        walk.chest.x = mix(walk.chest.x, grip.chest.x, 0.90)
        walk.chest.y = mix(walk.chest.y, grip.chest.y, 0.90)
        walk.chest.z = mix(walk.chest.z, grip.chest.z, 0.90)
        walk.head.x = mix(walk.head.x, grip.head.x, 0.90)
        walk.head.y = mix(walk.head.y, grip.head.y, 0.90)
        walk.head.z = mix(walk.head.z, grip.head.z, 0.90)
        walk.head.pitch = mix(walk.head.pitch, grip.head.pitch, 0.90)
        walk.head.roll = mix(walk.head.roll, grip.head.roll, 0.90)
        walk.earL = grip.earL
        walk.earR = grip.earR
        walk.tail.lift = mix(walk.tail.lift, grip.tail.lift, 0.90)
        walk.tail.curlUp = mix(walk.tail.curlUp, grip.tail.curlUp, 0.90)
        walk.legFL = grip.legFL
        walk.legFR = grip.legFR
        walk.legBL.z -= 5.0
        walk.legBR.z -= 5.0
        return walk
    }

    /// Seamless hold-to-drag evaluator: smoothly brings the second front paw onto the target (`twoPawBlend: 0 -> 1`)
    /// so every drag immediately becomes a cute two-paw clutch, then layers an unmistakable "heavy-haul" effort posture
    /// (lowered haunches, airplane ears, braced tail) as `pullEffort` ramps up around ~180-200 pt/s!
    public static func evaluateSchemeADrag(
        progress rawQ: Double,
        yaw: Double,
        side: Double,
        fastBlend rawTwoPaw: Double,
        pullEffort rawEffort: Double,
        ambientTime: Double
    ) -> CatPose {
        let q = frac(rawQ)
        let twoPawWeight = clamp(rawTwoPaw, 0.0, 1.0)
        let effort = clamp(rawEffort, 0.0, 1.0)

        // 1. Brief smooth handoff from single-paw hold into two-paw clutch
        let twoPaw = evalDrag(q)
        var blended: CatPose
        if twoPawWeight < 0.995 {
            let holdBase = evaluatePawHold(side: side, yaw: yaw, ambientTime: ambientTime)
            blended = CatPose.lerp(holdBase, twoPaw, t: ss(0.0, 1.0, twoPawWeight))
        } else {
            blended = twoPaw
        }

        // 2. Clearly visible "hauling effort" boost (triggered smoothly around ~180-200 pt/s):
        //    lowered haunches, taut low chest, cute airplane ears, and braced tail!
        if effort > 0.01 {
            blended.pelvis.y -= 3.8 * effort
            blended.pelvis.z -= 3.0 * effort
            blended.chest.y -= 2.2 * effort
            blended.head.y -= 2.6 * effort
            blended.head.z -= 1.0 * effort
            blended.head.pitch -= 4.0 * deg * effort
            blended.earL.pitch += 14.0 * deg * effort
            blended.earR.pitch += 14.0 * deg * effort
            blended.earL.splay += 14.0 * deg * effort
            blended.earR.splay += 14.0 * deg * effort
            blended.tail.lift += 10.0 * deg * effort
            blended.tail.curlUp -= 14.0 * deg * effort
            blended.root.squash = mix(blended.root.squash, 0.94, effort)
        }
        return blended
    }

    // MARK: - 14b. Grooming: Wash Face (Lick Paw -> Comb Behind Ear -> Wipe Cheek) & Lick Paw

    /// Realistic 2-stage cat face wash with clear 3/4 silhouette readability:
    /// 1) Lift camera-facing paw out in front of the muzzle and lick it twice (`t = 0.08...0.40`)
    /// 2) Arc the paw HIGH up behind the ear (breaking silhouette), fold the ear slightly as the
    ///    curled paw combs forward-down over the ear & cheek twice (`t = 0.40...0.88`), then lower cleanly!
    private static func evalWash(_ t: Double, yaw: Double) -> CatPose {
        var p = evalSit(t * 0.22)
        let side = yaw < 0 ? 1.0 : -1.0
        let active = ss(0.0, 0.10, t) * (1.0 - ss(0.89, 1.0, t))
        guard active > 0.0005 else { return p }

        // Smooth transition from Stage 1 (licking paw) to Stage 2 (combing behind ear -> cheek)
        let combBlend = ss(0.37, 0.44, t)
        let lickWeight = active * (1.0 - combBlend)
        let combWeight = active * combBlend

        // Stage 1: two crisp licks on the raised paw (`t = 0.12...0.39`)
        let lick1 = bump(t, 0.18, 0.065)
        let lick2 = bump(t, 0.31, 0.065)
        let lickPulse = max(lick1, lick2)

        // Stage 2: two big circular behind-ear -> over-ear -> cheek -> muzzle strokes (`t = 0.41...0.89`)
        let strokeIdx: Double
        let u: Double
        if t < 0.65 {
            strokeIdx = 0.0
            u = clamp((t - 0.41) / 0.24, 0.0, 1.0)
        } else {
            strokeIdx = 1.0
            u = clamp((t - 0.65) / 0.24, 0.0, 1.0)
        }

        // Smooth circular orbit angle `theta` for the ear-comb loop:
        // u = 0.00: front-lower chin `(x: 7, y: 34, z: 30)`
        // u = 0.35: HIGH behind/beside ear `(x: 26, y: 61, z: 5)` — clearly breaks upper-side silhouette!
        // u = 0.62: sweeping FORWARD over ear/cheek `(x: 16, y: 47, z: 22)`
        // u = 0.90: finishing down past whisker pad `(x: 6, y: 33, z: 31)`
        let upArc = ss(0.0, 0.36, u) * (1.0 - ss(0.38, 0.84, u))
        let frontSweep = ss(0.34, 0.86, u)
        let combBoost = strokeIdx > 0.5 ? 1.06 : 1.0

        // Stage 1 paw target: clearly held out in front of the muzzle so both curled paw & pink lick read!
        let lickPawX = side * (4.8 + 1.0 * lickPulse)
        let lickPawY = 34.5 + 3.0 * lickPulse
        let lickPawZ = 33.0 + 1.5 * lickPulse

        // Stage 2 paw target: stays inside the 2-bone IK reach (`< 34` from lifted shoulder) while breaking
        // the upper-side silhouette right behind the ear (`z = -4, x = 25 -> screenX ≈ +20.5`), then sweeps
        // smoothly forward-down over the ear & cheek!
        let combPawX = side * (
            mix(6.5, 25.0 * combBoost, upArc)
            + sin(frontSweep * .pi) * 6.5
        )
        let combPawY = mix(34.0, 56.0 * combBoost, upArc)
            + sin(frontSweep * .pi) * 7.5
        let combPawZ = mix(31.5, -3.5, upArc)
            + sin(frontSweep * .pi) * 4.0

        // Ear bends forward & slightly outward right as the paw sweeps over it (`u ≈ 0.34...0.66`)
        let earPress = combWeight * bump(u, 0.48, 0.19) * combBoost
        // Head gently nods & tilts into the combing stroke
        let wipeYield = combWeight * bump(u, 0.56, 0.24)

        // Keep face turned nicely 3/4 toward the viewer so both eyes, pink mouth & ear-comb are clearly visible!
        let baseYaw = mix(p.head.yaw, 0.0, active)
        let baseRoll = mix(p.head.roll, 0.0, active)
        let basePitch = mix(p.head.pitch, 0.0, active)

        let lickHeadYaw = side * 0.36
        let combHeadYaw = side * (0.22 - 0.12 * upArc + 0.14 * wipeYield)
        p.head.yaw = baseYaw + lickHeadYaw * lickWeight + combHeadYaw * combWeight

        // Gentle head tilt INTO the grooming paw (`head.roll < 0` tilts top-of-head toward `+X`)
        let lickHeadRoll = -side * (0.07 + 0.04 * lickPulse)
        let combHeadRoll = -side * (0.14 + 0.16 * earPress + 0.08 * upArc)
        p.head.roll = baseRoll + lickHeadRoll * lickWeight + combHeadRoll * combWeight

        // Moderate pitch so mouth stays clearly visible during licking and head tilts naturally into comb!
        let lickHeadPitch = 0.14 + 0.11 * lickPulse
        let combHeadPitch = 0.08 + 0.16 * wipeYield - 0.05 * upArc
        p.head.pitch = basePitch + lickHeadPitch * lickWeight + combHeadPitch * combWeight

        p.head.y -= (2.4 + 1.6 * lickPulse) * lickWeight + (3.8 + 2.4 * wipeYield) * combWeight
        p.head.z += 2.6 * lickWeight + (1.4 + 1.4 * wipeYield) * combWeight

        // Lift shoulder slightly as paw reaches behind ear (like a real cat) so IK never clamps!
        p.chest.y += 4.2 * upArc * combWeight
        p.chest.roll += -side * (0.06 + 0.08 * upArc + 0.04 * wipeYield) * combWeight

        // Grooming-side ear visibly folds forward & slightly outward as the paw combs over it, then springs back!
        if side > 0 {
            p.earL.pitch -= 0.38 * earPress
            p.earL.splay += 0.28 * earPress
        } else {
            p.earR.pitch -= 0.38 * earPress
            p.earR.splay += 0.28 * earPress
        }

        // Happy curved eyes throughout; cute pink open mouth/lick pulse during Stage 1!
        p.eyes.open *= 1.0 - 0.96 * active
        p.eyes.happy = active
        p.mouth.open = lickWeight * lickPulse * 0.68

        // Blend paw smoothly: sit floor -> front lick -> behind-ear comb loop -> sit floor
        let targetPawX = mix(lickPawX, combPawX, combBlend)
        let targetPawY = mix(lickPawY, combPawY, combBlend)
        let targetPawZ = mix(lickPawZ, combPawZ, combBlend)

        var paw = side > 0 ? p.legFL : p.legFR
        paw.x = mix(paw.x, targetPawX, active)
        paw.y = mix(paw.y, targetPawY, active)
        paw.z = mix(paw.z, targetPawZ, active)
        paw.curl = active * mix(0.75, 0.88, combBlend)
        if side > 0 { p.legFL = paw } else { p.legFR = paw }

        // Keep supporting front paw planted cleanly
        if side > 0 {
            p.legFR.x = mix(p.legFR.x, -8.5, active)
        } else {
            p.legFL.x = mix(p.legFL.x, 8.5, active)
        }

        // Gentle contented tail sway
        p.tail.curlSide += 0.16 * active * sinTau(t * 1.5)
        return p
    }

    private static func evalLick(_ t: Double, yaw: Double) -> CatPose {
        var p = evalSit(t * 0.35)
        let lift = win(t, 0, 1, 0.19)
        let stroke = 0.5 - 0.5 * cosTau(t * 4)
        let side = yaw < 0 ? 1.0 : -1.0
        p.head.yaw = mix(p.head.yaw, side * 0.22, lift)
        p.head.roll = mix(p.head.roll, -side * 0.12, lift)
        p.head.pitch += lift * (0.36 + 0.14 * stroke)
        p.head.y -= lift * (6.5 + 2.2 * stroke)
        p.eyes.open *= 1 - 0.98 * lift
        p.eyes.happy = lift
        p.mouth.open = lift * stroke * 0.60
        var paw = side > 0 ? p.legFL : p.legFR
        paw.x = side * mix(7.5, 6.2, lift)
        paw.y = lift * (31.0 + 2.2 * stroke)
        paw.z += lift * 9.5
        paw.curl = 0.80 * lift
        if side > 0 { p.legFL = paw } else { p.legFR = paw }
        return p
    }

    // MARK: - 15. Meow (`wA` + `f` / `scream` + `rA`)

    public static func meowEnvelope(_ q: Double) -> Double {
        ss(0.03, 0.17, q) * (1.0 - ss(0.72, 0.95, q)) - 0.16 * bump(q, 0.03, 0.05)
    }

    /// Layers expressive meow facial/posture animation and speech bubble onto any base pose (`scream` in `clips.js`).
    public static func applyScream(_ pose: inout CatPose, env rawEnv: Double, loudness: Double, clockSec: Double) {
        let c = rawEnv * (0.6 + 0.4 * loudness)
        let clamped = clamp(rawEnv)
        let posLoud = max(0.0, rawEnv) * loudness

        pose.pelvis.y += -1.5 * c
        pose.chest.y += 3.0 * c
        pose.chest.z += 1.5 * c
        pose.head.y += 6.0 * c
        pose.head.z += 3.0 * c
        pose.head.pitch += -19.0 * deg * c
        pose.earL.pitch += 20.0 * deg * c
        pose.earL.splay += 16.0 * deg * c
        pose.earR.pitch += 20.0 * deg * c
        pose.earR.splay += 16.0 * deg * c
        pose.tail.lift += 16.0 * deg * c
        pose.tail.curlUp += -22.0 * deg * c

        pose.mouth.open = max(pose.mouth.open, clamped * (0.62 + 0.38 * loudness) * (1.0 + 0.07 * sin(clockSec * 41.0)))
        pose.head.x += 0.5 * posLoud * sin(clockSec * 67.0)
        pose.head.roll += 1.6 * deg * posLoud * sin(clockSec * 53.0)
        pose.eyes.happy = max(pose.eyes.happy, ss(0.3, 0.7, rawEnv))
        pose.fx.meow = max(pose.fx.meow, clamped)
        pose.fx.loud = loudness
        pose.fx.boil = Double(Int(floor(clockSec * 7.0)) % 3)
    }

    private static func evalMeow(_ q: Double) -> CatPose {
        var v = idleZero
        applyScream(&v, env: meowEnvelope(q), loudness: 1.0, clockSec: q * 1.1)
        return v
    }

    // MARK: - 16. Roll (`Y` + `l`, plus interactive scroll curl helper)

    private static let rollBase: CatPose = {
        var p = CatPose.rest()
        p.root.pivotY = 22
        p.pelvis = .init(x: 0, y: 18, z: -10, roll: 0)
        p.chest = .init(x: 0, y: 26, z: 0, roll: 0)
        p.head = .init(x: 0, y: 21, z: 14, yaw: 0, pitch: 32.0 * deg, roll: 0)
        p.legFL = .init(x: 7, y: 3, z: 6, curl: 1)
        p.legFR = .init(x: -7, y: 3, z: 6, curl: 1)
        p.legBL = .init(x: 9, y: 2, z: -2, curl: 1)
        p.legBR = .init(x: -9, y: 2, z: -2, curl: 1)
        p.tail.lift = -115.0 * deg
        p.tail.curlUp = -120.0 * deg
        p.tail.ground = 0
        return p
    }()

    private static func evalRollCycle(_ q: Double) -> CatPose {
        var v = rollBase
        let c = tau * q
        v.root.pitch = c
        let a = pow(0.5 + 0.5 * cos(c - 130.0 * deg), 1.5)
        let earP = (10.0 + 85.0 * a) * deg
        v.earL.pitch = earP
        v.earR.pitch = earP
        v.root.y = 2.0 * a
        v.shadow.scale = 1.0 - 0.06 * a
        return v
    }

    /// Evaluates continuous scroll-driven 3D roll with smooth curl-in/out between standing and `rollBase`.
    public static func evaluateRoll(angle: Double, curl rawCurl: Double, landingBounce: Double = 0) -> CatPose {
        let curl = clamp(rawCurl, 0.0, 1.0)
        let q = frac(angle / tau)
        let rolled = evalRollCycle(q)
        if curl >= 0.995 { return rolled }

        var base = idleZero
        if landingBounce > 0.01 {
            let b = sin(min(1.0, landingBounce) * .pi)
            base.root.squash = 1.0 - 0.05 * b
            base.tail.lift = mix(base.tail.lift, 16.0 * deg, b)
            base.tail.curlUp = mix(base.tail.curlUp, 18.0 * deg, b)
        }
        return CatPose.lerp(base, rolled, t: ss(0.0, 1.0, curl))
    }
}

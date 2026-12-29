import CoreGraphics
import Foundation

/// All three coats use identical geometry, including the muzzle and the ear lining.
struct FrenchiePalette: Sendable {
    let base: CatPalette
    let innerEar: CGColor
    let muzzle: CGColor
    let nose: CGColor
    let openMouth: CGColor
    let glint: CGColor?

    private init(fur: UInt32, shade: UInt32, ear: UInt32, muzzle: UInt32, nose: UInt32,
                 eye: UInt32, pupil: UInt32, lid: UInt32, openMouth: UInt32? = nil, glint: UInt32? = nil) {
        base = CatPalette(fur: CatPalette.hex(fur), rim: CatPalette.hex(shade),
                          eye: CatPalette.hex(eye), lid: CatPalette.hex(lid), pupil: CatPalette.hex(pupil),
                          spinLight: (255, 255, 255), spinDark: (147, 98, 62),
                          stripe: nil, mouth: CatPalette.hex(0x823836), sticker: CatPalette.hex(0xFFFFFF))
        innerEar = CatPalette.hex(ear)
        self.muzzle = CatPalette.hex(muzzle)
        self.nose = CatPalette.hex(nose)
        self.openMouth = CatPalette.hex(openMouth ?? lid)
        self.glint = glint.map { CatPalette.hex($0) }
    }

    private static let puppy = Self(fur: 0xE39A51, shade: 0xCE8446, ear: 0xF8E6CE,
                                    muzzle: 0x94633D, nose: 0x34251C,
                                    eye: 0xFFEACA, pupil: 0x301B10, lid: 0x392115)
    private static let white = Self(fur: 0xF5EFE7, shade: 0xDCCEC4, ear: 0xE3B7BC,
                                    muzzle: 0xCFBEB7, nose: 0x392E32,
                                    eye: 0xD8C9C3, pupil: 0x1E1A1E, lid: 0x493A3B, glint: 0xFFF9F4)
    private static let black = Self(fur: 0x353339, shade: 0x232227, ear: 0x938494,
                                    muzzle: 0x212026, nose: 0x0B0A0E,
                                    eye: 0x8A8792, pupil: 0x100F15, lid: 0xC7BDCA, openMouth: 0x0B0A0E, glint: 0xE8E4EF)

    static func colors(for coat: FrenchieCoat) -> Self {
        switch coat {
        case .puppy: return puppy
        case .white: return white
        case .black: return black
        }
    }
}

/// Articulated sticker for every puppy pose. Each cubic contour has corresponding
/// control points in the front, profile and rear views. The body and head can
/// turn independently, and near and far limbs follow different arcs.
struct FrenchieSticker {
    private typealias Curve = [Double]
    private struct Turn {
        let side: Double
        let forward: Double
        var rear: Bool { forward < 0 }

        init(_ angle: Double) {
            side = abs(sin(angle))
            forward = cos(angle)
        }

        func mix(_ front: Double, _ profile: Double, _ back: Double) -> Double {
            let end = rear ? back : front
            return end + (profile - end) * side * side
        }

        // Preserve the nearer limb's lateral offset until the body turns in profile.
        func project(_ front: Curve, _ profile: Curve, _ back: Curve,
                     lateral: Double = 0, origin: Double = 674.5) -> Curve {
            let end = rear ? back : front
            precondition(end.count == profile.count)
            let center = rear ? 1096.5 : 251.5
            let shift = lateral * (forward - (rear ? -1 : 1) * (1 - side))
            var result = end
            for i in stride(from: 0, to: end.count, by: 2) {
                let x = end[i] - center
                result[i] = x + (profile[i] - origin - x) * side + shift
                result[i + 1] += (profile[i + 1] - end[i + 1]) * side * side
            }
            return result
        }
    }

    private let pose: CatPose
    private let palette: CatPalette
    private let body: Turn
    private let head: Turn
    private let mirrored: Bool
    private let headMirrored: Bool
    private var sit: Double { pose.seatedWeight }
    private var sign: Double { mirrored ? -1 : 1 }
    private var transform = CGAffineTransform.identity
    private var layers: [(CGPath, CGColor)] = []
    private var silhouettes: [CGPath] = []
    private var fur: CGColor { palette.fur }
    private var shade: CGColor { palette.rim }
    private let colors: FrenchiePalette

    private init(_ pose: CatPose, _ colors: FrenchiePalette) {
        self.pose = pose
        self.colors = colors
        self.palette = colors.base
        body = Turn(pose.root.yaw)
        let gaze = pose.root.yaw + (pose.head.yaw - 0.47 * pose.seatedWeight)
        head = Turn(gaze)
        headMirrored = sin(gaze) < 0
        mirrored = sin(pose.root.yaw) < 0
    }

    static func draw(in ctx: CGContext, pose: CatPose,
                     options: CatRenderer.RenderOptions) -> Double {
        var sticker = Self(pose, .colors(for: options.frenchieCoat))
        return sticker.render(in: ctx, options: options)
    }

    private func mirror(_ curve: Curve, around center: Double) -> Curve {
        var result = curve
        for i in stride(from: 0, to: curve.count, by: 2) { result[i] = 2 * center - curve[i] }
        return result
    }

    private mutating func paint(_ curve: Curve, _ color: CGColor, outline: Bool = false) {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: curve[0], y: curve[1]), transform: transform)
        for i in stride(from: 2, to: curve.count, by: 6) {
            path.addCurve(to: CGPoint(x: curve[i + 4], y: curve[i + 5]),
                          control1: CGPoint(x: curve[i], y: curve[i + 1]),
                          control2: CGPoint(x: curve[i + 2], y: curve[i + 3]), transform: transform)
        }
        path.closeSubpath()
        layers.append((path, color))
        if outline { silhouettes.append(path) }
    }

    private mutating func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double,
                               _ color: CGColor, outline: Bool = false) {
        let rect = CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry)
        let path = CGPath(ellipseIn: rect, transform: &transform)
        layers.append((path, color))
        if outline { silhouettes.append(path) }
    }

    private mutating func render(in ctx: CGContext, options: CatRenderer.RenderOptions) -> Double {
        // Local design units use a shared ground plane just below the torso.
        let scale = 1.0 / 4.5
        ctx.scaleBy(x: mirrored ? -scale : scale, y: scale)
        ctx.translateBy(x: 0, y: -583)
        if options.showShadow {
            let rx = (body.mix(167, 172, 167) + 42 * body.side * (1 - sit)) * pose.shadow.scale
            ctx.setFillColor(CatPalette.hex(0x070300, alpha: 0.30 * pose.shadow.alpha))
            ctx.fillEllipse(in: CGRect(x: -rx - 32 * body.side * sit, y: 524 + 4 * body.side, width: 2 * rx, height: 116 + body.side * 5))
        }

        let width: Double = options.proportion == .slim ? 0.86 : options.proportion == .classic ? 0.94 : 1
        let root = pose.root
        let squash = min(2, max(0.4, root.squash))
        let rotation = root.pitch - sign * root.roll
        let pivot = 583 - max(22, root.pivotY) * 4.5
        let base = CGAffineTransform(translationX: sign * root.x * 4.5, y: pivot + root.z * 1.35)
            .rotated(by: rotation)
            .scaledBy(x: 1 / sqrt(squash), y: squash)
            .translatedBy(x: 0, y: -pivot)
        let bodyTransform = base.scaledBy(x: width, y: 1)
        transform = bodyTransform
        drawBody()

        let faceWidth: Double
        switch options.face {
        case .natural: faceWidth = 1
        case .pointed: faceWidth = 0.91
        case .round: faceWidth = 1
        case .bun: faceWidth = 1.08
        }
        // Keep the head rigid through gait compression. Only the neck height,
        // gaze and tilt follow the clip, including during a blended sit/stand.
        let h = pose.head
        let dx = (h.z * 4.5 + 13.5) * body.side + sign * h.x * (3 + (1 - sit) * body.forward)
        let pitch = h.pitch + 0.04 * sit
        let dy = min(140, (62.58 - h.y) * 3.4 + pitch * 36 + (1 - sit) * 5)
        let tilt = sign * (0.15 * sit - h.roll) + head.side * pitch * 0.55
        let facing = mirrored == headMirrored ? 1.0 : -1.0
        transform = base.translatedBy(x: dx, y: 337 + dy)
            .rotated(by: tilt)
            .scaledBy(x: facing * faceWidth * (0.5 + 0.5 * width), y: 1)
            .translatedBy(x: 0, y: -337)
        drawHead()
        if body.rear {
            // In a rear view the bobtail is closer than the back of the head.
            transform = bodyTransform
            drawTailCurl()
        }

        // A tumbling puppy lands on its back or ears instead of its paws.
        let bounds = silhouettes.reduce(CGRect.null) { $0.union($1.boundingBoxOfPath) }
        let contact = min(1, abs(rotation) * 1.5)
        let lift = contact * (606 - bounds.maxY) - root.y * 4.5
        ctx.translateBy(x: 0, y: lift)
        if options.stickerOutlineScale > 0.01 {
            ctx.setStrokeColor(palette.sticker)
            ctx.setLineJoin(.round)
            ctx.setLineWidth(32 * options.stickerOutlineScale)
            for path in silhouettes { ctx.addPath(path) }
            ctx.strokePath()
        }
        for (path, color) in layers {
            ctx.setFillColor(color)
            ctx.addPath(path)
            ctx.fillPath()
        }
        // Return the top of the white border in rig units for overhead effects.
        return (bounds.minY + lift - 583 - 16 * options.stickerOutlineScale) * scale
    }

    // Each moving contour uses the same cubic knots as its seated counterpart.
    // Interpolating those knots keeps one silhouette even half way through a step.
    private func settle(_ moving: @autoclosure () -> Curve, into target: @autoclosure () -> Curve) -> Curve {
        if sit == 1 { return target() }
        let start = moving()
        if sit == 0 { return start }
        let seated = target()
        precondition(start.count == seated.count)
        return zip(start, seated).map { $0 + ($1 - $0) * sit }
    }

    private func joint(_ joint: CatPose.TorsoJoint) -> CGPoint {
        CGPoint(x: 4.5 * (sign * joint.x * body.forward + joint.z * body.side),
                y: min(515, 568 - 4.35 * joint.y))
    }

    private func limb(front: Bool, near: Bool) -> Curve {
        let left = near == mirrored
        let leg = front ? (left ? pose.legFL : pose.legFR) : (left ? pose.legBL : pose.legBR)
        let side = near ? -1.0 : 1.0
        let shoulder = joint(front ? pose.chest : pose.pelvis)
        let x = shoulder.x + side * body.forward * (front ? 57 : 64)
        let y = shoulder.y + (near ? 13 : -13) * body.side
        let depth = leg.z * body.forward - sign * leg.x * body.side
        let px = sign * leg.x * (6.2 - min(1.7, max(0, leg.y * 0.05))) * body.forward + leg.z * 4.5 * body.side
        let py = 570 - 4.5 * leg.y + depth * 1.35
        let knee = (x + px) * 0.5 + (front ? -1 : 1) * body.side * (13 + 9 * leg.curl)
        let mid = (y + py) * 0.5
        // The far leg's contour winds the other way round the paw.
        let d = -side
        if front {
            // Rotate the forearm towards the target as it lifts above the elbow.
            // This keeps the mitten round even when the wrist is above the head.
            let reach = min(1, max(0, (95 - (py - y)) / 67))
            if reach > 0 {
                let length = hypot(px - x, py - y)
                let lifted: Curve = [-34*d,0, -42*d,35,-24*d,length-36,-28*d,length-12,
                                     -37*d,length+10,-29*d,length+27,0,length+27,
                                     29*d,length+27,37*d,length+10,28*d,length-12,
                                     24*d,length-36,42*d,35,34*d,0,
                                     36*d,-43,-36*d,-43,-34*d,0]
                let angle = atan2(x - px, py - y)
                var points = lifted
                for i in stride(from: 0, to: lifted.count, by: 2) {
                    points[i] = x + cos(angle) * lifted[i] - sin(angle) * lifted[i+1]
                    points[i+1] = y + sin(angle) * lifted[i] + cos(angle) * lifted[i+1]
                }
                if reach == 1 { return points }
                let planted = foreleg(x, y, px, py, knee, mid, d)
                return zip(planted, points).map { $0 + ($1 - $0) * reach }
            }
            return foreleg(x, y, px, py, knee, mid, d)
        }
        return [x,y-48, x-72*d,y-50,knee-56*d,mid,px-28*d,py-9,
                px-42*d,py+23,px-10*d,py+23,px+19*d,py+20,
                px+48*d,py+18,px+37*d,py-5,px+23*d,py-11,
                knee+50*d,mid,x+62*d,y-42,x,y-48]
    }

    private func foreleg(_ x: Double, _ y: Double, _ px: Double, _ py: Double,
                         _ knee: Double, _ mid: Double, _ d: Double) -> Curve {
        return [x-35*d,y, knee-38*d,mid,px-25*d,py-30,px-28*d,py-9,
                    px-38*d,py+13,px-23*d,py+23,px+5*d,py+21,
                    px+40*d,py+21,px+37*d,py+3,px+25*d,py-12,
                    px+18*d,py-35,knee+38*d,mid,x+35*d,y,
                    x+38*d,y-40,x-34*d,y-45,x-35*d,y]
    }

    private func torso(underside: Bool) -> Curve {
        let hip = joint(pose.pelvis), shoulder = joint(pose.chest)
        let x = (hip.x + shoulder.x) * 0.5
        let top = min(hip.y, shoulder.y) - 93
        let low = min(589, (hip.y + shoulder.y) * 0.5 + 95) - (underside ? 0 : 19)
        let radius = 107 - 18 * body.side
        let l = hip.x - radius, r = shoulder.x + radius
        let ly = hip.y + 5, ry = shoulder.y + 5
        return [x,top, l+33,top,l,ly-62,l,ly,
                l,ly+65,l+43,low,x,low,
                r-43,low,r,ry+65,r,ry,
                r,ry-67,r-30,top,x,top]
    }

    private var tailPosition: CGPoint {
        let t = body
        let hip = joint(pose.pelvis)
        let wag = 18 * (pose.tail.side - 2.35) + 9 * (pose.tail.curlSide + 2.264)
        let movingX = hip.x - 94 * t.side + 17 * sin(pose.tail.side) * t.forward
        let movingY = hip.y - 19 - 30 * sin(pose.tail.lift) + 72 * max(0, -t.forward)
        let tailX = movingX * (1 - sit) + (-178 * t.side + wag * t.forward) * sit
        let tailY = movingY * (1 - sit) + (548 - 31 * t.side - 15 * pose.tail.curlUp) * sit
        return CGPoint(x: tailX, y: tailY)
    }

    private mutating func drawBody() {
        let t = body
        if t.side > 0.25 {
            let tail = tailPosition
            oval(tail.x, tail.y, 22, 25, shade, outline: true)
        }

        // Haunches and feet sit behind the forelegs. The far paw recedes inside
        // the body in profile, then emerges on the other side on the way back.
        let haunch: Curve = [181,445, 127,446,103,502,136,543, 116,563,126,581,169,572,
                             194,567,206,526,210,496, 213,462,204,445,181,445]
        let rear: Curve = [1168,461, 1138,472,1140,554,1160,590, 1167,617,1185,613,1218,591,
                           1232,582,1232,572,1218,560, 1238,521,1226,461,1168,461]
        let tucked: Curve = [594,466, 628,465,653,515,635,546, 638,564,627,567,594,571,
                             565,573,555,554,549,533, 542,499,549,474,594,466]
        let near: Curve = [572,469, 487,466,481,549,528,585, 522,610,553,603,609,611,
                           661,616,652,580,631,578, 655,526,634,480,572,469]
        let legFar = settle(limb(front: false, near: false), into:
            t.project(mirror(haunch, around: 251.5), tucked, mirror(rear, around: 1096.5), lateral: 92))
        let legNear = settle(limb(front: false, near: true), into:
            t.project(haunch, near, rear, lateral: -92))
        let haunchColor = t.rear ? fur : blend(shade, fur, min(1, t.side * 2))
        paint(legFar, blend(shade, haunchColor, sit), outline: true)
        paint(legNear, blend(t.rear ? fur : shade, haunchColor, sit), outline: true)

        let frontLeg: Curve = [143,447, 132,492,159,535,165,570, 151,593,161,606,191,604,
                               230,603,214,570,214,526, 215,477,204,436,180,433, 160,430,149,436,143,447]
        let profileLeg: Curve = [663,507, 659,533,673,575,685,599, 692,615,737,615,741,601,
                                 746,587,733,581,728,578, 725,556,733,523,738,488, 712,475,677,475,663,507]
        let hiddenLeg: Curve = [1123,456, 1116,486,1125,533,1129,544, 1120,566,1143,580,1167,570,
                                1196,561,1176,532,1181,504, 1189,467,1184,437,1160,431, 1140,430,1126,443,1123,456]
        let farProfile: Curve = [766,469, 765,507,758,530,761,546, 782,555,777,579,749,577,
                                 713,581,723,554,706,519, 687,490,682,472,712,448, 737,434,758,448,766,469]
        let farLeg = settle(limb(front: true, near: false), into:
            t.project(mirror(frontLeg, around: 251.5), farProfile, mirror(hiddenLeg, around: 1096.5), lateral: 64))
        let nearLeg = settle(limb(front: true, near: true), into:
            t.project(frontLeg, profileLeg, hiddenLeg, lateral: -64))
        paint(farLeg, blend(fur, shade, min(1, 1.5 * t.side)), outline: true)
        paint(nearLeg, t.rear ? blend(fur, shade, min(1, -t.forward * 2)) : fur, outline: true)

        // Lower belly, including the narrow shaded strip above the feet.
        let belly = settle(torso(underside: true), into: t.project(
            [251,363, 156,363,135,438,143,486, 154,540,199,566,251,566,
             304,566,349,540,360,486, 368,438,347,363,251,363],
            [689,317, 653,358,506,421,502,510, 492,566,535,595,618,581,
             681,575,744,535,770,473, 787,397,764,327,689,317],
            [1096,325, 1034,335,990,390,987,477, 971,565,1000,622,1096,605,
             1193,622,1222,565,1206,477, 1203,390,1159,335,1096,325]))
        paint(belly, shade, outline: true)
        let chest = settle(torso(underside: false), into: t.project(
            [251,335, 179,329,134,396,140,481, 150,514,226,538,251,538,
             277,538,353,514,363,481, 369,396,324,329,251,335],
            [687,318, 616,335,612,371,589,382, 516,429,481,503,506,558,
             556,533,614,547,650,542, 752,538,789,501,787,394],
            [1096,327, 1023,329,992,397,987,471, 933,535,1006,614,1096,594,
             1187,614,1260,535,1206,471, 1201,397,1170,329,1096,327]))
        paint(chest, fur, outline: true)
        if !t.rear {
            if t.side < 0.65 {
                let tint = blend(fur, shade, t.side * 1.5)
                paint(farLeg, tint.copy(alpha: min(1, (0.65 - t.side) * 5)) ?? tint)
            }
            paint(nearLeg, fur)
        }
        drawHaunchDetails(near: legNear)
    }

    private func blend(_ a: CGColor, _ b: CGColor, _ f: Double) -> CGColor {
        guard let x = a.components, let y = b.components, x.count == 4, y.count == 4 else { return a }
        return CGColor(srgbRed: x[0] + (y[0] - x[0]) * f, green: x[1] + (y[1] - x[1]) * f,
                       blue: x[2] + (y[2] - x[2]) * f, alpha: 1)
    }

    private mutating func drawHaunchDetails(near: Curve) {
        let t = body
        if t.side > 0.25 {
            let lift = (t.side - 0.25) / 0.75
            paint(near, fur.copy(alpha: min(1, lift * 4)) ?? fur)
            let hip = joint(pose.pelvis)
            let x = hip.x - 64 * t.forward, y = hip.y + 13 * t.side
            let fold = settle([x,y-48, x+52,y-51,x+80,y+30,x+37,y+57,
                               x+68,y+22,x+46,y-40,x,y-48], into: t.project(
                [154,469, 175,469,191,495,173,524, 190,484,146,469,154,469],
                [578,489, 622,479,656,555,607,580, 649,548,619,495,578,489],
                [1164,434, 1183,442,1193,458,1199,481, 1188,462,1174,440,1164,434]))
            paint(fold, blend(fur, shade, lift))
        }
        if t.side > 0.75 && sit > 0 {
            let tint = blend(fur, shade, (t.side - 0.75) * 4)
            let edges: [Curve] = [
                [663,510, 656,525,662,549,675,567, 668,543,664,521,663,510],
                [738,504, 731,512,728,534,728,561, 730,542,735,519,738,504]
            ]
            for var line in edges {
                for i in stride(from: 0, to: line.count, by: 2) {
                    line[i] = (line[i] - 674.5) * t.side - 64 * t.forward
                }
                paint(line, tint.copy(alpha: sit) ?? tint)
            }
        }
        if t.rear {
            let back = max(0, -t.forward)
            let accent = blend(fur, shade, back)
            for side in [-1.0, 1.0] {
                let inner: Curve = [1013,430, 1000,441,994,460,987,475, 996,470,998,470,1000,468, 1004,452,1009,437,1013,430]
                let edge: Curve = [974,557, 973,566,980,576,987,579, 983,569,977,564,974,557]
                for detail in [inner, edge] {
                    var points = detail
                    for i in stride(from: 0, to: detail.count, by: 2) {
                        points[i] = (detail[i] - 1096.5) * side * back - 30 * t.side
                    }
                    paint(points, accent.copy(alpha: sit) ?? accent)
                }
            }
        }
    }

    private mutating func drawTailCurl() {
        let back = max(0, -body.forward)
        let tail = tailPosition
        let saved = transform
        transform = transform.translatedBy(x: tail.x, y: tail.y)
        oval(0, 0, 22 + 6 * back, 25 + 2 * back, blend(shade, fur, min(1, back * 2)), outline: true)
        paint([-11,-20, -39,-8,-35,31,-4,30, 20,30,33,4,23,-8,
               23,18,0,27,-15,19, -27,12,-22,-9,-11,-20], shade)
        transform = saved
    }

    private mutating func drawHead() {
        let t = head
        let skull = t.project(
            [251.5,222, 180,222,132,264,137,346, 121,421,174,444,215,440,
             238,450,265,450,288,440, 329,444,382,421,366,346, 371,264,323,222,251.5,222],
            [743,221, 667,225,645,287,627,350, 635,405,690,439,741,427,
             758,431,779,435,803,425, 847,420,863,377,849,318, 852,261,808,216,743,221],
            [1096.5,207, 1028,207,984,241,988,320, 974,379,1023,403,1058,420,
             1080,430,1113,430,1135,420, 1170,403,1219,379,1205,320, 1209,241,1165,207,1096.5,207],
            origin: 742)
        if !t.rear {
            let profile = settle(
                [682,410, 708,469,774,456,804,406, 779,378,712,375,682,410],
                into: [740,427, 746,441,767,451,781,456, 788,427,798,403,740,427])
            let neck = t.project(
                [147,410, 167,485,336,491,356,410, 325,385,166,382,147,410],
                profile, [], origin: 742)
            paint(neck, shade, outline: sit < 1)
        }
        drawEar(near: false)
        paint(skull, fur, outline: true)
        if t.side > 0.8 {
            let fold = t.project([152,303, 155,312,160,316,165,316, 158,312,154,307,152,303],
                                 [643,310, 638,324,650,332,669,330, 657,325,649,319,643,310],
                                 [993,300, 995,310,1001,313,1010,314, 1005,309,999,305,993,300], origin: 742)
            paint(fold, blend(fur, shade, (t.side - 0.8) * 5))
        }
        drawEar(near: true)
        if t.rear {
            let arc = t.project(
                [200,358, 215,345,288,345,303,358, 278,351,225,351,200,358],
                [660,353, 664,348,689,348,693,353, 683,351,673,351,660,353],
                [1057,360, 1074,345,1118,345,1136,360, 1110,353,1083,353,1057,360], origin: 742)
            let accent = blend(fur, shade, -t.forward)
            paint(arc, accent)
            for sign in [-1.0, 1.0] {
                let x = sign * -t.forward
                paint([90*x,390, 87*x,384,83*x,378,75*x,370,
                       82*x,373,87*x,377,94*x,383], accent)
            }
        }
        if !t.rear || t.side > 0.76 {
            drawEyes()
            drawMuzzle()
            if pose.spinner.alpha > 0.01 {
                for i in 0..<8 {
                    let angle = (Double(i) / 8 + pose.spinner.phase) * 2 * Double.pi
                    let color = blend(shade, palette.sticker, Double(i) / 7)
                    oval(60 * t.side + 21 * cos(angle), 267 + 21 * sin(angle), 6, 6,
                         color.copy(alpha: pose.spinner.alpha) ?? color)
                }
            }
        }
    }

    private mutating func drawEar(near: Bool) {
        let t = head
        let front: Curve = [137,315, 95,300,113,273,105,251, 78,173,119,126,161,163,
                            182,182,198,207,213,236, 204,277,176,319,137,315]
        let back: Curve = [988,303, 947,284,963,266,956,240, 931,163,965,123,1005,154,
                           1026,169,1042,195,1055,222, 1041,273,1020,307,988,303]
        let profile: Curve = near
            ? [655,325, 618,305,637,287,626,255, 605,177,636,142,678,173,
               703,191,717,214,734,238, 727,284,706,329,655,325]
            : [791,244, 796,196,787,155,773,146, 752,131,740,165,729,191,
               723,206,719,220,716,230, 740,235,764,242,791,244]
        // Reverse the rear knot order to keep the same winding through a turn.
        let rear = near ? mirror(back, around: 1096.5) : back
        let reverse = [18,16,14,12,10,8,6,4,2,0,22,20,18].flatMap { [rear[$0], rear[$0+1]] }
        let lateral = near ? -91.0 : 91.0
        let outer = t.project(near ? front : mirror(front, around: 251.5), profile, reverse,
                              lateral: lateral, origin: 742)
        let saved = transform
        let ear = near == headMirrored ? pose.earL : pose.earR
        let pivot = outer[0]
        transform = transform.translatedBy(x: pivot, y: 291)
            .rotated(by: (near ? -1 : 1) * min(0.39, ear.splay) * t.forward)
            .scaledBy(x: 1, y: 1 - 0.45 * min(0.84, ear.pitch))
            .translatedBy(x: -pivot, y: -291)
        let occlusion = min(1, t.side * t.side * t.side)
        paint(outer, near ? fur : blend(fur, shade, occlusion), outline: true)
        if t.forward > -0.32 {
            let inside: Curve = [141,297, 111,289,126,271,121,255, 97,193,111,152,144,171,
                                 163,181,178,216,175,248, 157,263,147,278,141,297]
            let innerProfile: Curve = near
                ? [655,302, 641,293,652,281,644,263, 617,185,651,157,682,198,
                   700,219,705,248,701,264, 670,276,689,319,655,302]
                : [785,225, 785,195,777,156,767,155, 756,153,754,192,761,213,
                   762,217,763,219,764,221, 771,223,778,224,785,225]
            let visibility = min(1, max(0, 1 + 3.125 * t.forward))
            if t.rear {
                var clipped = innerProfile
                for i in stride(from: 0, to: clipped.count, by: 2) {
                    let center = near ? -74.0 : 27.0
                    clipped[i] = (clipped[i] - 742 - center) * visibility + center - lateral * (1 - visibility) * 0.33
                }
                paint(clipped, blend(fur, colors.innerEar, visibility))
            } else {
                let inner = t.project(near ? inside : mirror(inside, around: 251.5), innerProfile,
                                      back, lateral: lateral, origin: 742)
                paint(inner, colors.innerEar)
            }
        }
        transform = saved
    }

    private mutating func drawEyes() {
        let t = head
        let blink = min(1, max(0, pose.eyes.open))
        for near in [false, true] {
            // Hide the far eye as it passes behind the muzzle in profile.
            let farEye = min((t.forward - 0.47) * 3.55, (t.forward - 0.59) * 7.5)
            let visibility = min(1, max(0, near ? 1 + t.forward * 2.65 : farEye))
            if visibility < 0.01 { continue }
            let center = (near ? -69 : 69) * t.forward + (near ? 51 : 69) * t.side
            let x = center + (headMirrored ? -1 : 1) * pose.eyes.lookX * 4
            let y = 336 - t.side * 2 + pose.eyes.lookY * 4
            let rx = (23.7 - 2.3 * t.side) * sqrt(visibility)
            if pose.eyes.dizzy > 0.5 {
                let path = CGMutablePath()
                for i in 0...36 {
                    let f = Double(i) / 36
                    let a = 4 * Double.pi * f + pose.eyes.phase
                    let p = CGPoint(x: x + rx * f * cos(a), y: y + rx * f * sin(a))
                    if i == 0 { path.move(to: p, transform: transform) }
                    else { path.addLine(to: p, transform: transform) }
                }
                layers.append((path.copy(strokingWithWidth: 6, lineCap: .round, lineJoin: .round, miterLimit: 1), palette.lid))
            } else if pose.eyes.happy > 0.5 {
                paint([x-rx,y+3, x-rx*0.45,y-18,x+rx*0.45,y-18,x+rx,y+3,
                       x+rx*0.38,y-6,x-rx*0.38,y-6,x-rx,y+3], palette.lid)
            } else if blink < 0.24 {
                paint([x-rx*0.8,y-4, x-rx*0.35,y+5,x+rx*0.35,y+5,x+rx*0.8,y-4,
                       x+rx*0.7,y+10,x-rx*0.7,y+10,x-rx*0.8,y-4], palette.lid)
            } else {
                oval(x, y, rx, 25.6 * blink * sqrt(visibility), palette.eye)
                let bias = near ? 2 + 2.8 * t.side : -2
                oval(x + bias * visibility, y + 0.7, rx * (0.765 - 0.04 * t.side), 20.1 * blink * sqrt(visibility), palette.pupil ?? palette.lid)
                if let glint = colors.glint {
                    let r = 4.6 * sqrt(visibility)
                    oval(x + bias * visibility - rx * 0.24, y - 6 * blink, r, r * blink, glint)
                }
            }
        }
    }

    private mutating func drawMuzzle() {
        let t = head
        let factor = max(0, 1 + min(0, t.forward) * 2.3)
        guard factor > 0.001 else { return }
        let muzzle: Curve = [251.5,335, 216,334,204,358,185,378, 160,408,184,436,217,425,
                             234,438,269,438,286,425, 319,436,343,408,318,378, 299,358,287,334,251.5,335]
        let side: Curve = [849,317, 833,320,822,338,805,367, 784,387,777,411,794,420,
                           808,430,831,427,850,407, 872,402,878,378,873,353, 868,333,863,316,849,317]
        let nose: Curve = [251.5,342.5, 233,342,221,354,236,366, 247,376,256,376,267,366, 282,354,270,342,251.5,342.5]
        let tip: Curve = [858,325, 847,327,839,340,849,346, 857,351,865,358,868,351, 874,339,868,324,858,325]
        func turn(_ front: Curve, _ profile: Curve) -> Curve {
            var points = front
            for i in stride(from: 0, to: front.count, by: 2) {
                let x = front[i] - 251.5
                let s = t.rear ? 1 : t.side * (0.35 + 0.65 * t.side)
                points[i] = 92 * (1 - factor) + factor * (x + (profile[i] - 742 - x) * s)
                points[i+1] += (profile[i+1] - front[i+1]) * s * s
                if t.rear { points[i+1] = 352 + (points[i+1] - 352) * sqrt(factor) }
            }
            return points
        }
        paint(turn(muzzle, side), colors.muzzle, outline: true)
        let open = min(1, max(pose.mouth.open, pose.eyes.happy * 0.5)) * factor
        if open > 0.05 {
            let x = 86 * t.side * (0.35 + 0.65 * t.side)
            let y = 408 - 11 * t.side
            oval(x, y, 31 * factor, 28 * open, colors.openMouth, outline: true)
            oval(x, y + 22 * open, 20 * factor, 26 * open, CatPalette.hex(0xF48D85), outline: true)
        }
        paint(turn(nose, tip), colors.nose, outline: true)
        if let glint = colors.glint {
            let shine = turn([239,353, 239,346,258,344,259,349, 258,353,246,351,239,353],
                             [850,337, 850,330,860,326,863,330, 863,333,855,332,850,337])
            paint(shine, blend(colors.nose, glint, 0.36))
        }
    }
}

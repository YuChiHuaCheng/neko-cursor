import Foundation
import CoreGraphics
import XCTest
@testable import CatCursorCore

final class NekoCursorTests: XCTestCase {
    private let origin = CGPoint(x: 240, y: 240)

    private func machine(_ personality: CatPersonality) -> CatStateMachine {
        var config = CatBehaviorConfig()
        config.personality = personality
        return CatStateMachine(initialPosition: origin, config: config)
    }

    private func play(_ cat: CatStateMachine, frames: Int) -> [CatClip] {
        (0..<frames).map { _ in cat.tick(dt: 1.0 / 60).clip }
    }

    func testThreeSilhouettesAndIndependentFace() {
        let sizes = CatProportion.allCases.map { CatRigSpec.ProportionMetrics.metrics(for: $0).bodyScale }
        XCTAssertEqual(CatProportion.allCases, [.slim, .classic, .round])
        for i in 1..<sizes.count { XCTAssertGreaterThan(sizes[i], sizes[i-1]) }
        let pose = CatAnimations.evaluate(clip: .idle, progress: 0.25, yaw: 0)
        for size in CatProportion.allCases {
            let sharp = CatRigSolver.solve(pose, proportion: size, face: .pointed)
            let bun = CatRigSolver.solve(pose, proportion: size, face: .bun)
            XCTAssertGreaterThan(bun.headAxisX.length, sharp.headAxisX.length)
            XCTAssertEqual(bun.chest.y, sharp.chest.y, accuracy: 0.01)
        }
    }

    func testRetiredOptionsKeepTheCoatAndFallBackToRound() {
        for old in ["plump", "mochi"] {
            let cat = CustomCatProfile(id: "old", name: "Old", furHex: "#123456", furLength: "long", proportion: old, faceShape: "bun")
            let data = try! JSONEncoder().encode(cat)
            var json = try! JSONSerialization.jsonObject(with: data) as! [String: Any]
            json["legLength"] = "short"
            let decoded = try! JSONDecoder().decode(CustomCatProfile.self, from: JSONSerialization.data(withJSONObject: json))
            XCTAssertEqual(decoded.resolvedProportion, .round)
            XCTAssertEqual(decoded.faceShape, "bun")
            XCTAssertEqual(decoded.furLength, "long")
            XCTAssertEqual(decoded.furHex, "#123456")
            let saved = try! JSONEncoder().encode(decoded)
            XCTAssertFalse(String(decoding: saved, as: UTF8.self).contains("legLength"))
        }
    }

    func testLongHairedRoundEyesRemainVisible() {
        // Use an unmistakable iris color to detect the ruff obscuring the face.
        let profile = CustomCatProfile(id: "eyes", name: "eyes", furHex: "#121212", eyeHex: "#00FF00")
        let rect = CGRect(x: 0, y: 0, width: 220, height: 220)
        let yaw = CatStateMachine.canonicalRestYaw
        let pose = CatAnimations.evaluate(clip: .sit, progress: 0.15, yaw: yaw)
        for face in CatFace.allCases {
            guard let ctx = CGContext(data: nil, width: 220, height: 220, bitsPerComponent: 8,
                bytesPerRow: 880, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue), let pixels = ctx.data else {
                return XCTFail("Could not create offscreen context")
            }
            CatRenderer.draw(in: ctx, rect: rect, pose: pose, yaw: yaw, pixelsPerUnit: 100,
                options: .init(customCoat: profile, proportion: .round, face: face, furLength: .long))
            let bytes = pixels.assumingMemoryBound(to: UInt8.self)
            var green = 0
            for i in stride(from: 0, to: 220 * 880, by: 4) {
                if bytes[i+1] > 180 && bytes[i] < 80 && bytes[i+2] < 80 { green += 1 }
            }
            XCTAssertGreaterThan(green, 20, face.rawValue)
        }
    }

    func testGroomingAlternatesAndCanBeInterrupted() {
        let cat = machine(.lively)
        XCTAssertTrue(play(cat, frames: 150).contains(.lick))
        cat.updatePointerTarget(CGPoint(x: 315, y: 230))
        XCTAssertNotEqual(cat.tick(dt: 1.0 / 60).clip, .lick)
        XCTAssertTrue(play(cat, frames: 230).contains(.wash))
        XCTAssertTrue(play(cat, frames: 660).contains(.sleep))
    }

    func testPersonalityAndEditingGateOnlyAutomaticReactions() {
        let calm = machine(.calm)
        let busy = machine(.lively)
        busy.editing = true
        for cat in [calm, busy] {
            let clips = play(cat, frames: 340)
            XCTAssertFalse(clips.contains(.lick) || clips.contains(.wash))
            for action in [CatClip.lick, .wash, .peek, .brake] {
                cat.triggerManualClip(action)
                XCTAssertEqual(cat.tick(dt: 1.0 / 60).clip, action)
            }
        }
        let gentle = machine(.gentle)
        XCTAssertFalse(play(gentle, frames: 120).contains(.lick))
        XCTAssertTrue(play(gentle, frames: 135).contains(.lick))
    }

    func testPeekAtScreenEdgeAndRespondToClick() {
        let cat = machine(.lively)
        cat.allowedBounds = CGRect(x: 30, y: 30, width: 500, height: 360)
        cat.updatePointerTarget(CGPoint(x: 10, y: 240))
        for _ in 0..<245 {
            if cat.tick(dt: 1.0 / 60).clip == .peek {
                cat.handleLeftClick()
                XCTAssertTrue(play(cat, frames: 30).contains(.leftPaw))
                return
            }
        }
        XCTFail("Expected an edge peek")
    }

    func testBrakeAfterRunOnly() {
        for personality in [CatPersonality.lively, .calm] {
            let cat = machine(personality)
            var clips = [CatClip]()
            for step in 1...30 {
                cat.updatePointerTarget(CGPoint(x: 240 + 16 * step, y: 240))
                clips.append(cat.tick(dt: 1.0 / 60).clip)
            }
            XCTAssertTrue(clips.contains(.run))
            XCTAssertEqual(play(cat, frames: 75).contains(.brake), personality == .lively)
        }
    }

    @MainActor
    func testCustomProfileOnLaunchHotReloadAndManualOverride() {
        let key = "NekoCursor-tests-" + UUID().uuidString
        let defaults = UserDefaults(suiteName: key)!
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(key + ".json")
        defer {
            defaults.removePersistentDomain(forName: key)
            try? FileManager.default.removeItem(at: file)
        }
        var profile = CustomCatProfile(id: "test", name: "团子", furHex: "#BADA55",
            furLength: "long", proportion: "round", faceShape: "bun", personality: "lively")
        CustomCoatStore.saveDocument(.init(activeCustomId: profile.id, profiles: [profile]), to: file)
        let app = AppSettings(defaults: defaults, customCoatsURL: file)
        XCTAssertEqual(app.activeCustomCoatID, profile.id)
        XCTAssertEqual(app.proportion, .round)
        XCTAssertEqual(app.face, .bun)
        XCTAssertEqual(app.personality, .lively)
        XCTAssertEqual(app.furLength, .long)
        app.selectBuiltInCoat(.black)
        let second = AppSettings(defaults: defaults, customCoatsURL: file)
        XCTAssertEqual(second.activeCustomCoatID, nil)
        profile.proportion = "slim"
        profile.faceShape = nil
        CustomCoatStore.saveDocument(.init(activeCustomId: profile.id, profiles: [profile]), to: file)
        second.reloadCustomCoatsFromDisk(syncActiveFromFile: true, from: file)
        XCTAssertEqual(second.proportion, .slim)
        XCTAssertEqual(second.face, .bun)
        XCTAssertEqual(second.activeCustomCoatID, profile.id)
    }
}

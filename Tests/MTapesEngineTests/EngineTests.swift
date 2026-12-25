import AVFoundation
import XCTest
@testable import MTapesEngine

final class EngineTests: XCTestCase {
    func testEvenPixels() {
        XCTAssertEqual(Geometry.evenPixels(1279.6), 1280)
        XCTAssertEqual(Geometry.evenPixels(1281), 1280)
        XCTAssertEqual(Geometry.evenPixels(1), 2)
    }

    func testProfilesAreOrdered() {
        XCTAssertLessThan(QualityProfile.light.videoQuality, QualityProfile.balanced.videoQuality)
        XCTAssertLessThan(QualityProfile.balanced.videoQuality, QualityProfile.max.videoQuality)
        XCTAssertEqual(QualityProfile.light.maxFPS, 30)
        XCTAssertEqual(QualityProfile.balanced.maxFPS, 60)
    }

    func testEventLogRoundTrip() throws {
        let events = [TapeEvent(t: 1.25, kind: "click", x: 10, y: 20, button: "left", source: "declared", label: "Sauvegarder"),
                      TapeEvent(t: 3, kind: "chapter", label: "Lancement")]
        XCTAssertEqual(try EventLog.decode(try EventLog.encode(events)), events)
    }

    func testPointerTrackRoundTrip() throws {
        let samples = [(t: 0.0, x: 1.5, y: 2.5), (t: 0.008, x: 3.0, y: 4.0)]
        let decoded = try XCTUnwrap(PointerTrack.decode(PointerTrack.encode(samples)))
        XCTAssertEqual(decoded.count, 2)
        XCTAssertEqual(decoded[1].x, 3.0)
        XCTAssertNil(PointerTrack.decode(Data("nope".utf8)))
    }

    func testClickDoubleClickAndDrag() {
        var d = ClickDetector()
        func tap(_ t: Double, _ x: Double = 100, _ y: Double = 100) -> [TapeEvent] {
            d.feed(.init(t: t, x: x, y: y, left: true, right: false)) + d.feed(.init(t: t + 0.05, x: x, y: y, left: false, right: false))
        }
        XCTAssertEqual(tap(1).map(\.kind), ["click"])
        XCTAssertEqual(tap(1.2).map(\.kind), ["doubleclick"])
        XCTAssertEqual(tap(3).map(\.kind), ["click"])          // trop tard pour un double-clic
        let down = d.feed(.init(t: 5, x: 0, y: 0, left: true, right: false))
        let up = d.feed(.init(t: 5.3, x: 200, y: 0, left: false, right: false))
        XCTAssertTrue(down.isEmpty)
        XCTAssertEqual(up.map(\.kind), ["drag"])
        let r1 = d.feed(.init(t: 7, x: 9, y: 9, left: false, right: true))
        let r2 = d.feed(.init(t: 7.1, x: 9, y: 9, left: false, right: false))
        XCTAssertTrue(r1.isEmpty)
        XCTAssertEqual(r2.map(\.kind), ["rightclick"])
    }

    func testPackageCreateAndMetaRoundTrip() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("mtapes-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let a = try TapePackage.create(in: dir, name: "Démo")
        let b = try TapePackage.create(in: dir, name: "Démo")
        XCTAssertEqual(a.url.lastPathComponent, "Démo.tape")
        XCTAssertEqual(b.url.lastPathComponent, "Démo 2.tape")
        let meta = TapeMeta(id: "x", name: "Démo", created: Date(timeIntervalSince1970: 1_700_000_000), origin: "cli", client: nil,
                            source: .init(kind: "display", displayID: 1, bounds: [0, 0, 1280, 800], scale: 2),
                            profile: "balanced", pixelFormat: "420v", codec: "hevc-main", maxFPS: 60, width: 2560, height: 1600,
                            durationSeconds: 12.5, firstFramePTS: 100, stats: .init())
        try a.writeMeta(meta)
        XCTAssertEqual(try a.readMeta(), meta)
    }

    func testDiskSpaceGuard() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("mtapes-disk-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        XCTAssertNoThrow(try Recorder.ensureDiskSpace(dir, minimum: 1))
        XCTAssertThrowsError(try Recorder.ensureDiskSpace(dir, minimum: Int64.max)) { error in
            guard case EngineError.diskLow = error else { return XCTFail("mauvaise erreur : \(error)") }
        }
    }

    func testMetaStateAndErrorRoundTrip() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("mtapes-meta-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let pkg = try TapePackage.create(in: dir, name: "x")
        var meta = TapeMeta(id: "i", name: "x", created: Date(timeIntervalSince1970: 1_700_000_000), origin: "manual", client: nil,
                            source: .init(kind: "display", bounds: [0, 0, 10, 10], scale: 1), profile: "balanced", pixelFormat: "420v",
                            codec: "hevc-main", maxFPS: 60, width: 10, height: 10, durationSeconds: 1, firstFramePTS: 2, stats: .init())
        meta.state = "failed"; meta.error = "Flux interrompu"
        try pkg.writeMeta(meta)
        let back = try pkg.readMeta()
        XCTAssertEqual(back.state, "failed")
        XCTAssertEqual(back.error, "Flux interrompu")
    }
}

final class ControlTests: XCTestCase {
    func testJSONValueRoundTrip() throws {
        let value: JSONValue = .object(["a": .number(1), "b": .array([.string("x"), .bool(true), .null]), "c": .object(["d": .number(2.5)])])
        let data = try JSONEncoder().encode(value)
        XCTAssertEqual(try JSONDecoder().decode(JSONValue.self, from: data), value)
        XCTAssertEqual(value["c"]?["d"]?.double, 2.5)
        XCTAssertEqual(value["a"]?.int, 1)
    }

    func testServerAndClientLoopback() throws {
        let path = "/tmp/mtapes-test-\(getpid()).sock"
        let server = ControlServer(path: path) { request in
            if request.method == "echo" { return .init(id: request.id, ok: true, result: request.params) }
            return .failure(request.id, "inconnu")
        }
        try server.start()
        defer { server.stop() }
        XCTAssertTrue(ControlClient.isReachable(path: path))
        let attrs = try FileManager.default.attributesOfItem(atPath: path)
        XCTAssertEqual((attrs[.posixPermissions] as? NSNumber)?.intValue, 0o600)
        let ok = try ControlClient.call(path: path, method: "echo", params: .object(["k": .string("v")]), id: 7, timeout: 5)
        XCTAssertTrue(ok.ok); XCTAssertEqual(ok.id, 7); XCTAssertEqual(ok.result?["k"]?.string, "v")
        let ko = try ControlClient.call(path: path, method: "nope", timeout: 5)
        XCTAssertFalse(ko.ok); XCTAssertEqual(ko.error, "inconnu")
        server.stop()
        XCTAssertFalse(ControlClient.isReachable(path: path))
    }
}

final class FinishingTests: XCTestCase {
    private func meta(duration: Double) -> TapeMeta {
        TapeMeta(id: "t", name: "t", created: Date(), origin: "mcp", client: nil,
                 source: .init(kind: "display", bounds: [0, 0, 1000, 500], scale: 2), profile: "balanced", pixelFormat: "420v", codec: "hevc-main",
                 maxFPS: 60, width: 2000, height: 1000, durationSeconds: duration, firstFramePTS: 0, stats: .init())
    }

    func testMontageValidatesAndClampsAIDecisions() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("mtapes-montage-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let pkg = try TapePackage.create(in: dir, name: "m")
        try pkg.writeMeta(meta(duration: 10))
        try EventLog.encode([TapeEvent(t: 1, kind: "click", x: 500, y: 250, source: "declared", label: "Ouvrir")]).write(to: pkg.eventsURL)
        let summary = try Montage.summary(pkg)
        XCTAssertEqual((summary["events"] as? [[String: Any]])?.first?["x"] as? Double, 0.5)
        let args: [String: Any] = [
            "zooms": [["from_s": 1, "to_s": 3, "scale": 9, "x": 2, "y": -1], ["from_s": 4, "to_s": 4.1, "x": 0.5, "y": 0.5]],
            "speeds": [["from_s": 5, "to_s": 9, "factor": 4], ["from_s": 8, "to_s": 20, "factor": 100]],
            "captions": [["from_s": 1, "to_s": 3, "text": "  Ouvrir  "], ["from_s": 2, "to_s": 3, "text": ""]],
        ]
        let (spec, warnings) = try Montage.apply(pkg, preset: .release, ratio: nil, arguments: args)
        XCTAssertEqual(spec.zooms.count, 1)                                   // le zoom de 0,1 s est écarté
        XCTAssertEqual(spec.zooms[0].scale, CameraRules.maxAIScale)           // borné
        XCTAssertEqual(spec.zooms[0].fx, 1); XCTAssertEqual(spec.zooms[0].fy, 0)
        XCTAssertEqual(spec.zooms[0].source, "ai")
        XCTAssertEqual(spec.speeds.count, 2)
        XCTAssertEqual(spec.speeds[1].t0, 9, accuracy: 1e-9)                  // chevauchement : le second commence où le premier finit
        XCTAssertEqual(spec.speeds[1].t1, 10, accuracy: 1e-9)                 // et reste dans la prise
        XCTAssertEqual(spec.speeds[1].factor, 16)
        XCTAssertEqual(spec.captions.map(\.text), ["Ouvrir"])
        XCTAssertGreaterThanOrEqual(warnings.count, 5)
        // Les sections absentes gardent le plan enregistré.
        let (again, _) = try Montage.apply(pkg, preset: .release, ratio: nil, arguments: ["captions": [] as [[String: Any]]])
        XCTAssertEqual(again.zooms.count, 1); XCTAssertTrue(again.captions.isEmpty)
    }

    func testSavedEditsFollowTheDestination() {
        var spec = FinishingSpec(preset: "release", fps: 60, canvas: FinishingPreset.release.canvas)
        spec.zooms = [.init(t0: 1, t1: 3, scale: 2, fx: 0.3, fy: 0.4, source: "manual")]
        spec.captions = [.init(t0: 1, t1: 2, text: "Ouvrir")]
        let short = spec.adapted(to: .short)
        XCTAssertEqual(short.canvas.height, 1920); XCTAssertEqual(short.preset, "short")
        XCTAssertEqual(short.zooms, spec.zooms); XCTAssertEqual(short.captions, spec.captions)
        XCTAssertEqual(spec.adapted(to: .release), spec)
        XCTAssertEqual(spec.adapted(to: .readme).fps, 30)
    }

    func testTimelineMapsSourceAndOutputTime() {
        let t = FinishingSpec.Timeline(speeds: [.init(t0: 2, t1: 10, factor: 4)], sourceDuration: 12)
        XCTAssertEqual(t.outputDuration, 2 + 2 + 2, accuracy: 1e-9)           // 2 s normales, 8 s ÷ 4, 2 s normales
        XCTAssertEqual(t.sourceTime(forOutput: 1), 1, accuracy: 1e-9)
        XCTAssertEqual(t.sourceTime(forOutput: 3), 6, accuracy: 1e-9)         // 1 s dans la partie accélérée = 4 s de source
        XCTAssertEqual(t.outputTime(forSource: 10), 4, accuracy: 1e-9)
        XCTAssertEqual(t.sourceTime(forOutput: 5), 11, accuracy: 1e-9)
    }

    func testCutsShortenTheTimeline() {
        let t = FinishingSpec.Timeline(speeds: [.init(t0: 2, t1: 10, factor: 4)], cuts: [.init(t0: 1, t1: 3), .init(t0: 11, t1: 20)], sourceDuration: 12)
        XCTAssertEqual(t.outputDuration, 1 + 7.0 / 4 + 1, accuracy: 1e-9)     // 1 s gardée, 7 s ÷ 4, puis 10 à 11
        XCTAssertEqual(t.outputTime(forSource: 2), 1, accuracy: 1e-9)         // un instant coupé tombe au raccord
        XCTAssertEqual(t.sourceTime(forOutput: 1.25), 4, accuracy: 1e-9)
        XCTAssertTrue(t.isCut(2)); XCTAssertFalse(t.isCut(3))
        XCTAssertTrue(FinishingSpec.normalized([.init(t0: 0, t1: 12)], sourceDuration: 12).isEmpty)
    }

    func testCutsAndBlursAreValidatedKeptAndRendered() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("mtapes-cut-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let pkg = try TapePackage.create(in: dir, name: "c")
        try pkg.writeMeta(meta(duration: 4))
        try await writeStripes(to: pkg.rawURL, seconds: 4)
        let (spec, warnings) = try Montage.apply(pkg, preset: .release, ratio: nil, arguments: [
            "speeds": [] as [[String: Any]], "cuts": [["from_s": 1, "to_s": 2]], "blurs": [["x": 0.25, "y": 0.25, "width": 0.5, "height": 0.5], ["x": 2, "y": 0, "width": 0.1, "height": 0.1], ["x": 0, "y": 0.8, "width": 0.2, "height": 0.1, "opaque": true]],
            "captions": [["from_s": 0, "to_s": 1, "text": "Essai"]]])
        XCTAssertEqual(spec.cuts, [.init(t0: 1, t1: 2)]); XCTAssertEqual(spec.blurs?.count, 2); XCTAssertEqual(spec.blurs?.last?.opaque, true); XCTAssertEqual(warnings.count, 1)
        XCTAssertEqual(try Finisher.plan(pkg, preset: .short).blurs, spec.blurs)          // recalculer n'efface rien
        XCTAssertEqual(try Finisher.plainSpec(pkg).cuts, spec.cuts)                       // ni la capture simple
        let out = try await Exporter.export(pkg, destination: .release, outputDirectory: dir)
        let seconds = try await AVURLAsset(url: URL(fileURLWithPath: out.path)).load(.duration).seconds
        XCTAssertEqual(seconds, 3, accuracy: 0.1)
        let sheet = try await ContactSheet.make(pkg, preset: nil, count: 4)
        XCTAssertEqual(sheet.pictures.count, 4); XCTAssertEqual(sheet.duration, 3, accuracy: 0.05)
        XCTAssertEqual(sheet.pictures[1].take, 2.125, accuracy: 0.01)
        if let keep = ProcessInfo.processInfo.environment["MTAPES_SHEET"] { try sheet.jpeg.write(to: URL(fileURLWithPath: keep)) }
    }

    /// Film d'essai : bandes verticales fines (illisibles une fois masquées), couleur qui change à chaque seconde.
    private func writeStripes(to url: URL, seconds: Int) async throws {
        let w = 640, h = 360
        let writer = try AVAssetWriter(url: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: w, AVVideoHeightKey: h])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                                                           kCVPixelBufferWidthKey as String: w, kCVPixelBufferHeightKey as String: h])
        writer.add(input); XCTAssertTrue(writer.startWriting()); writer.startSession(atSourceTime: .zero)
        for f in 0..<(seconds * 10) {
            var made: CVPixelBuffer?
            CVPixelBufferCreate(nil, w, h, kCVPixelFormatType_32BGRA, nil, &made)
            let buffer = try XCTUnwrap(made)
            CVPixelBufferLockBaseAddress(buffer, [])
            let base = CVPixelBufferGetBaseAddress(buffer)!.assumingMemoryBound(to: UInt8.self), row = CVPixelBufferGetBytesPerRow(buffer)
            for y in 0..<h { for x in 0..<w {
                let p = base + y * row + x * 4, on = (x / 6) % 2 == 0
                p[0] = on ? 255 : UInt8((f / 10) * 80); p[1] = on ? 255 : 40; p[2] = on ? 255 : 40; p[3] = 255
            } }
            CVPixelBufferUnlockBaseAddress(buffer, [])
            while !input.isReadyForMoreMediaData { try await Task.sleep(nanoseconds: 5_000_000) }
            XCTAssertTrue(adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(f), timescale: 10)))
        }
        input.markAsFinished()
        await writer.finishWriting()
    }

    func testPlannerStaysWideForSingleClicksAndSpeedsUpDeadTime() {
        let events = [
            TapeEvent(t: 1.0, kind: "click", x: 400, y: 100, source: "declared", label: "Ouvrir"),
            TapeEvent(t: 9.0, kind: "click", x: 800, y: 400, source: "declared", label: "Valider"),
        ]
        let spec = Planner.plan(.init(meta: meta(duration: 12), events: events), preset: .release)
        XCTAssertTrue(spec.zooms.isEmpty)                                     // un clic isolé ne justifie aucun mouvement
        XCTAssertEqual(spec.camera, CameraRules.version)
        XCTAssertEqual(spec.speeds.count, 1)
        XCTAssertEqual(spec.captions.map(\.text), ["Ouvrir", "Valider"])
        XCTAssertEqual(spec.canvas.width, 1920)
    }

    /// Grande fenêtre (texte illisible en 1080p) : un travail groupé mérite un plan serré, calme et dans le budget.
    private func bigMeta(duration: Double, w: Double = 2400, h: Double = 1350) -> TapeMeta {
        var m = meta(duration: duration); m.source.bounds = [0, 0, w, h]; return m
    }

    func testDirectorMakesOneCalmShotForGroupedActions() {
        let events = (0..<4).map { TapeEvent(t: 20 + Double($0) * 1.5, kind: "click", x: 600 + Double($0) * 40, y: 300, source: "declared", label: "c") }
        let pace = stride(from: 1.0, to: 60, by: 2.5).map { TapeEvent(t: $0, kind: "chapter", source: "declared") }      // pas de temps mort : le film dure 60 s
        let spec = Planner.plan(.init(meta: bigMeta(duration: 60), events: events + pace), preset: .release)
        guard spec.zooms.count == 1 else { return XCTFail("\(spec.zooms.count) plans") }
        XCTAssertLessThanOrEqual(spec.zooms[0].scale, CameraRules.maxAutoScale)
        XCTAssertEqual(spec.zooms[0].fx, 660 / 2400, accuracy: 0.01)
        let m = spec.cameraMetrics(sourceDuration: 60)
        XCTAssertLessThanOrEqual(m.moves, 2)
        XCTAssertLessThanOrEqual(m.focusShare, CameraRules.autoFocusShare + 0.02)
        XCTAssertLessThan(m.peakSpeed, 2)
    }

    func testDirectorNeedsTheResultInFrame() {
        let events = (0..<4).map { TapeEvent(t: 20 + Double($0) * 1.5, kind: "click", x: 600 + Double($0) * 40, y: 300, source: "declared") }
            + stride(from: 1.0, to: 60, by: 2.5).map { TapeEvent(t: $0, kind: "chapter", source: "declared") }
        func shots(_ box: CGRect?) -> [FinishingSpec.Zoom] { Planner.plan(.init(meta: bigMeta(duration: 60), events: events, activity: { _, _ in box }), preset: .release).zooms }
        XCTAssertTrue(shots(CGRect(x: 0, y: 0, width: 1, height: 1)).isEmpty)          // toute l'image change : plan large
        XCTAssertTrue(shots(CGRect(x: 0.1, y: 0.9, width: 0.9, height: 0.1)).isEmpty)   // le résultat est trop étalé pour tenir avec l'action
        guard let z = shots(CGRect(x: 0.2, y: 0.1, width: 0.3, height: 0.4)).first else { return XCTFail("plan attendu") }
        XCTAssertLessThanOrEqual(z.fx - 0.5 / z.scale, 0.2); XCTAssertGreaterThanOrEqual(z.fx + 0.5 / z.scale, 0.5)
    }

    /// Plan réellement envoyé par une IA (démo mCASTING) : 11 zooms, 20 mouvements. Il est ramené au budget et l'IA en est prévenue.
    func testAIPlansAreHeldToTheSameBudget() {
        let z = [(6.5, 10), (14, 17.5), (23.5, 27.5), (32, 35.5), (37.5, 41.5), (44.5, 48.5), (49.5, 60.5), (61.5, 65), (73, 76.5), (79, 83.5), (90, 95)].enumerated()
            .map { FinishingSpec.Zoom(t0: $1.0, t1: $1.1, scale: 1.4, fx: $0 % 2 == 0 ? 0.3 : 0.7, fy: 0.4, source: "ai") }
        var spec = FinishingSpec(preset: "release", fps: 60, canvas: FinishingPreset.release.canvas)
        spec.camera = CameraRules.version
        let r = CameraDirector.limit(z, timeline: spec.timeline(sourceDuration: 102), fill: false)
        spec.zooms = r.zooms
        let m = spec.cameraMetrics(sourceDuration: 102)
        XCTAssertFalse(r.warnings.isEmpty); XCTAssertFalse(r.zooms.isEmpty)
        XCTAssertLessThanOrEqual(m.moves, CameraRules.moveBudget(filmDuration: 102))
        XCTAssertGreaterThan(m.shortestRest, 2); XCTAssertLessThan(m.peakSpeed, 2.5)
    }

    func testSyntheticPointerOnlyWhenTheRealMouseIsElsewhere() {
        let marks = [TapeEvent(t: 3, kind: "click", x: 500, y: 300, source: "declared"), TapeEvent(t: 6, kind: "click", x: 900, y: 600, source: "declared")]
        XCTAssertTrue(AIPointer.isSynthetic(events: marks, pointer: [(0, 10, 10), (5, 12, 10)]))
        XCTAssertFalse(AIPointer.isSynthetic(events: marks, pointer: [(0, 10, 10), (2.8, 505, 302), (5.7, 898, 603)]))      // l'IA pilote la vraie souris
        XCTAssertFalse(AIPointer.isSynthetic(events: marks, pointer: [(0, 500, 300), (1, 500, 300), (5.5, 900, 600)]))      // posée d'avance
        XCTAssertFalse(AIPointer.isSynthetic(events: [TapeEvent(t: 3, kind: "click", x: 500, y: 300, source: "detected")], pointer: []))   // prise manuelle
    }

    private func pointerPath(_ speeds: [FinishingSpec.Speed] = [], _ a: [(Double, Double, Double)]) -> (PointerPath, FinishingSpec.Timeline) {
        let t = FinishingSpec.Timeline(speeds: speeds, sourceDuration: 60)
        return (PointerPath(actions: a.map { ($0.0, $0.1, $0.2, "click") }, timeline: t, size: CGSize(width: 1400, height: 900))!, t)
    }

    func testPointerIsSettledOnEveryClickAndStillAfter() {
        let acts = [(2.0, 0.2, 0.3), (6.0, 0.8, 0.7), (9.0, 0.82, 0.7), (20.0, 0.1, 0.9)]
        let (p, t) = pointerPath([.init(t0: 10, t1: 19, factor: 8)], acts)
        for a in acts {
            let c = t.outputTime(forSource: a.0)
            for d in [-0.1, 0, 0.2] {
                XCTAssertEqual(p.position(at: c + d).x, a.1, accuracy: 1e-9); XCTAssertEqual(p.position(at: c + d).y, a.2, accuracy: 1e-9)
            }
            XCTAssertLessThan(p.pressScale(at: c), 0.9); XCTAssertEqual(p.pressScale(at: c + 1), 1)
        }
    }

    /// Geste naturel : pas de saut, élan rapide puis ralenti, légère courbe, départ et arrivée à l'arrêt.
    func testPointerMoveIsNatural() {
        let (p, _) = pointerPath([], [(3.0, 0.2, 0.2), (8.0, 0.8, 0.8)])
        let m = p.moves[1], n = 200
        let step = (m.c1 - m.c0) / Double(n)
        let pts: [CGPoint] = (0...n).map { p.position(at: m.c0 + step * Double($0)) }
        var v: [Double] = []
        for i in 1..<pts.count { v.append(hypot(Double(pts[i].x - pts[i - 1].x) * 1400, Double(pts[i].y - pts[i - 1].y) * 900)) }
        let peak = v.indices.max { v[$0] < v[$1] }!
        XCTAssertGreaterThan(peak, n / 4); XCTAssertLessThan(peak, n / 2)             // pic avant la mi-course
        XCTAssertLessThan(v.first!, v[peak] * 0.1); XCTAssertLessThan(v.last!, v[peak] * 0.1)
        var rising = 0                                                                // une seule accélération
        for i in 1..<v.count where v[i] > v[i - 1] + 1e-9 && i > peak + 2 { rising += 1 }
        XCTAssertEqual(rising, 0)
        var off = 0.0                                                                 // écart à la ligne droite
        for q in pts {
            let ax = (Double(q.x) - 0.2) * 1400, ay = (Double(q.y) - 0.2) * 900
            off = max(off, abs(ax * 540 - ay * 840) / hypot(840, 540))
        }
        XCTAssertGreaterThan(off, 15); XCTAssertLessThan(off, 45)
        XCTAssertGreaterThan(PointerPath.duration(1000), PointerPath.duration(100))
        XCTAssertLessThan(m.c1 - m.c0, 1.2)
    }

    func testPointerKeepsUpWithRapidClicks() {
        var rapid: [(Double, Double, Double)] = []
        for i in 0..<20 { rapid.append((1 + Double(i) * 0.12, i % 2 == 0 ? 0.1 : 0.9, 0.5)) }
        let (p, _) = pointerPath([], rapid)
        var last = p.position(at: 0)
        for c in stride(from: 0.0, through: 12, by: 1.0 / 60) { let q = p.position(at: c); XCTAssertLessThan(abs(q.x - last.x), 0.5); last = q }
        XCTAssertNil(PointerPath(actions: [], timeline: .init(speeds: [], sourceDuration: 5), size: CGSize(width: 10, height: 10)))
    }

    func testActionTimingFollowsTheScreenReaction() {
        func s(_ on: ClosedRange<Double>) -> [(t: Double, on: Bool)] { stride(from: 0.0, through: 1.6, by: 1.0 / 30).map { ($0, on.contains($0)) } }
        XCTAssertEqual(ActionTiming.firstOnset(s(0.6...0.8)) ?? -1, 0.6, accuracy: 0.04)
        XCTAssertNil(ActionTiming.firstOnset(s(0...1.6)))                             // vidéo en lecture
        XCTAssertNil(ActionTiming.firstOnset(s(5...6)))                               // rien ne bouge
        let r = ActionTiming.resolve(marks: [1, 5, 9, 13], found: [0.4, 4.4, nil, 12.5])
        XCTAssertEqual(r[0], 0.4, accuracy: 1e-9); XCTAssertEqual(r[2], 8.4, accuracy: 0.11)   // retard médian
        XCTAssertEqual(ActionTiming.resolve(marks: [1, 5], found: [nil, nil]), [1, 5])
    }

    func testEveryPointerStyleDrawsAtItsHotSpot() throws {
        for style in CursorStyle.allCases {
            let s = try XCTUnwrap(CursorArt.sprite(style: style, rgb: [1, 0, 0], height: 60), style.rawValue)
            XCTAssertGreaterThan(s.hot.x, 0); XCTAssertLessThan(s.hot.y, CGFloat(s.image.height))
            let w = s.image.width, h = s.image.height
            var px = [UInt8](repeating: 0, count: w * h * 4)
            let ctx = try XCTUnwrap(CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            ctx.draw(s.image, in: CGRect(x: 0, y: 0, width: w, height: h))
            // Le dessin touche sa pointe (à 4 px près) et n'est pas coupé par le bord de l'image.
            var near = false, cut = false
            for y in 0..<h { for x in 0..<w where px[(y * w + x) * 4 + 3] > 100 {
                if abs(CGFloat(x) - s.hot.x) < 4, abs(CGFloat(h - y) - s.hot.y) < 4 { near = true }
                if x == 0 || y == 0 || x == w - 1 || y == h - 1 { cut = true }
            } }
            XCTAssertTrue(near, style.rawValue); XCTAssertFalse(cut, style.rawValue)
        }
        for e in ClickEffect.allCases { XCTAssertEqual(CursorArt.clickImage(e, rgb: [1, 1, 1]) == nil, e == .none) }
    }

    func testPointerSettingsReadOldFilesAndSurviveRoundTrip() throws {
        let old = try JSONDecoder().decode(FinishingSpec.Cursor.self, from: Data(#"{"show":true,"sizePercent":140,"smoothing":0.07,"ripple":true}"#.utf8))
        XCTAssertEqual(old.styleValue, .arrow); XCTAssertEqual(old.clickValue, .ring); XCTAssertEqual(old.rgb, [1, 1, 1])
        XCTAssertEqual(FinishingSpec.Cursor.rgb(hex: "#FF8000")?[0], 1); XCTAssertNil(FinishingSpec.Cursor.rgb(hex: "rouge")); XCTAssertNil(FinishingSpec.Cursor.rgb(hex: "#12"))
        var c = FinishingSpec.Cursor(); c.style = "pixel"; c.color = [0.1, 0.2, 0.3]; c.click = "spark"; c.halo = true
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("mtapes-ptr-\(UUID().uuidString)/pointer.json")
        defer { try? FileManager.default.removeItem(at: u.deletingLastPathComponent()) }
        try CursorDefaults.save(c, to: u)
        XCTAssertEqual(CursorDefaults.load(from: u), c)
        // Le pointeur de toutes les prises vaut pour celles qui n'en ont pas choisi, même déjà montées.
        var hidden = FinishingSpec.Cursor(); hidden.show = false
        XCTAssertEqual(CursorDefaults.effective(.init(), default: c), c)
        XCTAssertFalse(CursorDefaults.effective(hidden, default: c).show)
        var own = FinishingSpec.Cursor(); own.style = "hand"
        XCTAssertEqual(CursorDefaults.effective(own, default: c), own)
        XCTAssertEqual(CursorDefaults.effective(old, default: nil), old)
        XCTAssertNil(CursorDefaults.url())                                            // les essais ne lisent jamais le réglage personnel
    }

    func testRecomputeKeepsTheChosenPointerAndAIInputIsValidated() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("mtapes-cur-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let pkg = try TapePackage.create(in: dir, name: "c")
        try pkg.writeMeta(meta(duration: 10))
        let (spec, w) = try Montage.apply(pkg, preset: .release, ratio: nil, arguments: ["cursor": ["style": "hand", "color": "#00FF00", "click": "spark", "halo": true]])
        XCTAssertTrue(w.isEmpty); XCTAssertEqual(spec.cursor.styleValue, .hand); XCTAssertEqual(spec.cursor.clickValue, .spark); XCTAssertEqual(spec.cursor.rgb, [0, 1, 0])
        XCTAssertEqual(try Finisher.plan(pkg, preset: .short).cursor, spec.cursor)
        var muted = spec; muted.audio = .init(enabled: false)
        try Finisher.save(muted, to: pkg)
        XCTAssertEqual(try Finisher.plan(pkg, preset: .short).audio, muted.audio)          // son coupé : il ne revient pas
        XCTAssertEqual(try Finisher.plainSpec(pkg).audio, muted.audio)
        let (bad, warnings) = try Montage.apply(pkg, preset: .release, ratio: nil, arguments: ["cursor": ["style": "licorne", "color": "vert", "click": "boum"]])
        XCTAssertEqual(bad.cursor, spec.cursor); XCTAssertEqual(warnings.count, 3)
        let (plain, _) = try Montage.apply(pkg, preset: .release, ratio: nil, arguments: ["captions": [] as [[String: Any]]])
        XCTAssertEqual(plain.cursor, spec.cursor)                                     // sans consigne, le pointeur de la prise ne bouge pas
    }

    func testScreenActivityFindsTheChangedBox() {
        let w = ScreenActivity.columns * ScreenActivity.cell, h = ScreenActivity.rows * ScreenActivity.cell
        let a = [UInt8](repeating: 20, count: w * h); var b = a
        for y in 60..<80 { for x in 96..<144 { b[y * w + x] = 200 } }
        let box = ScreenActivity.box([a, b])
        XCTAssertEqual(box, CGRect(x: 0.5, y: 0.5, width: 0.25, height: 20.0 / 120))
        XCTAssertNil(ScreenActivity.box([a, a]))
    }

    func testDirectorStaysWideWhenAlreadyLegible() {
        let events = (0..<4).map { TapeEvent(t: 20 + Double($0), kind: "click", x: 300, y: 200, source: "declared") }
        XCTAssertTrue(Planner.plan(.init(meta: bigMeta(duration: 40, w: 1200, h: 675), events: events), preset: .release).zooms.isEmpty)
    }

    /// L'ancien défaut : un clic toutes les 3 s, partout dans l'image. La caméra ne doit jamais pomper.
    func testDirectorNeverPumps() {
        for seed in 0..<40 {
            var g = UInt64(seed &* 7919 &+ 17)
            func rnd() -> Double { g = g &* 6364136223846793005 &+ 1442695040888963407; return Double(g >> 33) / Double(UInt64(1) << 31) }
            var t = 1.0, events: [TapeEvent] = []
            while t < 115 { events.append(TapeEvent(t: t, kind: rnd() < 0.2 ? "type" : "click", x: rnd() * 2400, y: rnd() * 1350, source: "declared")); t += 0.5 + rnd() * 6 }
            let spec = Planner.plan(.init(meta: bigMeta(duration: 120), events: events), preset: .release)
            let m = spec.cameraMetrics(sourceDuration: 120)
            XCTAssertLessThanOrEqual(m.moves, CameraRules.moveBudget(filmDuration: m.filmSeconds), "graine \(seed)")
            XCTAssertLessThanOrEqual(m.focusShare, CameraRules.autoFocusShare + 0.02, "graine \(seed)")
            XCTAssertLessThan(m.peakSpeed, 2.5, "graine \(seed)")
            XCTAssertGreaterThan(m.shortestRest, 2, "graine \(seed)")
        }
    }

    func testCameraGlidesBetweenNeighbouringShotsWithoutGoingWide() {
        var spec = FinishingSpec(preset: "release", fps: 60, canvas: FinishingPreset.release.canvas)
        spec.camera = CameraRules.version
        spec.zooms = [.init(t0: 5, t1: 10, scale: 1.5, fx: 0.4, fy: 0.4), .init(t0: 12, t1: 18, scale: 1.5, fx: 0.6, fy: 0.6)]
        let path = spec.cameraPath(sourceDuration: 40)
        for c in stride(from: 5.0, through: 18.0, by: 0.1) { XCTAssertEqual(path.view(at: c).scale, 1.5, accuracy: 1e-6) }
        XCTAssertEqual(path.view(at: 0).scale, 1); XCTAssertEqual(path.view(at: 35).scale, 1)
        XCTAssertEqual(path.view(at: 15).fx, 0.6, accuracy: 1e-9)
    }

    /// Un mouvement tombant dans un passage accéléré ×8 se joue quand même à vitesse normale.
    func testCameraMovesIgnoreSpeedUps() {
        var spec = FinishingSpec(preset: "release", fps: 60, canvas: FinishingPreset.release.canvas)
        spec.zooms = [.init(t0: 5, t1: 12, scale: 1.6, fx: 0.3, fy: 0.3)]
        spec.speeds = [.init(t0: 12, t1: 60, factor: 8)]
        XCTAssertGreaterThan(spec.cameraMetrics(sourceDuration: 80).peakSpeed, 5)      // ancien rendu : à-coup
        spec.camera = CameraRules.version
        XCTAssertLessThan(spec.cameraMetrics(sourceDuration: 80).peakSpeed, 1.5)
    }

    func testVerticalKeepsEveryActionInFrame() {
        let events = [(4.0, 200.0), (12.0, 2200.0), (20.0, 1200.0), (21.0, 1300.0)].map { TapeEvent(t: $0.0, kind: "click", x: $0.1, y: 600, source: "declared") }
        let spec = Planner.plan(.init(meta: bigMeta(duration: 30), events: events), preset: .short)
        let vw = (1080 * 0.92 / (1920 - 1080 * 0.08)) / (2400.0 / 1350.0)
        let path = spec.cameraPath(sourceDuration: 30, viewWidth: vw), t = spec.timeline(sourceDuration: 30)
        for e in events {
            let v = path.view(at: t.outputTime(forSource: e.t))
            XCTAssertLessThanOrEqual(abs(e.x! / 2400 - v.fx), vw / 2 + 1e-6, "clic à \(e.t) s hors du cadre")
        }
        XCTAssertTrue(spec.canvas.fill)
    }

    func testPlannerIgnoresOutOfBoundsActions() {
        let events = [TapeEvent(t: 1, kind: "click", x: 5000, y: 5000, source: "declared", label: "Hors écran"),
                      TapeEvent(t: 2, kind: "click", x: 10, y: 10, source: "detected")]
        let spec = Planner.plan(.init(meta: meta(duration: 5), events: events), preset: .short)
        XCTAssertEqual(spec.zooms.count, 1)
        XCTAssertEqual(spec.canvas.height, 1920)
    }

    func testZoomStateEasesInAndOut() {
        var spec = FinishingSpec(preset: "release", fps: 60, canvas: FinishingPreset.release.canvas)
        spec.zooms = [.init(t0: 2, t1: 4, scale: 2, fx: 0.25, fy: 0.75)]
        XCTAssertEqual(spec.zoomState(at: 0).scale, 1, accuracy: 1e-9)
        XCTAssertEqual(spec.zoomState(at: 3).scale, 2, accuracy: 1e-9)
        let mid = spec.zoomState(at: 1.775)                                   // à mi-entrée
        XCTAssertGreaterThan(mid.scale, 1.3); XCTAssertLessThan(mid.scale, 1.7)
        XCTAssertEqual(spec.zoomState(at: 3).fx, 0.25, accuracy: 1e-9)
        XCTAssertEqual(spec.zoomState(at: 10).scale, 1, accuracy: 1e-9)
    }

    func testSpecRoundTrip() throws {
        var spec = Planner.plan(.init(meta: meta(duration: 12), events: [TapeEvent(t: 1, kind: "click", x: 100, y: 100, source: "declared", label: "A")]), preset: .readme)
        spec.captions.append(.init(t0: 0, t1: 1, text: "Texte"))
        let data = try JSONEncoder().encode(spec)
        XCTAssertEqual(try JSONDecoder().decode(FinishingSpec.self, from: data), spec)
    }
}

final class ConnectorTests: XCTestCase {
    func home() throws -> URL {
        let h = FileManager.default.temporaryDirectory.appendingPathComponent("mtapes-home-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: h, withIntermediateDirectories: true)
        return h
    }

    func testJSONConnectorMergesAndBacksUp() throws {
        let h = try home(); defer { try? FileManager.default.removeItem(at: h) }
        let dir = h.appendingPathComponent(".cursor"); try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let cfg = dir.appendingPathComponent("mcp.json")
        try Data(#"{"mcpServers":{"autre":{"command":"x"}},"theme":"dark"}"#.utf8).write(to: cfg)
        XCTAssertEqual(Connectors.list(home: h).first { $0.id == "cursor" }?.status, .detected)
        try Connectors.connect(id: "cursor", cli: "/Apps/mTAPES.app/Contents/MacOS/mtapes-cli", home: h)
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: cfg)) as! [String: Any]
        let servers = json["mcpServers"] as! [String: Any]
        XCTAssertNotNil(servers["autre"]); XCTAssertNotNil(servers["mtapes"]); XCTAssertEqual(json["theme"] as? String, "dark")   // rien d'existant n'est perdu
        XCTAssertTrue(FileManager.default.fileExists(atPath: cfg.path + ".mtapes-backup"))
        XCTAssertEqual(Connectors.list(home: h).first { $0.id == "cursor" }?.status, .connected)
    }

    func testTOMLConnectorIsIdempotent() throws {
        let h = try home(); defer { try? FileManager.default.removeItem(at: h) }
        let dir = h.appendingPathComponent(".codex"); try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let cfg = dir.appendingPathComponent("config.toml"); try Data("model = \"x\"".utf8).write(to: cfg)
        try Connectors.connect(id: "codex", cli: "/cli", home: h)
        try Connectors.connect(id: "codex", cli: "/cli", home: h)
        let text = try String(contentsOf: cfg, encoding: .utf8)
        XCTAssertEqual(text.components(separatedBy: "[mcp_servers.mtapes]").count - 1, 1)
        XCTAssertTrue(text.hasPrefix("model = \"x\""))
    }

    func testUnreadableJSONIsNotOverwritten() throws {
        let h = try home(); defer { try? FileManager.default.removeItem(at: h) }
        let dir = h.appendingPathComponent(".gemini"); try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let cfg = dir.appendingPathComponent("settings.json"); try Data("pas du json".utf8).write(to: cfg)
        XCTAssertThrowsError(try Connectors.connect(id: "gemini", cli: "/cli", home: h))
        XCTAssertEqual(try String(contentsOf: cfg, encoding: .utf8), "pas du json")
    }

    func testHTTPServerAuthAndRouting() async throws {
        let core = MCPCore { method, _ in .init(id: 1, ok: true, result: .object(["phase": .string("idle")])) }
        let port: UInt16 = 47390
        let server = MCPHTTPServer(port: port, token: "secret-token-secret-token-secret-token", core: core)
        try server.start(); defer { server.stop() }
        try await Task.sleep(nanoseconds: 300_000_000)
        func post(_ body: String, token: String?) async throws -> (Int, Data, [AnyHashable: Any]) {
            var req = URLRequest(url: URL(string: "http://127.0.0.1:\(port)/mcp")!)
            req.httpMethod = "POST"; req.httpBody = Data(body.utf8)
            if let token { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
            let (data, resp) = try await URLSession.shared.data(for: req)
            let r = resp as! HTTPURLResponse
            return (r.statusCode, data, r.allHeaderFields)
        }
        let init1 = try await post(#"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"clientInfo":{"name":"essai"}}}"#, token: "secret-token-secret-token-secret-token")
        XCTAssertEqual(init1.0, 200); XCTAssertNotNil(init1.2["Mcp-Session-Id"])
        let list = try await post(#"{"jsonrpc":"2.0","id":2,"method":"tools/list"}"#, token: "secret-token-secret-token-secret-token")
        XCTAssertEqual(list.0, 200)
        let tools = ((try JSONSerialization.jsonObject(with: list.1) as! [String: Any])["result"] as! [String: Any])["tools"] as! [Any]
        XCTAssertEqual(tools.count, 11)
        let noToken = try await post(#"{"jsonrpc":"2.0","id":3,"method":"ping"}"#, token: nil)
        XCTAssertEqual(noToken.0, 401)
        let badToken = try await post(#"{"jsonrpc":"2.0","id":3,"method":"ping"}"#, token: "mauvais")
        XCTAssertEqual(badToken.0, 401)
        let note = try await post(#"{"jsonrpc":"2.0","method":"notifications/initialized"}"#, token: "secret-token-secret-token-secret-token")
        XCTAssertEqual(note.0, 202)
    }

    // MARK: Son

    /// Prise synthétique : 3 s de vidéo noire (30 i/s) et une piste son AAC de 3 s, le son commençant 0,5 s après la première image.
    private func makeTapeWithAudio(speeds: [FinishingSpec.Speed]) async throws -> (TapePackage, FinishingSpec) {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("mtapes-audio-\(UUID().uuidString)")
        let package = try TapePackage.create(in: dir, name: "Son")
        // vidéo
        let w = try AVAssetWriter(url: package.rawURL, fileType: .mov)
        let vi = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 320, AVVideoHeightKey: 200])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: vi, sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: 320, kCVPixelBufferHeightKey as String: 200])
        w.add(vi); w.startWriting(); w.startSession(atSourceTime: .zero)
        for i in 0..<90 {
            while !vi.isReadyForMoreMediaData { try await Task.sleep(nanoseconds: 1_000_000) }
            var pb: CVPixelBuffer?
            CVPixelBufferCreate(nil, 320, 200, kCVPixelFormatType_32BGRA, nil, &pb)
            CVPixelBufferLockBaseAddress(pb!, []); memset(CVPixelBufferGetBaseAddress(pb!), 0, CVPixelBufferGetDataSize(pb!)); CVPixelBufferUnlockBaseAddress(pb!, [])
            adaptor.append(pb!, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: 30))
        }
        vi.markAsFinished(); await w.finishWriting()
        // son : sinus 440 Hz, 48 kHz mono, 3 s
        let aw = try AVAssetWriter(url: package.url.appendingPathComponent("audio-mic.mov"), fileType: .mov)
        let ai = AVAssetWriterInput(mediaType: .audio, outputSettings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 48000, AVNumberOfChannelsKey: 1])
        aw.add(ai); aw.startWriting(); aw.startSession(atSourceTime: .zero)
        var asbd = AudioStreamBasicDescription(mSampleRate: 48000, mFormatID: kAudioFormatLinearPCM, mFormatFlags: kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked, mBytesPerPacket: 4, mFramesPerPacket: 1, mBytesPerFrame: 4, mChannelsPerFrame: 1, mBitsPerChannel: 32, mReserved: 0)
        var fmt: CMAudioFormatDescription?
        CMAudioFormatDescriptionCreate(allocator: nil, asbd: &asbd, layoutSize: 0, layout: nil, magicCookieSize: 0, magicCookie: nil, extensions: nil, formatDescriptionOut: &fmt)
        for chunk in 0..<150 {                                            // 150 × 960 échantillons = 3 s
            while !ai.isReadyForMoreMediaData { try await Task.sleep(nanoseconds: 1_000_000) }
            var samples = (0..<960).map { Float(sin(2 * .pi * 440 * Double(chunk * 960 + $0) / 48000)) * 0.5 }
            var block: CMBlockBuffer?
            CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: 3840, blockAllocator: nil, customBlockSource: nil, offsetToData: 0, dataLength: 3840, flags: 0, blockBufferOut: &block)
            CMBlockBufferReplaceDataBytes(with: &samples, blockBuffer: block!, offsetIntoDestination: 0, dataLength: 3840)
            var sb: CMSampleBuffer?
            var timing = CMSampleTimingInfo(duration: CMTime(value: 960, timescale: 48000), presentationTimeStamp: CMTime(value: CMTimeValue(chunk * 960), timescale: 48000), decodeTimeStamp: .invalid)
            CMSampleBufferCreate(allocator: nil, dataBuffer: block, dataReady: true, makeDataReadyCallback: nil, refcon: nil, formatDescription: fmt, sampleCount: 960, sampleTimingEntryCount: 1, sampleTimingArray: &timing, sampleSizeEntryCount: 0, sampleSizeArray: nil, sampleBufferOut: &sb)
            ai.append(sb!)
        }
        ai.markAsFinished(); await aw.finishWriting()
        var meta = TapeMeta(id: "s", name: "Son", created: Date(), origin: "cli", client: nil, source: .init(kind: "display", displayID: 1, bounds: [0, 0, 320, 200], scale: 1),
                            profile: "balanced", pixelFormat: "420v", codec: "h264", maxFPS: 30, width: 320, height: 200, durationSeconds: 3, firstFramePTS: 1000, stats: .init())
        meta.state = "complete"
        meta.audio = [.init(kind: "mic", file: "audio-mic.mov", start: 1000.5, duration: 3)]   // le son démarre 0,5 s après la première image
        try package.writeMeta(meta)
        var spec = FinishingSpec(preset: "release", fps: 30, canvas: FinishingPreset.release.canvas)
        spec.speeds = speeds
        return (package, spec)
    }

    func testAudioIsKeptAtNormalSpeedOnly() async throws {
        // 3 s de prise, 1 s → 2 s accélérées ×4 : le film dure 1 + 0,25 + 1 = 2,25 s ; le son (1 s → 3 s de prise) n'est gardé qu'à vitesse normale.
        let (package, spec) = try await makeTapeWithAudio(speeds: [.init(t0: 1, t1: 2, factor: 4)])
        defer { try? FileManager.default.removeItem(at: package.url.deletingLastPathComponent()) }
        let built = try await Finisher.build(package, spec: spec)
        XCTAssertTrue(built.hasAudio)
        XCTAssertNotNil(built.audioMix)
        XCTAssertEqual(built.duration, 2.25, accuracy: 0.05)
        let audio = built.composition.tracks(withMediaType: .audio)
        XCTAssertEqual(audio.count, 1)
        // segments insérés : 0,5…1 s de prise (film 0,5…1) puis 2…3 s de prise (film 1,25…2,25) = 1,5 s de son
        let segments = audio[0].segments.filter { !$0.isEmpty }
        let kept = segments.reduce(0.0) { $0 + CMTimeGetSeconds($1.timeMapping.target.duration) }
        XCTAssertEqual(kept, 1.5, accuracy: 0.05)
        XCTAssertEqual(CMTimeGetSeconds(segments[0].timeMapping.target.start), 0.5, accuracy: 0.05)
        // sans le son : build(withAudio: false) ne garde aucune piste
        let silent = try await Finisher.build(package, spec: spec, withAudio: false)
        XCTAssertFalse(silent.hasAudio)
        // son coupé dans la finition
        var off = spec; off.audio = .init(enabled: false)
        let muted = try await Finisher.build(package, spec: off)
        XCTAssertFalse(muted.hasAudio)
    }

    func testExportKeepsAudioTrackAndGifDropsIt() async throws {
        let (package, spec) = try await makeTapeWithAudio(speeds: [])
        defer { try? FileManager.default.removeItem(at: package.url.deletingLastPathComponent()) }
        let result = try await Exporter.export(package, destination: .release, spec: spec)
        let asset = AVURLAsset(url: URL(fileURLWithPath: result.path))
        let audioTracks = try await asset.loadTracks(withMediaType: .audio)
        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        XCTAssertEqual(audioTracks.count, 1)
        XCTAssertEqual(videoTracks.count, 1)
        XCTAssertEqual(result.durationSeconds, 3, accuracy: 0.1)
    }

    func testColorChoiceAndSpecRoundTrip() throws {
        XCTAssertTrue(ColorChoice.p3.isP3); XCTAssertFalse(ColorChoice.srgb.isP3)
        XCTAssertEqual(ColorChoice(rawValue: "p3"), .p3); XCTAssertNil(ColorChoice(rawValue: "rec2020"))
        var spec = FinishingSpec(preset: "release", fps: 60, canvas: FinishingPreset.release.canvas)
        spec.colors = "p3"; spec.audio = .init(enabled: true, micGain: 1.2, systemGain: 0.4)
        let back = try JSONDecoder().decode(FinishingSpec.self, from: JSONEncoder().encode(spec))
        XCTAssertEqual(back, spec)
        // un ancien finition.json (sans son ni couleur) se lit toujours
        let old = try JSONEncoder().encode(FinishingSpec(preset: "release", fps: 60, canvas: FinishingPreset.release.canvas))
        let decoded = try JSONDecoder().decode(FinishingSpec.self, from: old)
        XCTAssertNil(decoded.colors); XCTAssertNil(decoded.audio)
        XCTAssertEqual(spec.adapted(to: .short).colors, "p3")                // la destination ne change pas l'espace colorimétrique
    }

    func testGeometryTrackFollowsAMovedWindow() {
        let meta = TapeMeta(id: "g", name: "g", created: Date(), origin: "cli", client: nil,
                            source: .init(kind: "window", windowID: 7, bounds: [100, 200, 800, 600], scale: 2),
                            profile: "balanced", pixelFormat: "420v", codec: "hevc-main", maxFPS: 60, width: 1600, height: 1200,
                            durationSeconds: 10, firstFramePTS: 0, stats: .init())
        let events = [TapeEvent(t: 4, kind: "bounds", source: "detected", label: "300.0,250.0,800.0,600.0")]
        let g = GeometryTrack(meta: meta, events: events)
        let a = g.normalize(x: 500, y: 500, at: 1)                    // avant le déplacement : origine (100, 200)
        XCTAssertEqual(a.0, 0.5, accuracy: 1e-9); XCTAssertEqual(a.1, 0.5, accuracy: 1e-9)
        let b = g.normalize(x: 700, y: 550, at: 6)                    // après : origine (300, 250) ; même point d'écran déplacé avec la fenêtre
        XCTAssertEqual(b.0, 0.5, accuracy: 1e-9); XCTAssertEqual(b.1, 0.5, accuracy: 1e-9)
        let c = g.normalize(x: 500, y: 500, at: 6)                    // le pointeur n'a pas bougé mais la fenêtre si : il est maintenant à gauche
        XCTAssertEqual(c.0, 0.25, accuracy: 1e-9)
        // le plan automatique centre le zoom sur la bonne position, pas sur l'ancienne fenêtre
        let click = TapeEvent(t: 6, kind: "click", x: 700, y: 550, source: "declared", label: "Ouvrir")
        let plan = Planner.plan(.init(meta: meta, events: events + [click]), preset: .short)      // vertical : un plan par action
        XCTAssertEqual(plan.zooms.first?.fx ?? 0, 0.5, accuracy: 0.01)
    }

    func testMicrophoneListAndLookup() {
        let all = Microphones.list()
        XCTAssertEqual(Set(all.map(\.id)).count, all.count)                     // pas de doublon
        XCTAssertLessThanOrEqual(all.filter(\.isDefault).count, 1)
        if let first = all.first {                                              // retrouvé par identifiant comme par nom (casse indifférente)
            XCTAssertEqual(Microphones.find(first.id), first)
            XCTAssertEqual(Microphones.find(first.name.uppercased()), first)
        }
        XCTAssertNil(Microphones.find("micro-qui-n-existe-pas"))
    }

    func testUnknownMicrophoneFailsBeforeAnyPermissionPrompt() async throws {
        var options = CaptureOptions()
        options.captureMicrophone = true; options.microphoneDeviceID = "micro-qui-n-existe-pas"
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("mtapes-mic-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        do { _ = try await Recorder.start(target: .display(index: nil), options: options, outputDirectory: dir); XCTFail("devrait échouer") }
        catch let e as EngineError { if case .targetNotFound = e {} else { XCTFail("mauvaise erreur : \(e)") } }
    }

    func testUpdateVersionCompare() {
        XCTAssertTrue(UpdateLogic.isNewer("v1.0.1", than: "1.0.0"))
        XCTAssertTrue(UpdateLogic.isNewer("1.10", than: "1.9.9"))
        XCTAssertFalse(UpdateLogic.isNewer("v1.0.0", than: "1.0"))
        XCTAssertFalse(UpdateLogic.isNewer("1.0.0", than: "1.0.1"))
    }

    func testUpdateAssetChoice() throws {
        let assets = [ReleaseAsset(name: "mTAPES-1.0.1-macOS-arm64.zip.sha256", url: "u/sha"),
                      ReleaseAsset(name: "mTAPES-1.0.1-macOS-x86_64.zip", url: "u/intel"),
                      ReleaseAsset(name: "mTAPES-1.0.1-macOS-arm64.zip", url: "u/zip")]
        let pick = try XCTUnwrap(UpdateLogic.pickAsset(assets))
        XCTAssertEqual(pick.zip.url, "u/zip")
        XCTAssertEqual(pick.sha256?.url, "u/sha")
        XCTAssertNil(UpdateLogic.pickAsset([ReleaseAsset(name: "source.tar.gz", url: "x")]))
        XCTAssertEqual(UpdateLogic.parseSHA256(String(repeating: "AB", count: 32) + "  mTAPES.zip"), String(repeating: "ab", count: 32))
        XCTAssertNil(UpdateLogic.parseSHA256("pas un hash"))
    }
}

/// Essai du montage (coupe, masque, planche-contact, capture simple) sur une vraie prise. Ignoré par défaut :
/// `MTAPES_REAL=/chemin/copie.tape swift test --filter RealTakeTests` (toujours une copie : le montage enregistré est modifié).
final class RealTakeTests: XCTestCase {
    func testPlanPreviewAndPlainExportOnARealTake() async throws {
        guard let path = ProcessInfo.processInfo.environment["MTAPES_REAL"] else { throw XCTSkip("MTAPES_REAL absent") }
        let package = TapePackage(url: URL(fileURLWithPath: path))
        let d = try package.readMeta().durationSeconds
        let (spec, warnings) = try Montage.apply(package, preset: .release, ratio: nil, arguments: [
            "cuts": [["from_s": d * 0.4, "to_s": d * 0.6]], "blurs": [["text": ProcessInfo.processInfo.environment["MTAPES_TEXT"] ?? "External Changes", "opaque": ProcessInfo.processInfo.environment["MTAPES_OPAQUE"] != nil]]])
        print("BLURS", spec.blurs ?? [])
        print("DURATION", d, Montage.describe(spec, duration: d)["film_duration_s"] ?? 0, warnings)
        let sheet = try await ContactSheet.make(package, preset: nil, count: 6)
        try sheet.jpeg.write(to: package.url.deletingLastPathComponent().appendingPathComponent("real.jpg"))
        let out = try await Exporter.export(package, destination: .plain)
        print("DURATION plain", out.durationSeconds, out.megabytes)
    }
}

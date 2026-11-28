import AVFoundation
import CoreGraphics
import Foundation

// Pointeur des prises pilotées par une IA : elle actionne les boutons sans déplacer la souris de l'utilisateur.
// Le pointeur du film suit donc les actions ANNONCÉES, avec un geste naturel, et la vraie souris (celle de l'utilisateur, occupé ailleurs) est ignorée.

public enum AIPointer {
    static let actionKinds: Set<String> = ["click", "doubleclick", "rightclick", "type", "scroll", "drag"]
    static func isAction(_ e: TapeEvent) -> Bool { e.source == "declared" && e.x != nil && e.y != nil && actionKinds.contains(e.kind) }

    /// Vrai si les actions annoncées n'ont pas été faites avec la vraie souris (elle en était loin à ces instants).
    public static func isSynthetic(events: [TapeEvent], pointer: [(t: Double, x: Double, y: Double)]) -> Bool {
        let actions = events.filter(isAction)
        guard !actions.isEmpty else { return false }
        let far = actions.filter { e in
            let before = pointer.last { $0.t <= e.t - 1 }
            let near = pointer.filter { $0.t > e.t - 1 && $0.t <= e.t + 0.3 } + (before.map { [$0] } ?? [])
            return !near.contains { hypot($0.x - e.x!, $0.y - e.y!) < 40 }
        }
        return far.count * 2 > actions.count
    }

    /// Événements à montrer : recalés sur l'instant où l'écran a réagi ; dans une prise d'IA, les clics de l'utilisateur sont retirés.
    public static func prepare(_ package: TapePackage) -> (events: [TapeEvent], pointer: [(t: Double, x: Double, y: Double)], synthetic: Bool) {
        let events = (try? EventLog.decode(Data(contentsOf: package.eventsURL))) ?? []
        let pointer = PointerTrack.decode((try? Data(contentsOf: package.pointerURL)) ?? Data()) ?? []
        guard isSynthetic(events: events, pointer: pointer), let meta = try? package.readMeta() else { return (events, pointer, false) }
        let shown = events.filter { $0.source == "declared" || $0.kind == "bounds" }
        return (ActionTiming.aligned(shown, package: package, meta: meta), pointer, true)
    }
}

/// Une IA annonce son action APRÈS l'avoir faite (0,6 s de retard mesuré en moyenne) : on retrouve l'instant réel par la première réaction de l'image.
public enum ActionTiming {
    static let before = 1.0, after = 0.4
    struct Cache: Codable { var version = 1; var marks: [Double]; var times: [Double] }

    static func aligned(_ events: [TapeEvent], package: TapePackage, meta: TapeMeta) -> [TapeEvent] {
        let idx = events.indices.filter { AIPointer.isAction(events[$0]) && events[$0].kind != "scroll" }
        let marks = idx.map { events[$0].t }
        let url = package.url.appendingPathComponent("timing.json")
        var times: [Double]
        if let c = (try? Data(contentsOf: url)).flatMap({ try? JSONDecoder().decode(Cache.self, from: $0) }), c.version == 1, c.marks == marks, c.times.count == marks.count {
            times = c.times
        } else {
            let geometry = GeometryTrack(meta: meta, events: events)
            let found = idx.map { i -> Double? in
                let e = events[i], n = geometry.normalize(x: e.x!, y: e.y!, at: e.t)
                return reaction(rawURL: package.rawURL, at: e.t, x: n.0, y: n.1)
            }
            times = resolve(marks: marks, found: found)
            if meta.state == nil || meta.state == "complete" { try? JSONEncoder().encode(Cache(marks: marks, times: times)).write(to: url, options: .atomic) }
        }
        var out = events
        for (k, i) in idx.enumerated() { out[i].t = times[k] }
        return out.sorted { $0.t < $1.t }
    }

    /// Réaction introuvable : le retard médian de la prise (s'il est connu par au moins 3 actions). L'ordre des actions est conservé.
    static func resolve(marks: [Double], found: [Double?]) -> [Double] {
        let lags = zip(marks, found).compactMap { m, f in f.map { $0 - m } }.sorted()
        let typical = lags.count >= 3 ? min(0, lags[lags.count / 2]) : 0
        var out: [Double] = []
        for (m, f) in zip(marks, found) { out.append(max(0, max(f ?? m + typical, (out.last ?? -1) + 0.05))) }
        return out
    }

    /// Premier changement de l'image près du point (à défaut, net changement ailleurs) précédé d'un moment calme.
    static func reaction(rawURL: URL, at mark: Double, x: Double, y: Double) -> Double? {
        let asset = AVURLAsset(url: rawURL)
        guard let track = asset.tracks(withMediaType: .video).first, let reader = try? AVAssetReader(asset: asset) else { return nil }
        let t0 = max(0, mark - before - 0.2)
        reader.timeRange = CMTimeRange(start: CMTime(seconds: t0, preferredTimescale: 600), duration: CMTime(seconds: mark + after - t0, preferredTimescale: 600))
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
        output.alwaysCopiesSampleData = false
        guard reader.canAdd(output) else { return nil }
        reader.add(output)
        guard reader.startReading() else { return nil }
        defer { reader.cancelReading() }
        var prevLocal: [UInt8] = [], prevGlobal: [UInt8] = [], samples: [(t: Double, local: Bool, global: Bool)] = []
        while let sample = output.copyNextSampleBuffer() {
            guard let px = CMSampleBufferGetImageBuffer(sample) else { continue }
            let t = CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(sample))
            let local = luma(px, CGRect(x: x - 0.05, y: y - 0.06, width: 0.1, height: 0.12), 64, 48)
            let global = luma(px, CGRect(x: 0, y: 0, width: 1, height: 1), 160, 100)
            if !prevLocal.isEmpty { samples.append((t, changed(prevLocal, local) > 0.015, changed(prevGlobal, global) > 0.015)) }
            prevLocal = local; prevGlobal = global
        }
        let window = samples.filter { $0.t >= mark - before - 0.2 }
        return firstOnset(window.map { ($0.t, $0.local) }) ?? firstOnset(window.map { ($0.t, $0.global) })
    }

    /// Début du premier changement après au moins 0,15 s de calme ; nil si l'image bouge sans arrêt (vidéo en lecture) ou pas du tout.
    static func firstOnset(_ s: [(t: Double, on: Bool)]) -> Double? {
        guard s.count > 4, Double(s.filter(\.on).count) / Double(s.count) < 0.6 else { return nil }
        var quietSince = s[0].on ? nil : Optional(s[0].t)
        for p in s {
            if p.on { if let q = quietSince, p.t - q >= 0.15 { return p.t }; quietSince = nil }
            else if quietSince == nil { quietSince = p.t }
        }
        return nil
    }

    private static func changed(_ a: [UInt8], _ b: [UInt8]) -> Double {
        var n = 0
        for i in a.indices where abs(Int(a[i]) - Int(b[i])) > 12 { n += 1 }
        return Double(n) / Double(max(1, a.count))
    }

    private static func luma(_ px: CVPixelBuffer, _ r: CGRect, _ cols: Int, _ rows: Int) -> [UInt8] {
        CVPixelBufferLockBaseAddress(px, .readOnly); defer { CVPixelBufferUnlockBaseAddress(px, .readOnly) }
        let w = CVPixelBufferGetWidthOfPlane(px, 0), h = CVPixelBufferGetHeightOfPlane(px, 0), stride = CVPixelBufferGetBytesPerRowOfPlane(px, 0)
        guard let base = CVPixelBufferGetBaseAddressOfPlane(px, 0)?.assumingMemoryBound(to: UInt8.self) else { return [UInt8](repeating: 0, count: cols * rows) }
        var out = [UInt8](); out.reserveCapacity(cols * rows)
        for j in 0..<rows {
            let y = min(h - 1, max(0, Int((r.minY + r.height * (CGFloat(j) + 0.5) / CGFloat(rows)) * CGFloat(h))))
            for i in 0..<cols {
                let x = min(w - 1, max(0, Int((r.minX + r.width * (CGFloat(i) + 0.5) / CGFloat(cols)) * CGFloat(w))))
                out.append(base[y * stride + x])
            }
        }
        return out
    }
}

/// Geste du pointeur, en temps du film : part tard, accélère vite, ralentit à l'approche, trajet légèrement courbe, se pose juste avant le clic, puis ne bouge plus.
public struct PointerPath {
    struct Stop { var c: Double; var x: Double; var y: Double; var press: Bool }
    struct Move { var c0: Double; var c1: Double; var from: CGPoint; var to: CGPoint; var bend: Double }

    let stops: [Stop]
    let moves: [Move]
    private let start: CGPoint
    private let size: CGSize                       // points : les distances se jugent à la taille réelle de la fenêtre
    static let settle = 0.14                       // temps posé avant le clic
    static let hold = 0.3                          // reste en place après le clic

    init?(actions: [(t: Double, nx: Double, ny: Double, kind: String)], timeline: FinishingSpec.Timeline, size: CGSize) {
        let s = actions.sorted { $0.t < $1.t }
            .filter { (0...1).contains($0.nx) && (0...1).contains($0.ny) }
            .map { Stop(c: timeline.outputTime(forSource: $0.t), x: $0.nx, y: $0.ny, press: ["click", "doubleclick", "rightclick", "drag"].contains($0.kind)) }
        guard let first = s.first, size.width > 0, size.height > 0 else { return nil }
        let target = CGPoint(x: first.x, y: first.y)
        // Au départ, la main repose un peu plus bas et vers le centre ; s'il n'y a pas le temps d'un geste, le pointeur est déjà là.
        var here = first.c < 0.6 ? target : CGPoint(x: min(0.9, max(0.1, first.x + (first.x < 0.6 ? 0.2 : -0.2))), y: min(0.9, max(0.1, first.y + (first.y < 0.7 ? 0.2 : -0.2))))
        start = here
        var out: [Move] = [], free = 0.0
        for stop in s {
            let to = CGPoint(x: stop.x, y: stop.y)
            let dx = (to.x - here.x) * size.width, dy = (to.y - here.y) * size.height, d = hypot(dx, dy)
            if d > 3 {
                let c1 = max(free + 0.12, stop.c - Self.settle)
                let c0 = max(free, c1 - Self.duration(d))
                let sign: Double = (dx * 0.7 + dy) >= 0 ? -1 : 1                  // la courbure suit le sens du geste, comme un poignet
                out.append(Move(c0: c0, c1: c1, from: here, to: to, bend: sign * min(42, d * 0.07)))
                here = to
            }
            free = max(free, stop.c + Self.hold)
        }
        stops = s; moves = out; self.size = size
    }

    /// Loi de Fitts : la durée croît comme le logarithme de la distance (cible d'environ 28 points).
    static func duration(_ d: Double) -> Double { min(1.15, max(0.32, 0.22 + 0.14 * log2(d / 28 + 1))) }

    /// Position (0…1 de l'image de la prise) à l'instant `c` du film.
    public func position(at c: Double) -> CGPoint {
        guard let m = moves.last(where: { $0.c0 <= c }) else { return start }
        if c >= m.c1 { return m.to }
        let x = pow((c - m.c0) / (m.c1 - m.c0), 0.82)                             // pic de vitesse avant la mi-course : élan rapide, approche prudente
        let u = x * x * x * (x * (6 * x - 15) + 10)
        let dx = (m.to.x - m.from.x) * size.width, dy = (m.to.y - m.from.y) * size.height, d = max(1e-6, hypot(dx, dy))
        let arc = m.bend * sin(.pi * u) * (1 - 0.35 * u)                          // courbe surtout marquée dans la première moitié
        return CGPoint(x: m.from.x + (dx * u - dy / d * arc) / size.width, y: m.from.y + (dy * u + dx / d * arc) / size.height)
    }

    /// Léger enfoncement du pointeur au clic (1 : normal).
    public func pressScale(at c: Double) -> Double {
        guard let s = stops.last(where: { $0.press && $0.c - 0.07 <= c }), c <= s.c + 0.16 else { return 1 }
        let k = c < s.c ? (c - s.c + 0.07) / 0.07 : 1 - (c - s.c) / 0.16
        return 1 - 0.14 * k * k * (3 - 2 * k)
    }
}

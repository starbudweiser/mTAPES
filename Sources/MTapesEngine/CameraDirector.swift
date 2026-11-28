import CoreGraphics
import Foundation

// Directeur de caméra : une caméra continue (plans large ou serré, glissements lents), au lieu d'une suite de zooms indépendants.
// Tout est calculé en TEMPS DU FILM (après accélération des temps morts) : c'est ce que voit le spectateur.

/// Limites de mouvement. Elles valent pour le plan automatique et pour les plans envoyés par une IA.
public enum CameraRules {
    public static let version = 2
    public static let minShot = 4.0                // durée minimale d'un plan serré (s de film)
    public static let minWide = 4.0                // un retour au plan large n'a lieu que s'il peut durer autant
    public static let movesPerMinute = 7.0
    public static let autoFocusShare = 0.35        // part du film en plan serré, plan automatique
    public static let aiFocusShare = 0.60          // l'IA a vu l'écran : plus de latitude
    public static let maxAutoScale = 1.6
    public static let maxAIScale = 1.8
    public static let minUsefulScale = 1.2         // en dessous, le mouvement ne vaut pas le déplacement
    public static let opening = 3.0                // le film s'ouvre toujours sur le plan large
    public static let lead = 0.6, tail = 1.6       // la caméra arrive avant l'action et reste après
    public static let legiblePixelsPerPoint = 1.35 // taille d'affichage visée d'un point d'écran, dans un film en 1080p

    public static func moveBudget(filmDuration: Double) -> Int { max(2, Int(filmDuration * movesPerMinute / 60)) }
}

/// Chemin de caméra : plateaux reliés par des mouvements. Le cadre (centre, largeur) est interpolé d'un bloc : pas de dézoom entre deux plans voisins.
public struct CameraPath {
    public struct View: Equatable { public var scale: Double; public var fx: Double; public var fy: Double }
    struct Plateau { var c0: Double; var c1: Double; var view: View; var wide: Bool }
    struct Move { var c0: Double; var c1: Double; var from: View; var to: View }

    let start: View
    let moves: [Move]
    let plateaus: [Plateau]
    public let duration: Double

    /// `viewWidth` : part de la largeur de la prise visible à l'échelle 1 (1, sauf recadrage vertical).
    public init(zooms: [FinishingSpec.Zoom], timeline: FinishingSpec.Timeline, fill: Bool = false, viewWidth: Double = 1) {
        let end = timeline.outputDuration
        duration = end
        func clamped(_ scale: Double, _ fx: Double, _ fy: Double) -> View {
            let s = max(1, scale), hx = min(0.5, viewWidth / s / 2), hy = 0.5 / s
            return View(scale: s, fx: min(1 - hx, max(hx, fx)), fy: min(1 - hy, max(hy, fy)))
        }
        let wide = clamped(1, 0.5, 0.5)

        var shots: [Plateau] = zooms.sorted { $0.t0 < $1.t0 }.compactMap { z in
            let a = timeline.outputTime(forSource: z.t0), b = timeline.outputTime(forSource: z.t1)
            return b > a ? Plateau(c0: a, c1: b, view: clamped(z.scale, z.fx, z.fy), wide: false) : nil
        }
        for i in shots.indices.dropLast() where shots[i].c1 > shots[i + 1].c0 { shots[i].c1 = max(shots[i].c0, shots[i + 1].c0) }

        var list: [Plateau] = []
        if fill {
            list = shots                                                         // vertical : pas de plan large, le cadre tient sa place
        } else {
            var cursor = 0.0
            for s in shots {
                if list.isEmpty {
                    if s.c0 > 2.5 { list.append(Plateau(c0: 0, c1: s.c0, view: wide, wide: true)) }
                } else if let last = list.last, s.c0 - cursor >= CameraRules.minWide + Self.moveDuration(last.view, wide) + Self.moveDuration(wide, s.view) {
                    list.append(Plateau(c0: cursor + Self.moveDuration(last.view, wide), c1: s.c0, view: wide, wide: true))
                }
                list.append(s); cursor = s.c1
            }
            if let last = list.last, end - last.c1 >= CameraRules.minWide + Self.moveDuration(last.view, wide) {
                list.append(Plateau(c0: last.c1 + Self.moveDuration(last.view, wide), c1: end, view: wide, wide: true))
            }
        }
        if list.isEmpty { list = [Plateau(c0: 0, c1: end, view: wide, wide: true)] }

        var out: [Move] = []
        var free = list[0].c0
        for (a, b) in zip(list, list.dropFirst()) where a.view != b.view {
            let c0 = max(free, b.c0 - Self.moveDuration(a.view, b.view))        // le mouvement se termine à l'arrivée du plan
            let c1 = max(c0 + 0.4, b.c0)
            out.append(Move(c0: c0, c1: c1, from: a.view, to: b.view)); free = c1
        }
        start = list[0].view; moves = out; plateaus = list
    }

    /// Durée d'un mouvement : plus long s'il va loin (vitesse apparente bornée).
    static func moveDuration(_ a: View, _ b: View) -> Double {
        let pan = hypot(a.fx - b.fx, a.fy - b.fy) * max(a.scale, b.scale)
        return min(1.8, max(0.9, 0.8 + 0.6 * pan + 0.5 * abs(log(a.scale / b.scale))))
    }

    /// Cadre à l'instant `c` du film.
    public func view(at c: Double) -> View {
        guard let m = moves.last(where: { $0.c0 <= c }) else { return start }
        if c >= m.c1 { return m.to }
        let x = (c - m.c0) / (m.c1 - m.c0), u = x * x * x * (x * (6 * x - 15) + 10)     // départ et arrivée sans à-coup
        let w = (1 - u) / m.from.scale + u / m.to.scale
        return View(scale: 1 / w, fx: m.from.fx + (m.to.fx - m.from.fx) * u, fy: m.from.fy + (m.to.fy - m.from.fy) * u)
    }
}

/// Ce que la caméra fait vivre au spectateur, mesuré sur le film (vaut pour l'ancien rendu comme pour le nouveau).
public struct CameraMetrics: Codable, Equatable {
    public var filmSeconds: Double
    public var moves: Int
    public var movesPerMinute: Double
    public var focusShare: Double          // part du film à plus de ×1,05
    public var shortestRest: Double        // plus court repos entre deux mouvements
    public var maxScale: Double
    public var peakSpeed: Double           // largeurs de cadre par seconde (déplacement + changement d'échelle)

    public static func measure(duration: Double, view: (Double) -> CameraPath.View) -> CameraMetrics {
        let dt = 1.0 / 60, n = max(1, Int(duration / dt))
        var moves = 0, focus = 0, maxScale = 1.0, peak = 0.0, shortest = duration, quiet = 0.0, moving = false
        var lastEnd: Double?
        var prev = view(0)
        for i in 1...n {
            let c = Double(i) * dt, v = view(c)
            let speed = (hypot(v.fx - prev.fx, v.fy - prev.fy) * v.scale + abs(log(v.scale / prev.scale))) / dt
            peak = max(peak, speed); maxScale = max(maxScale, v.scale)
            if v.scale > 1.05 { focus += 1 }
            if speed > 0.004 {
                if !moving { moving = true; moves += 1; if let e = lastEnd { shortest = min(shortest, c - e) } }
                quiet = 0
            } else if moving {
                quiet += dt
                if quiet > 0.1 { moving = false; lastEnd = c - quiet }
            }
            prev = v
        }
        func r(_ x: Double) -> Double { (x * 100).rounded() / 100 }
        return CameraMetrics(filmSeconds: r(duration), moves: moves, movesPerMinute: r(Double(moves) * 60 / max(1, duration)), focusShare: r(Double(focus) / Double(n)),
                             shortestRest: r(shortest), maxScale: r(maxScale), peakSpeed: r(peak))
    }
}

extension FinishingSpec {
    public func cameraPath(sourceDuration: Double, viewWidth: Double = 1) -> CameraPath {
        CameraPath(zooms: zooms, timeline: timeline(sourceDuration: sourceDuration), fill: canvas.fill, viewWidth: viewWidth)
    }

    public func cameraMetrics(sourceDuration: Double) -> CameraMetrics {
        let timeline = timeline(sourceDuration: sourceDuration)
        if camera == nil {                                                        // ancien rendu
            return CameraMetrics.measure(duration: timeline.outputDuration) { c in
                let z = zoomState(at: timeline.sourceTime(forOutput: c))
                let h = 0.5 / z.scale
                return .init(scale: z.scale, fx: min(1 - h, max(h, z.fx)), fy: min(1 - h, max(h, z.fy)))
            }
        }
        let path = cameraPath(sourceDuration: sourceDuration)
        return CameraMetrics.measure(duration: timeline.outputDuration) { path.view(at: $0) }
    }
}

public enum CameraDirector {
    struct Shot { var c0: Double; var c1: Double; var scale: Double; var fx: Double; var fy: Double; var score: Double; var source: String }

    /// Agrandissement utile : celui qui rend le texte de la fenêtre lisible dans le film (1 : déjà lisible).
    static func usefulScale(bounds b: [Double], canvas: FinishingSpec.Canvas) -> Double {
        let free = 1 - 2 * canvas.marginPercent / 100
        let w = Double(canvas.width) * free, h = Double(canvas.height) - Double(canvas.width) * (1 - free)
        let pxPerPoint = min(w / b[2], h / b[3]) * 1080 / Double(canvas.height)
        return CameraRules.legiblePixelsPerPoint / max(0.01, pxPerPoint)
    }

    /// Plans serrés du montage automatique. Une raison est exigée : image trop petite pour être lue ET plusieurs actions au même endroit (ou une saisie, un glisser).
    static func plan(_ input: Planner.Input, canvas: FinishingSpec.Canvas, speeds: [FinishingSpec.Speed], maxScale: Double = CameraRules.maxAutoScale) -> [FinishingSpec.Zoom] {
        let duration = input.meta.durationSeconds, b = input.meta.source.bounds
        guard b.count == 4, b[2] > 0, b[3] > 0, duration > 0 else { return [] }
        let timeline = FinishingSpec.Timeline(speeds: speeds, sourceDuration: duration)
        let geometry = GeometryTrack(meta: input.meta, events: input.events)

        struct Anchor { var c: Double; var x: Double; var y: Double; var strong: Bool }
        var anchors: [Anchor] = []
        for e in input.events.sorted(by: { $0.t < $1.t }) where ["click", "doubleclick", "rightclick", "type", "drag"].contains(e.kind) {
            guard let x = e.x, let y = e.y, e.t >= 0, e.t <= duration else { continue }
            let (nx, ny) = geometry.normalize(x: x, y: y, at: e.t)
            guard (0...1).contains(nx), (0...1).contains(ny) else { continue }
            let a = Anchor(c: timeline.outputTime(forSource: e.t), x: nx, y: ny, strong: e.kind == "type" || e.kind == "drag")
            // Le même clic annoncé par l'IA et détecté par l'appli ne compte qu'une fois.
            if let l = anchors.last, a.c - l.c < 0.4, hypot(a.x - l.x, a.y - l.y) < 0.05 { anchors[anchors.count - 1].strong = l.strong || a.strong; continue }
            anchors.append(a)
        }
        guard !anchors.isEmpty else { return [] }

        let wanted = canvas.fill ? 1 : min(maxScale, usefulScale(bounds: b, canvas: canvas))
        if !canvas.fill && wanted < CameraRules.minUsefulScale { return [] }
        let free = 1 - 2 * canvas.marginPercent / 100
        let fillAspect = Double(canvas.width) * free / max(1, Double(canvas.height) - Double(canvas.width) * (1 - free))
        let viewWidth = canvas.fill ? min(1, fillAspect / (b[2] / b[3])) : 1
        let least = canvas.fill ? 1 : CameraRules.minUsefulScale
        func fit(_ g: [Anchor]) -> Double {                                       // échelle à laquelle toutes les actions tiennent dans 70 % du cadre
            let sx = (g.map(\.x).max()! - g.map(\.x).min()!) / viewWidth, sy = g.map(\.y).max()! - g.map(\.y).min()!
            return 0.7 / max(sx, sy, 0.01)
        }
        var groups: [[Anchor]] = []
        for a in anchors {
            if let g = groups.last, a.c - g.last!.c < 8, fit(g + [a]) >= least { groups[groups.count - 1].append(a) } else { groups.append([a]) }
        }
        let shots = groups.compactMap { g -> Shot? in
            guard canvas.fill || g.count >= 2 || g.contains(where: \.strong) else { return nil }
            let c0 = max(canvas.fill ? 0 : CameraRules.opening, g.first!.c - CameraRules.lead), c1 = min(timeline.outputDuration, g.last!.c + CameraRules.tail)
            guard c1 > c0 else { return nil }
            var xs = g.map(\.x), ys = g.map(\.y), scale = canvas.fill ? 1 : min(wanted, fit(g))
            if !canvas.fill, let box = input.activity?(timeline.sourceTime(forOutput: c0), timeline.sourceTime(forOutput: c1)) {
                // Le résultat doit être dans le cadre avec l'action ; s'il est trop étalé, on reste large.
                xs += [box.minX, box.maxX]; ys += [box.minY, box.maxY]
                scale = min(scale, 0.95 / max(xs.max()! - xs.min()!, ys.max()! - ys.min()!))
                guard scale >= CameraRules.minUsefulScale else { return nil }
            }
            return Shot(c0: c0, c1: c1, scale: scale, fx: (xs.min()! + xs.max()!) / 2, fy: (ys.min()! + ys.max()!) / 2,
                        score: Double(g.count) + (g.contains(where: \.strong) ? 1 : 0), source: "auto")
        }
        if canvas.fill { return shots.map { zoom($0, timeline) } }                // vertical : suivre l'action est indispensable, rien n'est retiré
        return enforce(shots, timeline: timeline, focusShare: CameraRules.autoFocusShare).shots.map { zoom($0, timeline) }
    }

    /// Ramène des plans (envoyés par une IA) dans les limites ; renvoie ce qui a été corrigé.
    static func limit(_ zooms: [FinishingSpec.Zoom], timeline: FinishingSpec.Timeline, fill: Bool) -> (zooms: [FinishingSpec.Zoom], warnings: [String]) {
        var warnings: [String] = []
        let shots = zooms.sorted { $0.t0 < $1.t0 }.map { z -> Shot in
            var s = z.scale
            if s > CameraRules.maxAIScale { s = CameraRules.maxAIScale; warnings.append("zoom at \(Montage.r2(z.t0)) s: scale \(Montage.r2(z.scale)) reduced to \(s).") }
            let a = timeline.outputTime(forSource: z.t0), b = timeline.outputTime(forSource: z.t1)
            return Shot(c0: a, c1: b, scale: s, fx: z.fx, fy: z.fy, score: b - a, source: z.source)
        }
        if fill { return (shots.map { zoom($0, timeline) }, warnings) }
        let r = enforce(shots, timeline: timeline, focusShare: CameraRules.aiFocusShare)
        return (r.shots.map { zoom($0, timeline) }, warnings + r.warnings)
    }

    private static func zoom(_ s: Shot, _ t: FinishingSpec.Timeline) -> FinishingSpec.Zoom {
        .init(t0: t.sourceTime(forOutput: s.c0), t1: t.sourceTime(forOutput: s.c1), scale: s.scale, fx: s.fx, fy: s.fy, source: s.source)
    }

    /// Allonge les plans trop courts, puis retire les moins utiles jusqu'à tenir dans le budget (mouvements, part du film).
    static func enforce(_ input: [Shot], timeline: FinishingSpec.Timeline, focusShare: Double) -> (shots: [Shot], warnings: [String]) {
        let end = timeline.outputDuration
        var warnings: [String] = []
        func at(_ s: Shot) -> String { "\(Montage.r2(timeline.sourceTime(forOutput: s.c0))) s" }
        var shots: [Shot] = []
        for var s in input {
            if let l = shots.last, s.c0 < l.c1 { s.c0 = min(s.c1, l.c1) }
            if let l = shots.last, abs(l.scale - s.scale) < 0.1, hypot(l.fx - s.fx, l.fy - s.fy) * l.scale < 0.12, s.c0 - l.c1 < CameraRules.minWide {
                shots[shots.count - 1].c1 = s.c1; shots[shots.count - 1].score += s.score; continue      // même cadre : un seul plan
            }
            shots.append(s)
        }
        // Trop court : on allonge dans l'espace libre (après, puis avant).
        var kept: [Shot] = []
        for (i, shot) in shots.enumerated() {
            var s = shot
            if s.c1 - s.c0 < CameraRules.minShot {
                s.c1 = max(s.c1, min(s.c0 + CameraRules.minShot, i + 1 < shots.count ? shots[i + 1].c0 : end))
                s.c0 = min(s.c0, max(s.c1 - CameraRules.minShot, kept.last?.c1 ?? (shot.source == "auto" ? CameraRules.opening : 0)))
            }
            if s.c1 - s.c0 < CameraRules.minShot - 0.01 { warnings.append("zoom at \(at(shot)): too close to its neighbours to hold \(Int(CameraRules.minShot)) s on film, dropped."); continue }
            kept.append(s)
        }
        // Budget.
        let maxMoves = CameraRules.moveBudget(filmDuration: end)
        func state(_ list: [Shot]) -> (moves: Int, focus: Double) {
            let z = list.map { zoom($0, timeline) }
            let path = CameraPath(zooms: z, timeline: timeline)
            let m = CameraMetrics.measure(duration: end) { path.view(at: $0) }
            return (path.moves.count, m.focusShare)
        }
        while !kept.isEmpty {
            let s = state(kept)
            let tooMany = s.moves > maxMoves
            let alone = kept.count == 1 && kept[0].source != "auto"                // un seul plan voulu par l'IA : il n'y a rien à faire pomper
            guard tooMany || (s.focus > focusShare + 0.005 && !alone) else { break }
            let i = kept.indices.min { kept[$0].score < kept[$1].score }!
            warnings.append("zoom at \(at(kept[i])): dropped, \(tooMany ? "too many camera moves (max \(maxMoves) for this film)" : "over \(Int(focusShare * 100)) % of the film zoomed in").")
            kept.remove(at: i)
        }
        return (kept, warnings)
    }
}

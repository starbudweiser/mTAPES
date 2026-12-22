import CoreGraphics
import Foundation

// Finition : une prise brute (.tape) + un calque non destructif `finition.json` (zooms, temps morts accélérés, légendes, curseur, cadre).
// Le brut n'est jamais modifié ; le calque se recalcule à volonté (Planner) et se retouche à la main.

public struct FinishingSpec: Codable, Equatable {
    public struct Canvas: Codable, Equatable {
        public var width: Int
        public var height: Int
        public var fill: Bool                 // false : la prise tient entière dans le cadre ; true : recadrage « remplir » (vertical)
        public var marginPercent: Double      // marge autour de la prise, en % de la largeur du canevas
        public var cornerRadius: Double       // en pixels du canevas
        public var shadow: Bool
        public var backgroundTop: [Double]    // RGB 0…1
        public var backgroundBottom: [Double]
        public init(width: Int, height: Int, fill: Bool, marginPercent: Double, cornerRadius: Double, shadow: Bool,
                    backgroundTop: [Double], backgroundBottom: [Double]) {
            self.width = width; self.height = height; self.fill = fill; self.marginPercent = marginPercent
            self.cornerRadius = cornerRadius; self.shadow = shadow; self.backgroundTop = backgroundTop; self.backgroundBottom = backgroundBottom
        }
    }

    public struct Cursor: Codable, Equatable {
        public var show: Bool
        public var sizePercent: Double        // 100 = 22 px à 1920 de large
        public var smoothing: Double          // constante de temps en secondes (0 : brut)
        public var ripple: Bool
        public var style: String?             // CursorStyle (absent : flèche)
        public var color: [Double]?           // RGB 0…1 (absent : blanc)
        public var click: String?             // ClickEffect (absent : anneau)
        public var halo: Bool?
        public var shadow: Bool?
        public init(show: Bool = true, sizePercent: Double = 140, smoothing: Double = 0.07, ripple: Bool = true) {
            self.show = show; self.sizePercent = sizePercent; self.smoothing = smoothing; self.ripple = ripple
        }
    }

    public struct Zoom: Codable, Equatable {
        public var t0: Double                 // début du plateau, en secondes de la prise
        public var t1: Double
        public var scale: Double
        public var fx: Double                 // centre, 0…1 dans l'image de la prise (origine en haut à gauche)
        public var fy: Double
        public var source: String             // "auto" | "manual"
        public init(t0: Double, t1: Double, scale: Double, fx: Double, fy: Double, source: String = "auto") {
            self.t0 = t0; self.t1 = t1; self.scale = scale; self.fx = fx; self.fy = fy; self.source = source
        }
    }

    public struct Speed: Codable, Equatable {
        public var t0: Double
        public var t1: Double
        public var factor: Double
        public init(t0: Double, t1: Double, factor: Double) { self.t0 = t0; self.t1 = t1; self.factor = factor }
    }

    public struct Caption: Codable, Equatable {
        public var t0: Double
        public var t1: Double
        public var text: String
        public init(t0: Double, t1: Double, text: String) { self.t0 = t0; self.t1 = t1; self.text = text }
    }

    /// Passage retiré du film (raté, attente). Secondes de la prise ; le brut n'est pas touché.
    public struct Cut: Codable, Equatable {
        public var t0: Double
        public var t1: Double
        public init(t0: Double, t1: Double) { self.t0 = t0; self.t1 = t1 }
    }

    /// Zone masquée (adresse, jeton, nom). Rectangle 0…1 dans l'image de la prise, origine en haut à gauche.
    public struct Blur: Codable, Equatable {
        public var t0: Double
        public var t1: Double
        public var x: Double
        public var y: Double
        public var width: Double
        public var height: Double
        public var opaque: Bool?              // aplat plein au lieu du flou : rien ne se devine (mot de passe, jeton)
        public init(t0: Double, t1: Double, x: Double, y: Double, width: Double, height: Double, opaque: Bool? = nil) {
            self.t0 = t0; self.t1 = t1; self.x = x; self.y = y; self.width = width; self.height = height; self.opaque = opaque
        }
    }

    /// Son : les pistes enregistrées sont reprises à vitesse normale seulement (les temps morts accélérés sont muets : pas de voix déformée).
    public struct Audio: Codable, Equatable {
        public var enabled: Bool
        public var micGain: Double            // 0…2
        public var systemGain: Double         // 0…2
        public init(enabled: Bool = true, micGain: Double = 1, systemGain: Double = 0.7) { self.enabled = enabled; self.micGain = micGain; self.systemGain = systemGain }
    }

    public var version = 1
    public var preset: String
    public var fps: Int
    public var canvas: Canvas
    public var cursor: Cursor
    public var easeSeconds: Double
    public var zooms: [Zoom]
    public var speeds: [Speed]
    public var captions: [Caption]
    public var colors: String?                // srgb | p3 : espace du film (absent : celui de la prise)
    public var camera: Int?                   // 2 : caméra continue (CameraPath) ; absent : montage ancien, rendu comme avant
    public var audio: Audio?                  // absent : valeurs par défaut (son repris s'il existe)
    public var cuts: [Cut]?                   // passages retirés
    public var blurs: [Blur]?                 // zones masquées, dans tous les exports

    /// Coupes triées, réunies et bornées à la prise ; celles qui laisseraient moins d'une seconde de film sont ignorées.
    public static func normalized(_ cuts: [Cut], sourceDuration: Double) -> [Cut] {
        var out: [Cut] = [], removed = 0.0
        for c in cuts.sorted(by: { $0.t0 < $1.t0 }) {
            let a = max(out.last?.t1 ?? 0, c.t0), b = min(sourceDuration, c.t1)
            guard b > a, sourceDuration - removed - (b - a) >= 1 else { continue }
            removed += b - a
            if let last = out.last, a <= last.t1 { out[out.count - 1].t1 = b } else { out.append(Cut(t0: a, t1: b)) }
        }
        return out
    }

    public init(preset: String, fps: Int, canvas: Canvas, cursor: Cursor = .init(), easeSeconds: Double = 0.45,
                zooms: [Zoom] = [], speeds: [Speed] = [], captions: [Caption] = []) {
        self.preset = preset; self.fps = fps; self.canvas = canvas; self.cursor = cursor; self.easeSeconds = easeSeconds
        self.zooms = zooms; self.speeds = speeds; self.captions = captions
    }
}

extension FinishingSpec {
    /// Mêmes retouches (zooms, accélérations, légendes, curseur), cadre et cadence de la destination demandée.
    public func adapted(to preset: FinishingPreset) -> FinishingSpec {
        guard self.preset != preset.rawValue else { return self }
        var s = self
        s.preset = preset.rawValue; s.fps = preset.fps; s.canvas = preset.canvas
        return s
    }
}

/// Préréglages de destination : un nom d'usage, un format, un cadre.
public enum FinishingPreset: String, CaseIterable {
    case readme      // page de présentation GitHub : 16:9, 1280 × 720, GIF léger ou MP4
    case release     // publication d'une version : 16:9, 1920 × 1080, MP4
    case short       // vidéo verticale pour les réseaux : 9:16, 1080 × 1920, MP4
    case plain       // capture simple : taille d'origine de la prise, ni zoom, ni accéléré, ni cadre (le cadre réel est calculé par `Finisher.plainSpec`)

    public var canvas: FinishingSpec.Canvas {
        let top = [0.23, 0.17, 0.42], bottom = [0.12, 0.31, 0.48]       // violet vers bleu, comme les maquettes
        switch self {
        case .readme: return .init(width: 1280, height: 720, fill: false, marginPercent: 5, cornerRadius: 12, shadow: true, backgroundTop: top, backgroundBottom: bottom)
        case .release: return .init(width: 1920, height: 1080, fill: false, marginPercent: 5, cornerRadius: 18, shadow: true, backgroundTop: top, backgroundBottom: bottom)
        case .short: return .init(width: 1080, height: 1920, fill: true, marginPercent: 4, cornerRadius: 28, shadow: true, backgroundTop: top, backgroundBottom: bottom)
        case .plain: return .init(width: 1920, height: 1080, fill: false, marginPercent: 0, cornerRadius: 0, shadow: false, backgroundTop: [0, 0, 0], backgroundBottom: [0, 0, 0])
        }
    }
    public var fps: Int { self == .readme ? 30 : 60 }
}

// MARK: - Géométrie de la zone filmée

/// Où se trouvait la zone filmée pendant la prise : une fenêtre déplacée change l'origine (événements « bounds »),
/// la taille reste celle du départ (la toile de la prise ne change pas). Sert à placer curseur, clics et zooms dans l'image.
public struct GeometryTrack {
    public let base: [Double]                    // x, y, largeur, hauteur du départ (points, repère écran)
    let steps: [(t: Double, x: Double, y: Double)]

    public init(meta: TapeMeta, events: [TapeEvent]) {
        base = meta.source.bounds
        steps = events.filter { $0.kind == "bounds" }.compactMap { e -> (t: Double, x: Double, y: Double)? in
            guard let parts = e.label?.split(separator: ",").compactMap({ Double($0) }), parts.count >= 2 else { return nil }
            return (e.t, parts[0], parts[1])
        }.sorted { $0.t < $1.t }
    }

    public func origin(at t: Double) -> (x: Double, y: Double) {
        var o = (x: base.count == 4 ? base[0] : 0, y: base.count == 4 ? base[1] : 0)
        for s in steps { if s.t <= t { o = (s.x, s.y) } else { break } }
        return o
    }

    /// Position d'un point de l'écran dans l'image de la prise, 0…1 (origine en haut à gauche).
    public func normalize(x: Double, y: Double, at t: Double) -> (Double, Double) {
        guard base.count == 4 else { return (x, y) }
        let o = origin(at: t)
        return ((x - o.x) / max(1, base[2]), (y - o.y) / max(1, base[3]))
    }
}

// MARK: - Temps

extension FinishingSpec {
    /// Correspondance temps de la prise (source) ↔ temps du film (après accélération des temps morts).
    public struct Timeline {
        struct Piece { var s0: Double; var s1: Double; var c0: Double; var factor: Double }
        var pieces: [Piece] = []
        public private(set) var outputDuration = 0.0

        private var cuts: [Cut] = []

        /// L'instant de la prise est-il dans un passage retiré ?
        public func isCut(_ s: Double) -> Bool { cuts.contains { s >= $0.t0 && s < $0.t1 } }

        public init(speeds: [Speed], cuts: [Cut] = [], sourceDuration: Double) {
            var cursor = 0.0, out = 0.0
            for sp in speeds.sorted(by: { $0.t0 < $1.t0 }) {
                let a = max(cursor, sp.t0), b = min(sourceDuration, sp.t1)
                guard b > a, sp.factor > 0 else { continue }
                if a > cursor { pieces.append(Piece(s0: cursor, s1: a, c0: out, factor: 1)); out += a - cursor }
                pieces.append(Piece(s0: a, s1: b, c0: out, factor: sp.factor)); out += (b - a) / sp.factor
                cursor = b
            }
            if sourceDuration > cursor { pieces.append(Piece(s0: cursor, s1: sourceDuration, c0: out, factor: 1)); out += sourceDuration - cursor }
            outputDuration = out
            self.cuts = FinishingSpec.normalized(cuts, sourceDuration: sourceDuration)
            guard !self.cuts.isEmpty else { return }
            var kept: [Piece] = []
            out = 0
            func keep(_ a: Double, _ b: Double, _ factor: Double) {
                guard b - a > 1e-6 else { return }
                kept.append(Piece(s0: a, s1: b, c0: out, factor: factor)); out += (b - a) / factor
            }
            for p in pieces {
                var a = p.s0
                for c in self.cuts where c.t1 > a && c.t0 < p.s1 {
                    keep(a, min(c.t0, p.s1), p.factor); a = max(a, c.t1)
                }
                keep(a, p.s1, p.factor)
            }
            pieces = kept
            outputDuration = out
        }

        public func sourceTime(forOutput c: Double) -> Double {
            for p in pieces {
                let len = (p.s1 - p.s0) / p.factor
                if c < p.c0 + len || p.s1 == pieces.last?.s1 { return min(p.s1, p.s0 + max(0, c - p.c0) * p.factor) }
            }
            return pieces.last?.s1 ?? 0
        }

        public func outputTime(forSource s: Double) -> Double {
            for p in pieces where s <= p.s1 { return p.c0 + max(0, s - p.s0) / p.factor }
            return outputDuration
        }
    }

    public func timeline(sourceDuration: Double) -> Timeline { Timeline(speeds: speeds, cuts: cuts ?? [], sourceDuration: sourceDuration) }

    /// Zoom à l'instant `t` (secondes de la prise) : échelle et centre, avec entrée et sortie adoucies.
    public func zoomState(at t: Double) -> (scale: Double, fx: Double, fy: Double) {
        func smooth(_ x: Double) -> Double { let c = min(1, max(0, x)); return c * c * (3 - 2 * c) }
        var weightSum = 0.0, fx = 0.0, fy = 0.0, boost = 0.0
        for z in zooms {
            let e = max(0.01, easeSeconds)
            let w: Double
            if t < z.t0 { w = smooth((t - (z.t0 - e)) / e) } else if t <= z.t1 { w = 1 } else { w = smooth(1 - (t - z.t1) / e) }
            guard w > 0 else { continue }
            let amount = w * (z.scale - 1)
            boost = max(boost, amount)
            weightSum += amount; fx += z.fx * amount; fy += z.fy * amount
        }
        guard weightSum > 0 else { return (1, 0.5, 0.5) }
        return (1 + boost, fx / weightSum, fy / weightSum)
    }
}

// MARK: - Planner

public enum Planner {
    public struct Input {
        public var meta: TapeMeta
        public var events: [TapeEvent]
        /// Zone de l'image qui change entre deux instants de la prise (nil : inconnue ou rien).
        public var activity: ((Double, Double) -> CGRect?)?
        public init(meta: TapeMeta, events: [TapeEvent], activity: ((Double, Double) -> CGRect?)? = nil) { self.meta = meta; self.events = events; self.activity = activity }
    }

    static let actionKinds: Set<String> = ["click", "doubleclick", "rightclick", "type", "key", "scroll", "drag"]

    /// Construit le calque de finition d'une prise : plans de caméra (CameraDirector), temps morts accélérés, légendes tirées des libellés annoncés.
    public static func plan(_ input: Input, preset: FinishingPreset, ratio: String? = nil, maxScale: Double = CameraRules.maxAutoScale) -> FinishingSpec {
        var canvas = preset.canvas
        if let ratio, ratio == "9:16", preset != .short { canvas = FinishingPreset.short.canvas }
        else if let ratio, ratio == "16:9", preset == .short { canvas = FinishingPreset.release.canvas }
        var spec = FinishingSpec(preset: preset.rawValue, fps: preset.fps, canvas: canvas)

        let duration = input.meta.durationSeconds
        let b = input.meta.source.bounds
        spec.camera = CameraRules.version
        guard b.count == 4, b[2] > 0, b[3] > 0, duration > 0 else { return spec }

        // Temps morts : plus de 3 s sans action ni légende (hors des zooms) -> accéléré ×4, avec 0,8 s de marge de chaque côté.
        var marks = input.events.filter { actionKinds.contains($0.kind) || $0.source == "declared" }.map(\.t)
        marks.append(contentsOf: [0, duration])
        marks = Array(Set(marks)).sorted()
        for (a, c) in zip(marks, marks.dropFirst()) where c - a > 3.0 {
            let s0 = a + 0.8, s1 = c - 0.8
            if s1 - s0 > 1.0 { spec.speeds.append(.init(t0: s0, t1: s1, factor: 4)) }
        }

        // Légendes : libellés annoncés par l'IA (jamais inventés).
        for e in input.events where e.source == "declared" {
            guard let label = e.label?.trimmingCharacters(in: .whitespacesAndNewlines), !label.isEmpty, e.t <= duration else { continue }
            spec.captions.append(.init(t0: max(0, e.t - 0.1), t1: min(duration, e.t + 2.4), text: label))
        }
        spec.captions.sort { $0.t0 < $1.t0 }
        spec.zooms = CameraDirector.plan(input, canvas: canvas, speeds: spec.speeds, maxScale: maxScale)      // après les accélérations : la caméra se règle en temps du film
        return spec
    }
}

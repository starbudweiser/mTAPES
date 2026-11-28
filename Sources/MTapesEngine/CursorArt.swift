import CoreGraphics
import CoreImage
import Foundation

// Bibliothèque de pointeurs du film : formes dessinées ici (vectorielles, aucune image externe), couleur, ombre, halo et effet de clic.

public enum CursorStyle: String, CaseIterable, Codable {
    case arrow, modern, hand, pen, dot, ring, crosshair, pixel
}

public enum ClickEffect: String, CaseIterable, Codable {
    case none, ring, pulse, double, spark
}

extension FinishingSpec.Cursor {
    public var styleValue: CursorStyle { style.flatMap(CursorStyle.init) ?? .arrow }
    /// `ripple` reste l'interrupteur des montages anciens.
    public var clickValue: ClickEffect { ripple ? (click.flatMap(ClickEffect.init) ?? .ring) : .none }
    public var rgb: [Double] { color.flatMap { $0.count == 3 ? $0 : nil } ?? [1, 1, 1] }

    /// « #RRGGBB » (ou « RRGGBB ») vers 0…1 ; nil si illisible.
    public static func rgb(hex: String) -> [Double]? {
        let h = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard h.count == 6, h.allSatisfy(\.isHexDigit), let v = Int(h, radix: 16) else { return nil }
        return [Double(v >> 16 & 255) / 255, Double(v >> 8 & 255) / 255, Double(v & 255) / 255]
    }
}

public enum CursorArt {
    public struct Sprite { public var image: CGImage; public var hot: CGPoint }        // hot : pointe, en pixels, origine en bas à gauche

    static let unit: CGFloat = 22                       // hauteur de dessin d'une flèche
    private static func color(_ c: [Double], _ a: CGFloat = 1) -> CGColor { CGColor(srgbRed: c[0], green: c[1], blue: c[2], alpha: a) }
    static func isLight(_ c: [Double]) -> Bool { 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2] > 0.5 }
    private static func edge(_ c: [Double]) -> CGColor { isLight(c) ? CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.9) : CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1) }

    static func context(_ w: Int, _ h: Int) -> CGContext? {
        CGContext(data: nil, width: max(1, w), height: max(1, h), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    }

    /// Pointeur dessiné pour une hauteur de flèche donnée (pixels).
    public static func sprite(style: CursorStyle, rgb: [Double], height: CGFloat, shadow: Bool = false) -> Sprite? {
        let k = height / unit, box: CGFloat = 44, pad: CGFloat = 13                     // boîte de 44 unités, pointe à (13, 13) depuis le haut : contour et ombre jamais rognés
        let side = Int(ceil(box * k))
        guard let ctx = context(side, side) else { return nil }
        ctx.translateBy(x: 0, y: CGFloat(side)); ctx.scaleBy(x: k, y: -k); ctx.translateBy(x: pad, y: pad)      // unités, y vers le bas, origine à la pointe
        ctx.setLineJoin(.round); ctx.setLineCap(.round)
        if shadow { ctx.setShadow(offset: CGSize(width: 0, height: -1.6 * k), blur: 3.2 * k, color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.45)) }
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        draw(style, rgb, ctx)
        ctx.endTransparencyLayer()
        guard let image = ctx.makeImage() else { return nil }
        return Sprite(image: image, hot: CGPoint(x: pad * k, y: CGFloat(side) - pad * k))
    }

    private static func draw(_ style: CursorStyle, _ rgb: [Double], _ ctx: CGContext) {
        let fill = color(rgb), line = edge(rgb)
        /// Contour d'abord pour toutes les formes, puis remplissage : elles se soudent.
        func shape(_ paths: [CGPath], outline: CGFloat, round: CGFloat = 0) {
            ctx.setStrokeColor(line); ctx.setLineWidth(2 * outline + round)
            for p in paths { ctx.addPath(p); ctx.strokePath() }
            ctx.setFillColor(fill); ctx.setStrokeColor(fill); ctx.setLineWidth(max(0.01, round))
            for p in paths { ctx.addPath(p); ctx.drawPath(using: round > 0 ? .fillStroke : .fill) }
        }
        func poly(_ pts: [(CGFloat, CGFloat)]) -> CGPath {
            let p = CGMutablePath(); p.addLines(between: pts.map { CGPoint(x: $0.0, y: $0.1) }); p.closeSubpath(); return p
        }
        func capsule(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat? = nil) -> CGPath {
            CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r ?? min(w, h) / 2, cornerHeight: r ?? min(w, h) / 2, transform: nil)
        }
        switch style {
        case .arrow:
            let p = poly([(0, 0), (0, 16), (4, 12.5), (7, 19.5), (10, 18.2), (7.2, 11.5), (12.5, 11.5)])
            ctx.setFillColor(fill); ctx.setStrokeColor(line); ctx.setLineWidth(1.3); ctx.addPath(p); ctx.drawPath(using: .fillStroke)
        case .modern:
            shape([poly([(1.2, 1.2), (5.6, 17.2), (8.9, 10.4), (16, 7.6)])], outline: 1.1, round: 2.6)
        case .hand:
            var tilt = CGAffineTransform(translationX: -4.2, y: 12.5).rotated(by: -0.62)
            let thumb = capsule(0, 0, 3.6, 9, 1.8).copy(using: &tilt)!
            shape([capsule(-1.7, 0, 3.4, 14), capsule(1.5, 6.6, 3.3, 8), capsule(4.6, 7.2, 3.3, 8), capsule(7.6, 8.2, 3.0, 8), thumb, capsule(-1.7, 9.5, 12.3, 11.5, 4.2)], outline: 1.1)
            ctx.setStrokeColor(line.copy(alpha: 0.45)!); ctx.setLineWidth(0.7)
            for x in [1.6, 4.7, 7.7] as [CGFloat] { ctx.move(to: CGPoint(x: x, y: 10.2)); ctx.addLine(to: CGPoint(x: x, y: 13.6)) }
            ctx.strokePath()
        case .pen:
            let body = poly([(0, 0), (1.6, 6.2), (14.2, 18.8), (18.8, 14.2), (6.2, 1.6)])
            shape([body], outline: 1.1, round: 0.8)
            ctx.setFillColor(line); ctx.addPath(poly([(0, 0), (0.75, 2.9), (2.9, 0.75)])); ctx.fillPath()
            ctx.setStrokeColor(line.copy(alpha: 0.6)!); ctx.setLineWidth(0.8)
            ctx.move(to: CGPoint(x: 1.6, y: 6.2)); ctx.addLine(to: CGPoint(x: 6.2, y: 1.6)); ctx.move(to: CGPoint(x: 11.8, y: 16.4)); ctx.addLine(to: CGPoint(x: 16.4, y: 11.8)); ctx.strokePath()
        case .dot:
            let r = CGRect(x: -7, y: -7, width: 14, height: 14)
            ctx.setFillColor(color(rgb, 0.55)); ctx.fillEllipse(in: r)
            ctx.setStrokeColor(line.copy(alpha: 0.55)!); ctx.setLineWidth(1); ctx.strokeEllipse(in: r.insetBy(dx: -0.4, dy: -0.4))
            ctx.setStrokeColor(fill); ctx.setLineWidth(1.4); ctx.strokeEllipse(in: r.insetBy(dx: 0.8, dy: 0.8))
        case .ring:
            let r = CGRect(x: -6.2, y: -6.2, width: 12.4, height: 12.4)
            ctx.setStrokeColor(line.copy(alpha: 0.8)!); ctx.setLineWidth(3.8); ctx.strokeEllipse(in: r)
            ctx.setStrokeColor(fill); ctx.setLineWidth(2.2); ctx.strokeEllipse(in: r)
            ctx.setFillColor(fill); ctx.fillEllipse(in: CGRect(x: -1.2, y: -1.2, width: 2.4, height: 2.4))
        case .crosshair:
            func cross() {
                for (a, b) in [((-7.2, 0.0), (-2.2, 0.0)), ((2.2, 0.0), (7.2, 0.0)), ((0.0, -7.2), (0.0, -2.2)), ((0.0, 2.2), (0.0, 7.2))] {
                    ctx.move(to: CGPoint(x: a.0, y: a.1)); ctx.addLine(to: CGPoint(x: b.0, y: b.1))
                }
                ctx.strokePath()
            }
            ctx.setStrokeColor(line); ctx.setLineWidth(3.4); cross()
            ctx.setStrokeColor(fill); ctx.setLineWidth(1.7); cross()
            ctx.setFillColor(fill); ctx.fillEllipse(in: CGRect(x: -0.9, y: -0.9, width: 1.8, height: 1.8))
        case .pixel:
            // Flèche « 8 bits » : X contour, o remplissage.
            let rows = ["X", "XX", "XoX", "XooX", "XoooX", "XooooX", "XoooooX", "XooooooX", "XoooXXXX", "XoXooX", "XX XooX", "X  XooX", "    XX"]
            let s: CGFloat = 1.6
            ctx.setShouldAntialias(false)
            for (j, r) in rows.enumerated() { for (i, ch) in r.enumerated() where ch != " " {
                ctx.setFillColor(ch == "X" ? line : fill); ctx.fill(CGRect(x: CGFloat(i) * s, y: CGFloat(j) * s, width: s + 0.02, height: s + 0.02))
            } }
            ctx.setShouldAntialias(true)
        }
    }

    /// Effet de clic, centré dans un carré de 128 (rayon utile 58) ; teinté, avec un liseré qui le rend visible sur tous les fonds.
    static func clickImage(_ effect: ClickEffect, rgb: [Double]) -> CGImage? {
        guard effect != .none, let ctx = context(128, 128) else { return nil }
        let c = color(rgb), dark = isLight(rgb) ? CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.28) : CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.35)
        let r = CGRect(x: 8, y: 8, width: 112, height: 112)
        switch effect {
        case .none: break
        case .ring, .double:
            ctx.setStrokeColor(dark); ctx.setLineWidth(13); ctx.strokeEllipse(in: r)
            ctx.setStrokeColor(c); ctx.setLineWidth(8); ctx.strokeEllipse(in: r)
        case .pulse:
            ctx.setFillColor(c.copy(alpha: 0.5)!); ctx.fillEllipse(in: r)
            ctx.setStrokeColor(dark); ctx.setLineWidth(3); ctx.strokeEllipse(in: r)
        case .spark:
            ctx.setLineCap(.round)
            for (w, col) in [(CGFloat(13), dark), (8, c)] {
                ctx.setStrokeColor(col); ctx.setLineWidth(w)
                for i in 0..<8 {
                    let a = CGFloat(i) * .pi / 4 + .pi / 8
                    ctx.move(to: CGPoint(x: 64 + cos(a) * 34, y: 64 + sin(a) * 34)); ctx.addLine(to: CGPoint(x: 64 + cos(a) * 54, y: 64 + sin(a) * 54))
                }
                ctx.strokePath()
            }
        }
        return ctx.makeImage()
    }

    /// Halo doux sous le pointeur (carré de 256).
    static let haloRadius: CGFloat = 1.25               // en hauteurs de pointeur ; léger : le bouton visé doit rester lisible
    static func haloImage(rgb: [Double]) -> CGImage? {
        guard let ctx = context(256, 256) else { return nil }
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: [color(rgb, 0.2), color(rgb, 0.15), color(rgb, 0)] as CFArray, locations: [0, 0.72, 1])!
        ctx.drawRadialGradient(g, startCenter: CGPoint(x: 128, y: 128), startRadius: 0, endCenter: CGPoint(x: 128, y: 128), endRadius: 128, options: [])
        return ctx.makeImage()
    }

    /// Couleur du halo et des effets : celle du pointeur ; jaune pour le halo d'un pointeur blanc ou noir.
    static func haloColor(_ rgb: [Double]) -> [Double] {
        let spread = (rgb.max() ?? 0) - (rgb.min() ?? 0)
        return spread < 0.12 ? [1, 0.82, 0.2] : rgb
    }

    /// Aperçu pour l'interface : le pointeur (et, si demandé, son halo et un effet de clic figé) dans une image transparente, pointe au centre.
    public static func preview(_ cursor: FinishingSpec.Cursor, size: CGSize, height: CGFloat, effects: Bool) -> CGImage? {
        guard let ctx = context(Int(size.width), Int(size.height)) else { return nil }
        // Les formes à pointe s'étendent vers le bas à droite : on recentre le dessin dans l'image.
        let centered: Set<CursorStyle> = [.dot, .ring, .crosshair]
        let off = centered.contains(cursor.styleValue) || effects ? 0 : height * 0.4
        let p = CGPoint(x: size.width / 2 - off * 0.8, y: size.height / 2 + off)
        if effects, cursor.halo == true, let h = haloImage(rgb: haloColor(cursor.rgb)) {
            let r = height * haloRadius; ctx.draw(h, in: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
        }
        if effects, let click = clickImage(cursor.clickValue, rgb: cursor.rgb) {
            ctx.saveGState(); ctx.setAlpha(0.75)
            for r in cursor.clickValue == .double ? [height * 1.3, height * 0.75] : [height * 1.1] { ctx.draw(click, in: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)) }
            ctx.restoreGState()
        }
        guard cursor.show, let s = sprite(style: cursor.styleValue, rgb: cursor.rgb, height: height, shadow: cursor.shadow ?? false) else { return ctx.makeImage() }
        ctx.draw(s.image, in: CGRect(x: p.x - s.hot.x, y: p.y - s.hot.y, width: CGFloat(s.image.width), height: CGFloat(s.image.height)))
        return ctx.makeImage()
    }
}

/// Pointeur choisi pour les prochaines prises : partagé entre l'appli et le serveur MCP (programmes distincts), donc dans un fichier.
public enum CursorDefaults {
    static func url() -> URL? {
        guard let id = Bundle.main.bundleIdentifier, id.hasPrefix("fr.stephan.mtapes") else { return nil }       // essais et outils hors de l'appli : aucun réglage personnel
        return URL(fileURLWithPath: ControlPaths.socketPath(dev: id.hasSuffix(".dev"))).deletingLastPathComponent().appendingPathComponent("pointer.json")
    }
    public static func load() -> FinishingSpec.Cursor? { url().flatMap { load(from: $0) } }
    public static func save(_ c: FinishingSpec.Cursor) throws { if let u = url() { try save(c, to: u) } }

    /// Pointeur réellement rendu : celui de la prise s'il a été choisi, sinon celui de toutes les prises (un pointeur masqué le reste).
    public static func effective(_ c: FinishingSpec.Cursor) -> FinishingSpec.Cursor { effective(c, default: load()) }
    static func effective(_ c: FinishingSpec.Cursor, default d: FinishingSpec.Cursor?) -> FinishingSpec.Cursor {
        guard c.style == nil, var d else { return c }
        d.show = d.show && c.show
        return d
    }

    static func load(from u: URL) -> FinishingSpec.Cursor? { (try? Data(contentsOf: u)).flatMap { try? JSONDecoder().decode(FinishingSpec.Cursor.self, from: $0) } }
    static func save(_ c: FinishingSpec.Cursor, to u: URL) throws {
        try FileManager.default.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try JSONEncoder().encode(c).write(to: u, options: .atomic)
    }
}

import AVFoundation
import Foundation
import Vision

// Masques précis : la lecture du texte à l'écran (Vision, sur l'appareil) donne les rectangles au pixel près.

public enum TextFinder {
    /// Rectangles (0…1, origine en haut à gauche) des lignes de texte de l'image ; avec `query`, seulement les passages qui le contiennent.
    public static func boxes(in image: CGImage, matching query: String? = nil, region: CGRect? = nil) -> [CGRect] {
        // La zone est découpée avant la lecture : un petit texte y est bien mieux reconnu.
        let full = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        var crop = full
        if let region {
            crop = CGRect(x: region.minX * full.width, y: region.minY * full.height, width: region.width * full.width, height: region.height * full.height).integral.intersection(full)
        }
        guard crop.width >= 4, crop.height >= 4, let part = image.cropping(to: crop) else { return [] }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        try? VNImageRequestHandler(cgImage: part).perform([request])
        var out: [CGRect] = []
        for observation in request.results ?? [] {
            guard let best = observation.topCandidates(1).first else { continue }
            var found: [CGRect] = []
            if let query {
                var from = best.string.startIndex
                while let range = best.string.range(of: query, options: [.caseInsensitive, .diacriticInsensitive], range: from..<best.string.endIndex) {
                    if let box = try? best.boundingBox(for: range) { found.append(box.boundingBox) }
                    from = range.upperBound
                }
            } else {
                found = [observation.boundingBox]
            }
            for b in found {                                        // Vision compte depuis le bas
                let r = CGRect(x: crop.minX + b.minX * crop.width, y: crop.minY + (1 - b.maxY) * crop.height, width: b.width * crop.width, height: b.height * crop.height)
                let pad = r.height * 0.12
                let p = r.insetBy(dx: -pad, dy: -pad).intersection(full)
                out.append(CGRect(x: p.minX / full.width, y: p.minY / full.height, width: p.width / full.width, height: p.height / full.height))
            }
        }
        return out
    }

    /// Cherche `query` dans la prise entre `t0` et `t1` (une image toutes les 0,5 s) : un masque par endroit où le texte apparaît.
    public static func blurs(for query: String, in package: TapePackage, t0: Double, t1: Double) -> [FinishingSpec.Blur] {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: package.rawURL))
        generator.requestedTimeToleranceBefore = .positiveInfinity
        generator.requestedTimeToleranceAfter = .zero
        let count = min(60, max(1, Int(((t1 - t0) / 0.5).rounded(.up)) + 1))
        var places: [CGRect] = []
        for i in 0..<count {
            let t = count == 1 ? t0 : t0 + (t1 - t0) * Double(i) / Double(count - 1)
            guard let image = try? generator.copyCGImage(at: CMTime(seconds: t, preferredTimescale: 600), actualTime: nil) else { continue }
            for box in boxes(in: image, matching: query) {
                if let k = places.firstIndex(where: { $0.intersects(box) && abs($0.midY - box.midY) < box.height / 2 }) { places[k] = places[k].union(box) }
                else { places.append(box) }
            }
        }
        return places.map { .init(t0: t0, t1: t1, x: $0.minX, y: $0.minY, width: $0.width, height: $0.height) }
    }
}

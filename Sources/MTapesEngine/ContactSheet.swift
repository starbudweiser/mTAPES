import AVFoundation
import AppKit
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Planche-contact du film fini : l'IA regarde son montage (cadre, zooms, légendes, coupes, masques) avant d'exporter.

public enum ContactSheet {
    public struct Sheet {
        public var jpeg: Data
        public var duration: Double
        public var pictures: [(film: Double, take: Double)]
    }

    public static func make(_ package: TapePackage, preset: FinishingPreset?, count: Int, times: [Double]? = nil) async throws -> Sheet {
        let saved = (try? Data(contentsOf: package.finishingURL)).flatMap { try? JSONDecoder().decode(FinishingSpec.self, from: $0) }
        let spec: FinishingSpec
        if let saved { spec = preset.map { Finisher.reframed(saved, for: $0, package: package) } ?? saved }
        else { spec = try Finisher.plan(package, preset: preset ?? .release) }
        let built = try await Finisher.build(package, spec: spec, withAudio: false)
        let duration = built.duration
        let timeline = spec.timeline(sourceDuration: try package.readMeta().durationSeconds)

        let last = max(0, duration - 0.05)
        let n = min(16, max(4, count))
        let instants: [Double]
        if let times, !times.isEmpty { instants = times.prefix(16).map { min(max(0, $0), last) } }
        else { instants = (0..<n).map { min(last, duration * (Double($0) + 0.5) / Double(n)) } }

        let generator = AVAssetImageGenerator(asset: built.composition)
        generator.videoComposition = built.videoComposition
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        let w = CGFloat(spec.canvas.width), h = CGFloat(spec.canvas.height)
        let k = 480 / max(w, h)
        let cell = CGSize(width: (w * k).rounded(), height: (h * k).rounded())
        generator.maximumSize = cell

        var shots: [(image: CGImage, film: Double, take: Double)] = []
        for c in instants {
            let image = try await generator.image(at: CMTime(seconds: c, preferredTimescale: 600)).image
            shots.append((image, c, timeline.sourceTime(forOutput: c)))
        }

        let columns = min(shots.count, cell.width >= cell.height ? 3 : 5)
        let rows = (shots.count + columns - 1) / columns
        let label: CGFloat = 24, gap: CGFloat = 6
        let size = CGSize(width: CGFloat(columns) * (cell.width + gap) + gap, height: CGFloat(rows) * (cell.height + label + gap) + gap)
        guard let ctx = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw EngineError.writerFailed("planche-contact impossible") }
        ctx.setFillColor(CGColor(red: 0.08, green: 0.08, blue: 0.09, alpha: 1))
        ctx.fill(CGRect(origin: .zero, size: size))
        let font = CTFontCreateWithName("Helvetica Neue" as CFString, 14, nil)
        for (i, s) in shots.enumerated() {
            let x = gap + CGFloat(i % columns) * (cell.width + gap)
            let top = size.height - gap - CGFloat(i / columns) * (cell.height + label + gap)
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: String(format: "film %.1f s · take %.1f s", s.film, s.take),
                                                                           attributes: [.font: font, .foregroundColor: NSColor.white]))
            ctx.textPosition = CGPoint(x: x, y: top - 17)
            CTLineDraw(line, ctx)
            ctx.draw(s.image, in: CGRect(x: x, y: top - label - cell.height, width: cell.width, height: cell.height))
        }
        let data = NSMutableData()
        guard let image = ctx.makeImage(), let dest = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else { throw EngineError.writerFailed("planche-contact impossible") }
        CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: 0.72] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { throw EngineError.writerFailed("planche-contact impossible") }
        return Sheet(jpeg: data as Data, duration: duration, pictures: shots.map { ($0.film, $0.take) })
    }
}

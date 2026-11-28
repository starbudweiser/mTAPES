import AVFoundation
import CoreGraphics
import Foundation

/// Où l'image change dans la prise brute (le curseur n'y figure pas). Sert à la caméra : un plan serré doit montrer l'action ET son résultat.
/// Lecture de vignettes autour des seuls instants demandés ; à appeler hors du fil principal.
public final class ScreenActivity {
    static let columns = 48, rows = 30, cell = 4                                  // vignette de 192 × 120 points, cases de 4 × 4
    private let generator: AVAssetImageGenerator

    public init(rawURL: URL) {
        generator = AVAssetImageGenerator(asset: AVURLAsset(url: rawURL))
        generator.maximumSize = CGSize(width: 480, height: 480)
        generator.requestedTimeToleranceBefore = CMTime(seconds: 0.2, preferredTimescale: 600)
        generator.requestedTimeToleranceAfter = CMTime(seconds: 0.2, preferredTimescale: 600)
    }

    /// Rectangle (0…1, origine en haut à gauche) englobant tout ce qui a changé entre `t0` et `t1` ; nil si rien n'a bougé ou si la prise est illisible.
    public func changed(from t0: Double, to t1: Double) -> CGRect? {
        let step = max(0.5, (t1 - t0) / 40)                                       // 41 vignettes au plus par plan
        let frames = stride(from: max(0, t0), through: t1, by: step).compactMap { gray(at: $0) }
        return Self.box(frames)
    }

    static func box(_ frames: [[UInt8]]) -> CGRect? {
        let w = columns * cell
        var active = [Bool](repeating: false, count: columns * rows)
        for (a, b) in zip(frames, frames.dropFirst()) {
            for r in 0..<rows { for c in 0..<columns {
                var n = 0
                for y in 0..<cell { for x in 0..<cell {
                    let i = (r * cell + y) * w + c * cell + x
                    if abs(Int(a[i]) - Int(b[i])) > 18 { n += 1 }
                } }
                if n >= 4 { active[r * columns + c] = true }
            } }
        }
        var minC = columns, maxC = -1, minR = rows, maxR = -1
        for r in 0..<rows { for c in 0..<columns where active[r * columns + c] {
            minC = min(minC, c); maxC = max(maxC, c); minR = min(minR, r); maxR = max(maxR, r)
        } }
        guard maxC >= 0 else { return nil }
        return CGRect(x: Double(minC) / Double(columns), y: Double(minR) / Double(rows),
                      width: Double(maxC - minC + 1) / Double(columns), height: Double(maxR - minR + 1) / Double(rows))
    }

    private func gray(at t: Double) -> [UInt8]? {
        guard let image = try? generator.copyCGImage(at: CMTime(seconds: t, preferredTimescale: 600), actualTime: nil) else { return nil }
        let w = Self.columns * Self.cell, h = Self.rows * Self.cell
        var px = [UInt8](repeating: 0, count: w * h)
        let ok = px.withUnsafeMutableBytes { p -> Bool in
            guard let ctx = CGContext(data: p.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            ctx.interpolationQuality = .medium
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        return ok ? px : nil
    }
}

import Cocoa
import Vision

final class LetterRecognizer {
    static let shared = LetterRecognizer()
    private let gridSize = 24
    private let templates: [(letter: String, vec: [Float])]
    private let visionQueue = DispatchQueue(label: "com.touchpadpower.vision", qos: .userInitiated)

    private init() {
        var list: [(String, [Float])] = []
        for scalar in UnicodeScalar("A").value...UnicodeScalar("Z").value {
            let ch = String(UnicodeScalar(scalar)!)
            if let vec = Self.renderTemplate(letter: ch, size: 24) {
                list.append((ch, vec))
            }
        }
        self.templates = list
    }

    /// Fast synchronous matcher for 120Hz live stroke preview while drawing.
    func recognizeQuick(strokes: [[CGPoint]]) -> (letter: String, score: Float)? {
        let allPts = strokes.flatMap { $0 }
        guard allPts.count >= 4 else { return nil }
        guard let inputVec = renderStrokes(strokes, size: gridSize) else { return nil }

        var bestLetter: String?
        var bestScore: Float = -1
        for t in templates {
            let score = dot(inputVec, t.vec)
            if score > bestScore {
                bestScore = score
                bestLetter = t.letter
            }
        }
        guard let letter = bestLetter, bestScore >= 0.36 else { return nil }
        return (letter, bestScore)
    }

    /// Uses Apple's on-device Vision Neural Engine (`VNRecognizeTextRequest`),
    /// falling back to the fast template matcher if Vision finds no candidate.
    func recognizeWithVision(strokes: [[CGPoint]], completion: @escaping ((letter: String, score: Float)?) -> Void) {
        let allPts = strokes.flatMap { $0 }
        guard allPts.count >= 4 else {
            completion(nil)
            return
        }

        visionQueue.async {
            if let cgImage = self.renderForVision(strokes, size: 192),
               let visionMatch = self.runVisionOCR(on: cgImage) {
                completion(visionMatch)
                return
            }
            completion(self.recognizeQuick(strokes: strokes))
        }
    }

    private func runVisionOCR(on image: CGImage) -> (letter: String, score: Float)? {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        request.recognitionLanguages = ["en-US"]
        request.minimumTextHeight = 0.20

        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return nil
        }

        guard let observations = request.results, !observations.isEmpty else { return nil }
        for obs in observations {
            for candidate in obs.topCandidates(3) {
                let cleaned = candidate.string
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    .uppercased()
                    .filter { $0 >= "A" && $0 <= "Z" }
                if let first = cleaned.first {
                    return (String(first), candidate.confidence)
                }
            }
        }
        return nil
    }

    /// Renders strokes as crisp black ink on a white 192x192 canvas for Vision OCR.
    private func renderForVision(_ strokes: [[CGPoint]], size: Int) -> CGImage? {
        let all = strokes.flatMap { $0 }
        guard !all.isEmpty else { return nil }
        let minX = all.map(\.x).min()!, maxX = all.map(\.x).max()!
        let minY = all.map(\.y).min()!, maxY = all.map(\.y).max()!
        let spanX = max(0.06, maxX - minX)
        let spanY = max(0.06, maxY - minY)
        let pad: CGFloat = CGFloat(size) * 0.20
        let targetSpan = CGFloat(size) - pad * 2
        let scale = targetSpan / max(spanX, spanY)
        let offsetX = (CGFloat(size) - spanX * scale) / 2
        let offsetY = (CGFloat(size) - spanY * scale) / 2

        guard let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(),
                                  bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        ctx.setFillColor(gray: 1.0, alpha: 1.0)
        ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))
        ctx.setStrokeColor(gray: 0.0, alpha: 1.0)
        ctx.setLineWidth(11.0)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        for stroke in strokes where stroke.count >= 2 {
            ctx.beginPath()
            ctx.move(to: CGPoint(x: offsetX + (stroke[0].x - minX) * scale,
                                 y: offsetY + (stroke[0].y - minY) * scale))
            for p in stroke.dropFirst() {
                ctx.addLine(to: CGPoint(x: offsetX + (p.x - minX) * scale,
                                        y: offsetY + (p.y - minY) * scale))
            }
            ctx.strokePath()
        }
        return ctx.makeImage()
    }

    private func dot(_ a: [Float], _ b: [Float]) -> Float {
        var sum: Float = 0
        for i in 0..<min(a.count, b.count) { sum += a[i] * b[i] }
        return sum
    }

    private func renderStrokes(_ strokes: [[CGPoint]], size: Int) -> [Float]? {
        let all = strokes.flatMap { $0 }
        guard !all.isEmpty else { return nil }
        let minX = all.map(\.x).min()!, maxX = all.map(\.x).max()!
        let minY = all.map(\.y).min()!, maxY = all.map(\.y).max()!
        let spanX = max(0.06, maxX - minX)
        let spanY = max(0.06, maxY - minY)
        let pad: CGFloat = 3.0
        let targetSpan = CGFloat(size) - pad * 2
        let scale = targetSpan / max(spanX, spanY)
        let offsetX = (CGFloat(size) - spanX * scale) / 2
        let offsetY = (CGFloat(size) - spanY * scale) / 2

        var buf = [UInt8](repeating: 0, count: size * size)
        guard let ctx = CGContext(data: &buf, width: size, height: size, bitsPerComponent: 8,
                                  bytesPerRow: size, space: CGColorSpaceCreateDeviceGray(),
                                  bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        ctx.setFillColor(gray: 0, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))
        ctx.setStrokeColor(gray: 1, alpha: 1)
        ctx.setLineWidth(2.6)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        for stroke in strokes where stroke.count >= 2 {
            ctx.beginPath()
            let p0 = CGPoint(x: offsetX + (stroke[0].x - minX) * scale,
                             y: offsetY + (stroke[0].y - minY) * scale)
            ctx.move(to: p0)
            for p in stroke.dropFirst() {
                ctx.addLine(to: CGPoint(x: offsetX + (p.x - minX) * scale,
                                        y: offsetY + (p.y - minY) * scale))
            }
            ctx.strokePath()
        }
        return Self.blurAndNormalize(buf, size: size)
    }

    private static func renderTemplate(letter: String, size: Int) -> [Float]? {
        var buf = [UInt8](repeating: 0, count: size * size)
        guard let ctx = CGContext(data: &buf, width: size, height: size, bitsPerComponent: 8,
                                  bytesPerRow: size, space: CGColorSpaceCreateDeviceGray(),
                                  bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        ctx.setFillColor(gray: 0, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))

        let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = nsCtx
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 20, weight: .semibold),
            .foregroundColor: NSColor.white
        ]
        let s = letter as NSString
        let sz = s.size(withAttributes: attrs)
        s.draw(at: NSPoint(x: (CGFloat(size) - sz.width) / 2, y: (CGFloat(size) - sz.height) / 2), withAttributes: attrs)
        NSGraphicsContext.restoreGraphicsState()

        return blurAndNormalize(buf, size: size)
    }

    private static func blurAndNormalize(_ buf: [UInt8], size: Int) -> [Float] {
        var blurred = [Float](repeating: 0, count: size * size)
        for y in 0..<size {
            for x in 0..<size {
                var acc: Float = 0
                var cnt: Float = 0
                for dy in -1...1 {
                    for dx in -1...1 {
                        let nx = x + dx, ny = y + dy
                        if nx >= 0 && nx < size && ny >= 0 && ny < size {
                            let w: Float = (dx == 0 && dy == 0) ? 2.0 : 1.0
                            acc += Float(buf[ny * size + nx]) * w
                            cnt += w
                        }
                    }
                }
                blurred[y * size + x] = acc / cnt
            }
        }
        let norm = sqrt(blurred.reduce(0) { $0 + $1 * $1 })
        guard norm > 0 else { return blurred }
        return blurred.map { $0 / norm }
    }
}

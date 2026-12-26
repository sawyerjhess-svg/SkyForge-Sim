// SKYFORGE — Apache-2.0
// Draws an instrument list into RGBA pixels with Core Graphics, fast enough to refresh the cockpit panel at full
// sharpness many times a second. Raster2D draws the same list where Core Graphics is missing.
#if canImport(CoreGraphics)
import CoreGraphics

public enum InstrumentBitmap {
    /// RGBA8 in sRGB, row 0 at the top. Nil only when the bitmap cannot be created.
    public static func rgba(_ list: DrawList, width: Int, height: Int) -> [UInt8]? {
        guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let ctx = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: width * 4, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            // Bitmap row 0 is the top of the image, and lists are y-down.
            ctx.translateBy(x: 0, y: CGFloat(height))
            ctx.scaleBy(x: CGFloat(Double(width) / list.width), y: CGFloat(-Double(height) / list.height))
            ctx.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: list.width, height: list.height))
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            for command in list.commands {
                switch command {
                case let .fill(points, c):
                    guard trace(points, in: ctx) else { continue }
                    ctx.setFillColor(CGColor(srgbRed: c.r, green: c.g, blue: c.b, alpha: c.a))
                    ctx.fillPath()
                case let .stroke(points, w, c):
                    guard trace(points, in: ctx) else { continue }
                    ctx.setStrokeColor(CGColor(srgbRed: c.r, green: c.g, blue: c.b, alpha: c.a))
                    ctx.setLineWidth(CGFloat(w))
                    ctx.strokePath()
                case let .pushClip(shape):
                    ctx.saveGState()
                    switch shape {
                    case let .rect(x0, y0, x1, y1): ctx.clip(to: CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0))
                    case let .circle(centre, r):
                        ctx.addEllipse(in: CGRect(x: centre.x - r, y: centre.y - r, width: 2 * r, height: 2 * r))
                        ctx.clip()
                    }
                case .popClip:
                    ctx.restoreGState()
                }
            }
            return true
        }
        return drawn ? pixels : nil
    }

    private static func trace(_ points: [Point2], in ctx: CGContext) -> Bool {
        guard points.count > 1, points.allSatisfy({ $0.x.isFinite && $0.y.isFinite }) else { return false }
        ctx.beginPath()
        ctx.addLines(between: points.map { CGPoint(x: $0.x, y: $0.y) })
        return true
    }
}
#endif

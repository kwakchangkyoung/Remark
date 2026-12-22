import CoreGraphics
import Foundation
import ImageIO

func color(_ red: Int, _ green: Int, _ blue: Int, _ alpha: Double = 1) -> CGColor {
    CGColor(
        red: Double(red) / 255,
        green: Double(green) / 255,
        blue: Double(blue) / 255,
        alpha: alpha
    )
}

func roundedRect(_ rect: CGRect, radius: Double) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func fillRounded(_ context: CGContext, rect: CGRect, radius: Double, fill: CGColor) {
    context.saveGState()
    context.addPath(roundedRect(rect, radius: radius))
    context.setFillColor(fill)
    context.fillPath()
    context.restoreGState()
}

func drawIcon(size: Int) -> CGImage? {
    let scale = Double(size) / 1024
    let context = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )
    guard let context else { return nil }
    context.scaleBy(x: scale, y: scale)

    let outer = CGRect(x: 28, y: 28, width: 968, height: 968)
    fillRounded(context, rect: outer, radius: 220, fill: color(252, 252, 251))
    context.saveGState()
    context.addPath(roundedRect(outer.insetBy(dx: 2, dy: 2), radius: 218))
    context.setStrokeColor(color(34, 38, 43, 0.08))
    context.setLineWidth(4)
    context.strokePath()
    context.restoreGState()

    let documentRect = CGRect(x: 292, y: 190, width: 440, height: 624)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -14), blur: 26, color: color(34, 38, 43, 0.16))
    fillRounded(context, rect: documentRect, radius: 34, fill: color(255, 255, 255))
    context.restoreGState()
    context.saveGState()
    context.addPath(roundedRect(documentRect, radius: 34))
    context.setStrokeColor(color(34, 38, 43, 0.18))
    context.setLineWidth(5)
    context.strokePath()
    context.restoreGState()

    context.saveGState()
    context.setFillColor(color(252, 252, 251))
    context.move(to: CGPoint(x: 652, y: 814))
    context.addLine(to: CGPoint(x: 732, y: 734))
    context.addLine(to: CGPoint(x: 652, y: 734))
    context.closePath()
    context.fillPath()
    context.setStrokeColor(color(34, 38, 43, 0.14))
    context.setLineWidth(4)
    context.strokePath()
    context.restoreGState()

    fillRounded(context, rect: CGRect(x: 344, y: 672, width: 276, height: 38), radius: 19, fill: color(34, 38, 43, 0.86))
    fillRounded(context, rect: CGRect(x: 344, y: 592, width: 212, height: 34), radius: 17, fill: color(34, 38, 43, 0.30))
    fillRounded(context, rect: CGRect(x: 330, y: 450, width: 312, height: 76), radius: 18, fill: color(230, 242, 107))
    fillRounded(context, rect: CGRect(x: 344, y: 470, width: 246, height: 36), radius: 18, fill: color(34, 38, 43, 0.82))
    fillRounded(context, rect: CGRect(x: 344, y: 378, width: 292, height: 34), radius: 17, fill: color(34, 38, 43, 0.30))
    fillRounded(context, rect: CGRect(x: 312, y: 438, width: 14, height: 100), radius: 7, fill: color(140, 154, 0))

    return context.makeImage()
}

func writePNG(_ image: CGImage, to url: URL) throws {
    guard let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else {
        throw NSError(domain: "make-icon", code: 1, userInfo: [NSLocalizedDescriptionKey: "PNG 대상을 만들 수 없습니다"])
    }
    CGImageDestinationAddImage(destination, image, nil)
    if !CGImageDestinationFinalize(destination) {
        throw NSError(domain: "make-icon", code: 2, userInfo: [NSLocalizedDescriptionKey: "PNG를 기록할 수 없습니다"])
    }
}

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let arguments = CommandLine.arguments
let outputICNS = arguments.count > 1 ? URL(fileURLWithPath: arguments[1]) : root.appendingPathComponent("Resources/AppIcon.icns")
let previewPNG = arguments.count > 2 ? URL(fileURLWithPath: arguments[2]) : root.appendingPathComponent("build/icon-preview.png")
let temporary = FileManager.default.temporaryDirectory.appendingPathComponent("remark-icon-\(UUID().uuidString)")
let iconset = temporary.appendingPathComponent("AppIcon.iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
try FileManager.default.createDirectory(at: previewPNG.deletingLastPathComponent(), withIntermediateDirectories: true)

let entries: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, pixels) in entries {
    guard let image = drawIcon(size: pixels) else {
        throw NSError(domain: "make-icon", code: 3, userInfo: [NSLocalizedDescriptionKey: "아이콘 이미지를 만들 수 없습니다"])
    }
    try writePNG(image, to: iconset.appendingPathComponent(name))
    if pixels == 512 && name == "icon_512x512.png" {
        try writePNG(image, to: previewPNG)
    }
}

try FileManager.default.createDirectory(at: outputICNS.deletingLastPathComponent(), withIntermediateDirectories: true)
let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", iconset.path, "-o", outputICNS.path]
try process.run()
process.waitUntilExit()
try? FileManager.default.removeItem(at: temporary)
if process.terminationStatus != 0 {
    throw NSError(domain: "make-icon", code: 4, userInfo: [NSLocalizedDescriptionKey: "iconutil 실패"])
}
print("아이콘 생성: \(outputICNS.path), 미리보기: \(previewPNG.path)")

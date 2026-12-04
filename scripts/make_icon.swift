// 生成应用图标：渐变底 + 白色"阅"字 + 一弯新月（浅色/深色主题的隐喻）
import AppKit

let size: CGFloat = 1024
let image = NSImage(size: NSSize(width: size, height: size))
image.lockFocus()

let rect = NSRect(x: 0, y: 0, width: size, height: size)

// 圆角矩形背景（连续曲率），蓝紫渐变
let bg = NSBezierPath(roundedRect: rect, xRadius: size * 0.22, yRadius: size * 0.22)
bg.windingRule = .nonZero
bg.addClip()

let gradient = NSGradient(colors: [
    NSColor(calibratedRed: 0.42, green: 0.55, blue: 0.95, alpha: 1),
    NSColor(calibratedRed: 0.24, green: 0.31, blue: 0.78, alpha: 1),
])!
gradient.draw(in: bg, angle: -65)

// 柔光圆
let soft = NSImage(size: rect.size, flipped: false, drawingHandler: { _ in
    let glow = NSBezierPath(ovalIn: NSRect(x: -size * 0.25, y: size * 0.35, width: size * 1.1, height: size * 1.1))
    NSColor.white.withAlphaComponent(0.10).setFill()
    glow.fill()
    return true
})
soft.draw(in: rect)

// "阅" 字
let para = NSMutableParagraphStyle()
para.alignment = .center
let attrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: size * 0.62, weight: .bold),
    .foregroundColor: NSColor.white,
    .paragraphStyle: para,
]
let glyph = NSAttributedString(string: "阅", attributes: attrs)
let glyphSize = glyph.size()
glyph.draw(at: NSPoint(x: (size - glyphSize.width) / 2, y: (size - glyphSize.height) / 2 - size * 0.02))

// 新月（右上角）
let moonCenter = NSPoint(x: size * 0.76, y: size * 0.80)
let moonRadius: CGFloat = size * 0.10
let moon = NSBezierPath()
moon.append(NSBezierPath(ovalIn: NSRect(x: moonCenter.x - moonRadius, y: moonCenter.y - moonRadius,
                                        width: moonRadius * 2, height: moonRadius * 2)))
let cutout = NSBezierPath(ovalIn: NSRect(x: moonCenter.x - moonRadius * 0.45, y: moonCenter.y - moonRadius * 0.30,
                                         width: moonRadius * 1.55, height: moonRadius * 1.55))
NSColor.white.withAlphaComponent(0.92).setFill()
moon.append(cutout)
moon.windingRule = .evenOdd
moon.fill()

image.unlockFocus()

// 导出 PNG
guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:]) else {
    fatalError("导出 PNG 失败")
}
let outPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon_1024.png"
try! png.write(to: URL(fileURLWithPath: outPath))
print("图标已生成: \(outPath)")

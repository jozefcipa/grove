// Draws Resources/AppIcon.icns: a Lagoon-blue squircle with a branching "grove" of commits and light-yellow nodes.
// Run: swift Scripts/make-icon.swift
import AppKit

func render(size: Int) -> NSBitmapImageRep {
  let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
    hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
  let s = CGFloat(size) / 1024
  let ctx = NSGraphicsContext.current!.cgContext
  ctx.scaleBy(x: s, y: s)

  func color(_ hex: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: a)
  }

  // Squircle with drop shadow
  let body = NSRect(x: 100, y: 100, width: 824, height: 824)
  let path = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)
  ctx.saveGState()
  ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 28, color: color(0x000000, 0.35).cgColor)
  color(0x16348F).setFill()
  path.fill()
  ctx.restoreGState()
  NSGradient(colors: [color(0x5B9BFF), color(0x2457D6), color(0x15307F)], atLocations: [0, 0.55, 1], colorSpace: .sRGB)!
    .draw(in: path, angle: -90)

  // Soft top highlight
  ctx.saveGState()
  path.addClip()
  NSGradient(colors: [color(0xFFFFFF, 0.18), color(0xFFFFFF, 0)])!.draw(in: NSRect(x: 100, y: 520, width: 824, height: 404), angle: -90)
  ctx.restoreGState()

  // Branches: trunk + one limb to the right, one short limb to the left
  let branch = color(0xDCE9FF)
  let node = color(0xF7DC6F)
  branch.setStroke()
  let lines = NSBezierPath()
  lines.lineWidth = 46
  lines.lineCapStyle = .round
  lines.move(to: NSPoint(x: 470, y: 290)); lines.line(to: NSPoint(x: 470, y: 740))
  lines.move(to: NSPoint(x: 470, y: 420))
  lines.curve(to: NSPoint(x: 650, y: 560), controlPoint1: NSPoint(x: 470, y: 500), controlPoint2: NSPoint(x: 650, y: 480))
  lines.line(to: NSPoint(x: 650, y: 740))
  lines.move(to: NSPoint(x: 470, y: 560))
  lines.curve(to: NSPoint(x: 330, y: 650), controlPoint1: NSPoint(x: 470, y: 610), controlPoint2: NSPoint(x: 330, y: 590))
  lines.stroke()

  // Commit nodes: mint disc with a dark core
  for (x, y, r) in [(470.0, 290.0, 58.0), (470.0, 740.0, 58.0), (650.0, 740.0, 58.0), (330.0, 650.0, 46.0)] {
    node.setFill()
    NSBezierPath(ovalIn: NSRect(x: x - r, y: y - r, width: r * 2, height: r * 2)).fill()
    color(0x16348F).setFill()
    let core = r * 0.42
    NSBezierPath(ovalIn: NSRect(x: x - core, y: y - core, width: core * 2, height: core * 2)).fill()
  }
  NSGraphicsContext.restoreGraphicsState()
  return rep
}

let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent()
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let png = render(size: base * scale).representation(using: .png, properties: [:])!
    try png.write(to: iconset.appendingPathComponent("icon_\(base)x\(base)\(scale == 2 ? "@2x" : "").png"))
  }
}
let out = root.appendingPathComponent("Resources/AppIcon.icns").path
let task = Process()
task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
task.arguments = ["-c", "icns", iconset.path, "-o", out]
try task.run(); task.waitUntilExit()
// Also keep a preview next to it.
try render(size: 1024).representation(using: .png, properties: [:])!.write(to: root.appendingPathComponent("Resources/icon-preview.png"))
print("wrote \(out)")

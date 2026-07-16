import AppKit

// Renders the app icon at 1024×1024: a macOS-style squircle (drawn ourselves —
// modern macOS doesn't auto-mask third-party icons) with a server-rack glyph
// and an ECG pulse line, echoing the menu-bar glyph (waveform.path.ecg).
let canvas: CGFloat = 1024
let image = NSImage(size: NSSize(width: canvas, height: canvas))

image.lockFocus()
let ctx = NSGraphicsContext.current!.cgContext

// Apple's large-icon squircle approximation: ~22.5% corner radius on the full canvas.
let radius: CGFloat = canvas * 0.225
let squircle = NSBezierPath(roundedRect: NSRect(x: 0, y: 0, width: canvas, height: canvas),
                             xRadius: radius, yRadius: radius)
squircle.addClip()

let gradient = NSGradient(colors: [
    NSColor(calibratedRed: 0.13, green: 0.15, blue: 0.20, alpha: 1),
    NSColor(calibratedRed: 0.04, green: 0.05, blue: 0.07, alpha: 1),
])
gradient?.draw(in: NSRect(x: 0, y: 0, width: canvas, height: canvas), angle: -90)

// Subtle top sheen for depth.
let sheen = NSGradient(colors: [
    NSColor.white.withAlphaComponent(0.10),
    NSColor.white.withAlphaComponent(0.0),
])
sheen?.draw(in: NSRect(x: 0, y: canvas * 0.55, width: canvas, height: canvas * 0.45), angle: -90)

// --- Server rack: three stacked rounded bars with LED dots ---
let barWidth: CGFloat = canvas * 0.50
let barHeight: CGFloat = canvas * 0.105
let barSpacing: CGFloat = canvas * 0.035
let barX = (canvas - barWidth) / 2
let totalStackHeight = barHeight * 3 + barSpacing * 2
var barY = (canvas - totalStackHeight) / 2 + canvas * 0.02

for _ in 0..<3 {
    let barRect = NSRect(x: barX, y: barY, width: barWidth, height: barHeight)
    let barPath = NSBezierPath(roundedRect: barRect, xRadius: barHeight * 0.28, yRadius: barHeight * 0.28)
    NSColor.white.withAlphaComponent(0.14).setFill()
    barPath.fill()
    NSColor.white.withAlphaComponent(0.22).setStroke()
    barPath.lineWidth = 2
    barPath.stroke()

    // LED dot on the left of each bar.
    let dotSize = barHeight * 0.32
    let dotRect = NSRect(x: barX + barHeight * 0.32, y: barY + (barHeight - dotSize) / 2,
                         width: dotSize, height: dotSize)
    NSColor(calibratedRed: 0.30, green: 0.85, blue: 0.45, alpha: 1).setFill()
    NSBezierPath(ovalIn: dotRect).fill()

    barY += barHeight + barSpacing
}

// --- ECG pulse line across the middle bar, matching the menu-bar glyph ---
let pulseY = canvas * 0.5
let pulse = NSBezierPath()
let left = canvas * 0.5 - barWidth / 2 + canvas * 0.06
let right = canvas * 0.5 + barWidth / 2 - canvas * 0.02
let midY = pulseY
pulse.move(to: NSPoint(x: left, y: midY))
pulse.line(to: NSPoint(x: left + (right - left) * 0.28, y: midY))
pulse.line(to: NSPoint(x: left + (right - left) * 0.38, y: midY - canvas * 0.09))
pulse.line(to: NSPoint(x: left + (right - left) * 0.50, y: midY + canvas * 0.14))
pulse.line(to: NSPoint(x: left + (right - left) * 0.62, y: midY - canvas * 0.02))
pulse.line(to: NSPoint(x: left + (right - left) * 0.74, y: midY))
pulse.line(to: NSPoint(x: right, y: midY))

ctx.saveGState()
ctx.setShadow(offset: .zero, blur: 24, color: NSColor(calibratedRed: 0.30, green: 0.95, blue: 0.55, alpha: 0.9).cgColor)
NSColor(calibratedRed: 0.40, green: 1.0, blue: 0.60, alpha: 1).setStroke()
pulse.lineWidth = canvas * 0.014
pulse.lineCapStyle = .round
pulse.lineJoinStyle = .round
pulse.stroke()
ctx.restoreGState()

image.unlockFocus()

guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:]) else {
    fatalError("PNG encoding failed")
}

let outputURL = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon-1024.png")
try! png.write(to: outputURL)
print("Wrote \(outputURL.path)")

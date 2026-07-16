import AppKit

// Draws the DMG installer background: dark gradient, app icon slot label,
// arrow pointing to the Applications shortcut. Run with `swift make-background.swift`.
let size = NSSize(width: 660, height: 420)
let image = NSImage(size: size)

image.lockFocus()

let rect = NSRect(origin: .zero, size: size)
let gradient = NSGradient(colors: [
    NSColor(calibratedRed: 0.09, green: 0.10, blue: 0.14, alpha: 1),
    NSColor(calibratedRed: 0.03, green: 0.03, blue: 0.05, alpha: 1),
])
gradient?.draw(in: rect, angle: -90)

// Subtle top hairline for a premium finish.
NSColor.white.withAlphaComponent(0.06).setStroke()
let hairline = NSBezierPath()
hairline.move(to: NSPoint(x: 0, y: size.height - 0.5))
hairline.line(to: NSPoint(x: size.width, y: size.height - 0.5))
hairline.lineWidth = 1
hairline.stroke()

// Arrow between the two icon slots (icons sit at x=165 and x=495, y-center=210).
let arrowY: CGFloat = 210
let arrowPath = NSBezierPath()
let startX: CGFloat = 255, endX: CGFloat = 405
arrowPath.move(to: NSPoint(x: startX, y: arrowY))
arrowPath.line(to: NSPoint(x: endX - 14, y: arrowY))
arrowPath.lineWidth = 3
NSColor.white.withAlphaComponent(0.35).setStroke()
arrowPath.stroke()

let headSize: CGFloat = 9
let head = NSBezierPath()
head.move(to: NSPoint(x: endX - 14, y: arrowY + headSize))
head.line(to: NSPoint(x: endX, y: arrowY))
head.line(to: NSPoint(x: endX - 14, y: arrowY - headSize))
NSColor.white.withAlphaComponent(0.35).setFill()
head.fill()

// Light "chip" behind where Finder draws the item name labels (icons at
// x=165/495, y-center=210, size 96 -> label band sits ~148 in this y-up
// image). Finder renders labels in the system's default text color (black
// in Light Mode), which is unreadable on our dark background — this pill
// guarantees contrast without needing to control Finder's text color.
// Sized to each label's actual text width (like Finder's own native
// selection chip) instead of one fixed block, so it reads as an intentional
// design element rather than a sticker slapped over the icon.
let labelY: CGFloat = 148
let labelFont = NSFont.systemFont(ofSize: 12)
let hPad: CGFloat = 9
let chipHeight: CGFloat = 20

for (text, labelX) in [("VPSMonitor", CGFloat(165)), ("Applications", CGFloat(495))] {
    let textWidth = (text as NSString).size(withAttributes: [.font: labelFont]).width
    let chipWidth = textWidth + hPad * 2
    let pillRect = NSRect(
        x: labelX - chipWidth / 2,
        y: labelY - chipHeight / 2,
        width: chipWidth,
        height: chipHeight
    )
    let pill = NSBezierPath(roundedRect: pillRect, xRadius: chipHeight / 2, yRadius: chipHeight / 2)
    NSColor.white.withAlphaComponent(0.95).setFill()
    pill.fill()
}

// Caption.
let caption = "Glisse VPSMonitor dans Applications pour l'installer"
let captionStyle = NSMutableParagraphStyle()
captionStyle.alignment = .center
let captionAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 13, weight: .medium),
    .foregroundColor: NSColor.white.withAlphaComponent(0.55),
    .paragraphStyle: captionStyle,
]
let captionRect = NSRect(x: 0, y: 60, width: size.width, height: 20)
(caption as NSString).draw(in: captionRect, withAttributes: captionAttrs)

// Title.
let title = "VPSMonitor"
let titleStyle = NSMutableParagraphStyle()
titleStyle.alignment = .center
let titleAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 20, weight: .semibold),
    .foregroundColor: NSColor.white.withAlphaComponent(0.92),
    .paragraphStyle: titleStyle,
]
let titleRect = NSRect(x: 0, y: size.height - 64, width: size.width, height: 28)
(title as NSString).draw(in: titleRect, withAttributes: titleAttrs)

image.unlockFocus()

guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:]) else {
    fatalError("PNG encoding failed")
}

let outputURL = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "background.png")
try! png.write(to: outputURL)
print("Wrote \(outputURL.path)")

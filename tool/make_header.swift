// Draws the App Store product page header (5244 × 2950) from the store
// screenshots. Run from the project root:
//   swift tool/make_header.swift
// Writes store/header.png (the header slot takes PNG only). Apple crops the header differently per device and
// orientation, so the phones sit in the middle third.
import AppKit
import CoreGraphics

let width = 5244, height = 2950
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let c = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                  bytesPerRow: 0, space: space,
                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

func rgb(_ hex: Int, _ a: CGFloat = 1) -> CGColor {
  CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
          green: CGFloat((hex >> 8) & 0xFF) / 255,
          blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

// Brand green, a little lighter towards the top.
let gradient = CGGradient(colorsSpace: space,
                          colors: [rgb(0x1E8A72), rgb(0x125E4D)] as CFArray,
                          locations: [0, 1])!
c.drawLinearGradient(gradient, start: CGPoint(x: 0, y: CGFloat(height)),
                     end: CGPoint(x: 0, y: 0), options: [])

// Soft rising bars echoing the icon, behind the phones.
let bars: [(CGFloat, CGFloat, CGFloat)] = [(0.12, 0.30, 0.06), (0.20, 0.45, 0.08),
                                           (0.80, 0.50, 0.08), (0.88, 0.34, 0.06)]
for (x, h, a) in bars {
  c.setFillColor(rgb(0xFFFFFF, a))
  let w: CGFloat = 260
  c.addPath(CGPath(roundedRect: CGRect(x: CGFloat(width) * x - w / 2, y: 0,
                                       width: w, height: CGFloat(height) * h),
                   cornerWidth: 80, cornerHeight: 80, transform: nil))
  c.fillPath()
}
c.setFillColor(rgb(0xF5C26B))
c.fillEllipse(in: CGRect(x: CGFloat(width) * 0.86, y: CGFloat(height) * 0.62,
                         width: 220, height: 220))

func image(_ name: String) -> CGImage {
  let url = URL(fileURLWithPath: "store/screenshots/\(name).jpg")
  let src = CGImageSourceCreateWithURL(url as CFURL, nil)!
  return CGImageSourceCreateImageAtIndex(src, 0, nil)!
}

func phone(_ name: String, centerX: CGFloat, phoneHeight: CGFloat) {
  let img = image(name)
  let w = phoneHeight * CGFloat(img.width) / CGFloat(img.height)
  let rect = CGRect(x: centerX - w / 2, y: (CGFloat(height) - phoneHeight) / 2,
                    width: w, height: phoneHeight)
  let radius = w * 0.12
  let bezel = w * 0.035
  let body = rect.insetBy(dx: -bezel, dy: -bezel)
  c.saveGState()
  c.setShadow(offset: CGSize(width: 0, height: -40), blur: 120,
              color: rgb(0x000000, 0.35))
  c.setFillColor(rgb(0x111315))
  c.addPath(CGPath(roundedRect: body, cornerWidth: radius + bezel,
                   cornerHeight: radius + bezel, transform: nil))
  c.fillPath()
  c.restoreGState()
  c.saveGState()
  c.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius,
                   transform: nil))
  c.clip()
  c.draw(img, in: rect)
  c.restoreGState()
}

let mid = CGFloat(width) / 2
phone("02-transactions", centerX: mid - 1050, phoneHeight: 2150)
phone("03-reports", centerX: mid + 1050, phoneHeight: 2150)
phone("01-home", centerX: mid, phoneHeight: 2500)

let rep = NSBitmapImageRep(cgImage: c.makeImage()!)
try! rep.representation(using: .png, properties: [:])!
  .write(to: URL(fileURLWithPath: "store/header.png"))
print("wrote store/header.png")

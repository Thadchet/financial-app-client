// Draws the app icon (option C: rising bars + coin) as PNGs for
// flutter_launcher_icons. Run from the project root:
//   swift tool/make_icon.swift
// Writes assets/icon/icon.png (full-bleed, opaque; iOS masks the corners),
// assets/icon/foreground.png (transparent; Android adaptive foreground) and
// the iOS launch screen art (transparent, 120 pt at 1x/2x/3x; the launch
// storyboard paints the green behind it).
import AppKit
import CoreGraphics

let green = CGColor(srgbRed: 0x16 / 255, green: 0x72 / 255, blue: 0x5E / 255, alpha: 1)
let gold = CGColor(srgbRed: 0xF5 / 255, green: 0xC2 / 255, blue: 0x6B / 255, alpha: 1)
let goldRing = CGColor(srgbRed: 0xB7 / 255, green: 0x79 / 255, blue: 0x1F / 255, alpha: 1)

func white(_ a: CGFloat) -> CGColor { CGColor(srgbRed: 1, green: 1, blue: 1, alpha: a) }

/// Artwork in a 120×120 design space, y down (matches the SVG mock).
func drawArt(_ c: CGContext) {
  let bars: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
    (28, 66, 26, 0.55), (52, 52, 40, 0.8), (76, 58, 34, 1),
  ]
  for (x, y, h, a) in bars {
    c.setFillColor(white(a))
    c.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: 16, height: h),
                     cornerWidth: 5, cornerHeight: 5, transform: nil))
    c.fillPath()
  }
  c.setFillColor(gold)
  c.fillEllipse(in: CGRect(x: 84 - 13, y: 36 - 13, width: 26, height: 26))
  c.setStrokeColor(goldRing)
  c.setLineWidth(3)
  c.strokeEllipse(in: CGRect(x: 84 - 7, y: 36 - 7, width: 14, height: 14))
}

func render(_ path: String, size: Int = 1024, background: Bool, artScale: CGFloat) {
  let space = CGColorSpace(name: CGColorSpace.sRGB)!
  let c = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                    bytesPerRow: 0, space: space,
                    bitmapInfo: background
                      ? CGImageAlphaInfo.noneSkipLast.rawValue
                      : CGImageAlphaInfo.premultipliedLast.rawValue)!
  // Flip to y-down and map the 120-unit design space onto the canvas.
  c.translateBy(x: 0, y: CGFloat(size))
  c.scaleBy(x: 1, y: -1)
  let k = CGFloat(size) / 120
  c.scaleBy(x: k, y: k)
  if background {
    c.setFillColor(green)
    c.fill(CGRect(x: 0, y: 0, width: 120, height: 120))
  }
  c.translateBy(x: 60, y: 60)
  c.scaleBy(x: artScale, y: artScale)
  c.translateBy(x: -60, y: -60)
  drawArt(c)

  let rep = NSBitmapImageRep(cgImage: c.makeImage()!)
  try! rep.representation(using: .png, properties: [:])!
    .write(to: URL(fileURLWithPath: path))
  print("wrote \(path)")
}

try! FileManager.default.createDirectory(atPath: "assets/icon",
                                         withIntermediateDirectories: true)
render("assets/icon/icon.png", background: true, artScale: 1)
// Adaptive icons show the middle 72 of 108 dp, so shrink the art to match.
render("assets/icon/foreground.png", background: false, artScale: 72 / 108)

let launch = "ios/Runner/Assets.xcassets/LaunchImage.imageset"
for (scale, suffix) in [(1, ""), (2, "@2x"), (3, "@3x")] {
  render("\(launch)/LaunchImage\(suffix).png", size: 120 * scale,
         background: false, artScale: 1)
}

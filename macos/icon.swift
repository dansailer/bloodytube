import AppKit

let out = CommandLine.arguments[1]
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let canvas = NSGraphicsContext.current!.cgContext

canvas.translateBy(x: 0, y: 1024)
canvas.scaleBy(x: 1, y: -1)
canvas.addPath(CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 197.76, cornerHeight: 197.76, transform: nil))
canvas.setFillColor(CGColor(srgbRed: 224.0 / 255, green: 18.0 / 255, blue: 47.0 / 255, alpha: 1))
canvas.fillPath()
canvas.move(to: CGPoint(x: 418, y: 326))
canvas.addLine(to: CGPoint(x: 674, y: 512))
canvas.addLine(to: CGPoint(x: 418, y: 698))
canvas.closePath()
canvas.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
canvas.fillPath()

try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))

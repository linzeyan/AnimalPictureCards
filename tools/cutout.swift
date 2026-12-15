// Cuts the largest subject out of a picture with Vision's foreground mask and writes it
// as an RGBA PNG cropped to it (a second animal or a passing bird is left out). tools/stylize_icons.py runs it twice per animal:
// on the photo before stylizing, and on the stylized picture to drop its background.
//
// Usage: xcrun swiftc -O -o build/cutout tools/cutout.swift
//        build/cutout <in> <out.png>
// Exit 3 when Vision finds no foreground. Needs macOS 14.
import AppKit
import CoreImage
import Vision

let arguments = CommandLine.arguments
guard arguments.count == 3 else {
    FileHandle.standardError.write("usage: cutout <in> <out.png>\n".data(using: .utf8)!)
    exit(2)
}
let input = CIImage(contentsOf: URL(fileURLWithPath: arguments[1]))!
let request = VNGenerateForegroundInstanceMaskRequest()
let handler = VNImageRequestHandler(ciImage: input)
try handler.perform([request])
guard let result = request.results?.first, !result.allInstances.isEmpty else {
    FileHandle.standardError.write("no foreground\n".data(using: .utf8)!)
    exit(3)
}
let labels = result.instanceMask
CVPixelBufferLockBaseAddress(labels, .readOnly)
var area = [Int](repeating: 0, count: 256)
let rowBytes = CVPixelBufferGetBytesPerRow(labels)
let base = CVPixelBufferGetBaseAddress(labels)!.assumingMemoryBound(to: UInt8.self)
for y in 0..<CVPixelBufferGetHeight(labels) {
    for x in 0..<CVPixelBufferGetWidth(labels) { area[Int(base[y * rowBytes + x])] += 1 }
}
CVPixelBufferUnlockBaseAddress(labels, .readOnly)
let largest = result.allInstances.max { area[$0] < area[$1] }!
let mask = try result.generateScaledMaskForImage(forInstances: [largest], from: handler)
let alpha = CIImage(cvPixelBuffer: mask)
let clear = CIImage(color: .clear).cropped(to: input.extent)
let cut = input.applyingFilter("CIBlendWithMask", parameters: [
    kCIInputBackgroundImageKey: clear,
    kCIInputMaskImageKey: alpha,
])
let context = CIContext()
let cg = context.createCGImage(cut, from: input.extent)!
let width = cg.width, height = cg.height
var pixels = [UInt8](repeating: 0, count: width * height * 4)
let space = CGColorSpaceCreateDeviceRGB()
let bitmap = CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                       space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
bitmap.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
var minX = width, minY = height, maxX = -1, maxY = -1
for y in 0..<height {
    for x in 0..<width where pixels[(y * width + x) * 4 + 3] > 24 {
        minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
    }
}
guard maxX >= minX else { exit(3) }
let crop = bitmap.makeImage()!.cropping(to: CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1))!
let rep = NSBitmapImageRep(cgImage: crop)
try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: arguments[2]))

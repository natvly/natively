import Foundation
import CoreGraphics
#if canImport(UIKit)
import UIKit
#else
import CoreText
#endif

/// Handles native text measurement requests across the C ABI.
///
/// Conforms to docs/FFI_ABI.md and ADR-0012.
public enum NativelyMeasurementHost {
    /// Measures a batch of text requests from a binary `NATM` buffer and writes the results
    /// into a `NATR` response buffer.
    public static func measureBatch(
        requestBytes: UnsafePointer<UInt8>,
        requestLen: UInt64,
        responseBytes: UnsafeMutablePointer<UInt8>,
        responseCapacity: UInt64,
        outResponseLen: UnsafeMutablePointer<UInt64>
    ) -> Int32 {
        #if canImport(UIKit)
        guard Thread.isMainThread else {
            return -14 // NATIVELY_ERROR_THREAD_VIOLATION
        }
        #endif

        if requestLen < 16 {
            return -2 // NATIVELY_ERROR_INVALID_LENGTH
        }

        let reqBuffer = UnsafeRawBufferPointer(start: requestBytes, count: Int(requestLen))
        var inOffset = 0

        // Read 16-byte header
        guard let magic = readUInt32LE(reqBuffer, at: &inOffset),
              let version = readUInt32LE(reqBuffer, at: &inOffset),
              let count = readUInt32LE(reqBuffer, at: &inOffset),
              let payloadLen = readUInt32LE(reqBuffer, at: &inOffset) else {
            return -5 // NATIVELY_ERROR_TRUNCATED_BUFFER
        }

        if magic != 0x4D54414E { // 'NATM'
            return -3 // NATIVELY_ERROR_INVALID_MAGIC
        }
        if version != 1 {
            return -4 // NATIVELY_ERROR_UNSUPPORTED_VERSION
        }
        if requestLen != 16 + UInt64(payloadLen) {
            return -2 // NATIVELY_ERROR_INVALID_LENGTH
        }

        let requiredResponseCapacity = 16 + UInt64(count) * 28
        if responseCapacity < requiredResponseCapacity {
            return -2 // NATIVELY_ERROR_INVALID_LENGTH
        }

        var outOffset = 16
        let respBuffer = UnsafeMutableRawBufferPointer(start: responseBytes, count: Int(responseCapacity))

        for _ in 0..<count {
            // Read content length
            guard let contentLen16 = readUInt16LE(reqBuffer, at: &inOffset) else {
                return -5 // Truncated
            }
            let contentLen = Int(contentLen16)

            // Read content bytes
            if inOffset + contentLen > requestLen { return -5 }
            let contentData = Data(reqBuffer[inOffset..<(inOffset + contentLen)])
            guard let content = String(data: contentData, encoding: .utf8) else {
                return -16 // Malformed UTF8
            }
            inOffset += contentLen

            // Read fontSize (8), fontWeight (2), fontStyle (1), familyLen (2)
            guard let fontSize = readDoubleLE(reqBuffer, at: &inOffset),
                  let fontWeight = readUInt16LE(reqBuffer, at: &inOffset) else {
                return -5
            }
            guard inOffset < reqBuffer.count else { return -5 }
            let fontStyle = reqBuffer[inOffset]
            inOffset += 1

            guard let familyLen16 = readUInt16LE(reqBuffer, at: &inOffset) else {
                return -5
            }
            let familyLen = Int(familyLen16)

            // Read family bytes
            if inOffset + familyLen > requestLen { return -5 }
            let familyData = Data(reqBuffer[inOffset..<(inOffset + familyLen)])
            guard let family = String(data: familyData, encoding: .utf8) else {
                return -16
            }
            inOffset += familyLen

            // Read maxWidth (8), maxHeight (8), maxLines (4), textScaleFactor (8)
            guard let maxWidth = readDoubleLE(reqBuffer, at: &inOffset),
                  let _ = readDoubleLE(reqBuffer, at: &inOffset), // maxHeight: Dart applies this constraint after intrinsic measurement.
                  let _ = readInt32LE(reqBuffer, at: &inOffset),
                  let textScaleFactor = readDoubleLE(reqBuffer, at: &inOffset) else {
                return -5
            }

            let effectiveScale = (textScaleFactor > 0.0) ? textScaleFactor : 1.0
            let effectiveSize = (fontSize > 0.0 ? fontSize : 14.0) * effectiveScale

            let measuredWidth: Double
            let measuredHeight: Double
            let baseline: Double

            #if canImport(UIKit)
            let font = NativelyTextStyleResolver.resolveFont(
                fontFamily: family.isEmpty ? nil : family,
                fontSize: effectiveSize,
                fontWeight: fontWeight,
                fontStyle: fontStyle
            )
            let maxW = (maxWidth >= 0.0) ? CGFloat(maxWidth) : CGFloat.greatestFiniteMagnitude
            // Phase 6 intrinsic shaping is width-driven. Dart applies the
            // surrounding max-height constraint after measurement.
            let constraintSize = CGSize(width: maxW, height: CGFloat.greatestFiniteMagnitude)
            let nsStr = content as NSString
            let paragraphStyle = NSMutableParagraphStyle()
            paragraphStyle.lineBreakMode = .byWordWrapping
            let rect = nsStr.boundingRect(
                with: constraintSize,
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: [
                    .font: font,
                    .paragraphStyle: paragraphStyle,
                ],
                context: nil
            )
            measuredWidth = Double(ceil(rect.width))
            measuredHeight = Double(ceil(rect.height))
            baseline = Double(font.ascender)
            #else
            let font = NativelyTextStyleResolver.resolveCTFont(
                fontFamily: family.isEmpty ? nil : family,
                fontSize: effectiveSize,
                fontWeight: fontWeight,
                fontStyle: fontStyle
            )
            let maxW = (maxWidth >= 0.0) ? CGFloat(maxWidth) : CGFloat.greatestFiniteMagnitude
            let constraintSize = CGSize(width: maxW, height: CGFloat.greatestFiniteMagnitude)

            let attrStr = CFAttributedStringCreateMutable(kCFAllocatorDefault, 0)
            CFAttributedStringReplaceString(attrStr, CFRangeMake(0, 0), content as CFString)
            CFAttributedStringSetAttribute(attrStr, CFRangeMake(0, content.utf16.count), kCTFontAttributeName, font)
            let framesetter = CTFramesetterCreateWithAttributedString(attrStr!)
            var fitRange = CFRangeMake(0, 0)
            let suggestedSize = CTFramesetterSuggestFrameSizeWithConstraints(
                framesetter,
                CFRangeMake(0, 0),
                nil,
                constraintSize,
                &fitRange
            )
            measuredWidth = Double(ceil(suggestedSize.width))
            measuredHeight = Double(ceil(suggestedSize.height))
            baseline = Double(CTFontGetAscent(font))
            #endif

            // Write 28-byte result record:
            // width: float64 (8)
            // height: float64 (8)
            // baseline: float64 (8)
            // status: int32 (4)
            writeDoubleLE(measuredWidth, to: respBuffer, at: &outOffset)
            writeDoubleLE(measuredHeight, to: respBuffer, at: &outOffset)
            writeDoubleLE(baseline, to: respBuffer, at: &outOffset)
            writeInt32LE(0, to: respBuffer, at: &outOffset)
        }

        // Write 16-byte response header:
        // magic: uint32 = 0x5254414E ('NATR')
        // version: uint32 = 1
        // count: uint32
        // payloadLen: uint32 = count * 28
        var headerOffset = 0
        writeUInt32LE(0x5254414E, to: respBuffer, at: &headerOffset)
        writeUInt32LE(1, to: respBuffer, at: &headerOffset)
        writeUInt32LE(count, to: respBuffer, at: &headerOffset)
        writeUInt32LE(UInt32(count * 28), to: respBuffer, at: &headerOffset)

        outResponseLen.pointee = requiredResponseCapacity
        return 0 // NATIVELY_OK
    }

    // MARK: - Unaligned Little-Endian Wire Helpers

    private static func readUInt16LE(_ b: UnsafeRawBufferPointer, at o: inout Int) -> UInt16? {
        guard o + 2 <= b.count else { return nil }
        var value: UInt16 = 0
        withUnsafeMutableBytes(of: &value) { $0.copyBytes(from: b[o..<(o + 2)]) }
        o += 2
        return UInt16(littleEndian: value)
    }

    private static func readUInt32LE(_ b: UnsafeRawBufferPointer, at o: inout Int) -> UInt32? {
        guard o + 4 <= b.count else { return nil }
        var value: UInt32 = 0
        withUnsafeMutableBytes(of: &value) { $0.copyBytes(from: b[o..<(o + 4)]) }
        o += 4
        return UInt32(littleEndian: value)
    }

    private static func readInt32LE(_ b: UnsafeRawBufferPointer, at o: inout Int) -> Int32? {
        guard let u = readUInt32LE(b, at: &o) else { return nil }
        return Int32(bitPattern: u)
    }

    private static func readUInt64LE(_ b: UnsafeRawBufferPointer, at o: inout Int) -> UInt64? {
        guard o + 8 <= b.count else { return nil }
        var value: UInt64 = 0
        withUnsafeMutableBytes(of: &value) { $0.copyBytes(from: b[o..<(o + 8)]) }
        o += 8
        return UInt64(littleEndian: value)
    }

    private static func readDoubleLE(_ b: UnsafeRawBufferPointer, at o: inout Int) -> Double? {
        guard let bits = readUInt64LE(b, at: &o) else { return nil }
        return Double(bitPattern: bits)
    }

    private static func writeUInt32LE(_ value: UInt32, to b: UnsafeMutableRawBufferPointer, at o: inout Int) {
        var le = value.littleEndian
        withUnsafeBytes(of: &le) { b[o..<(o + 4)].copyBytes(from: $0) }
        o += 4
    }

    private static func writeInt32LE(_ value: Int32, to b: UnsafeMutableRawBufferPointer, at o: inout Int) {
        writeUInt32LE(UInt32(bitPattern: value), to: b, at: &o)
    }

    private static func writeDoubleLE(_ value: Double, to b: UnsafeMutableRawBufferPointer, at o: inout Int) {
        var le = value.bitPattern.littleEndian
        withUnsafeBytes(of: &le) { b[o..<(o + 8)].copyBytes(from: $0) }
        o += 8
    }
}

// MARK: - C ABI Export

@_cdecl("natively_ios_measure_text")
public func natively_ios_measure_text(
    _ requestBytes: UnsafePointer<UInt8>?,
    _ requestLen: UInt64,
    _ responseBytes: UnsafeMutablePointer<UInt8>?,
    _ responseCapacity: UInt64,
    _ outResponseLen: UnsafeMutablePointer<UInt64>?
) -> Int32 {
    guard let requestBytes, let responseBytes, let outResponseLen else {
        return -1 // NATIVELY_ERROR_NULL_POINTER
    }
    return NativelyMeasurementHost.measureBatch(
        requestBytes: requestBytes,
        requestLen: requestLen,
        responseBytes: responseBytes,
        responseCapacity: responseCapacity,
        outResponseLen: outResponseLen
    )
}

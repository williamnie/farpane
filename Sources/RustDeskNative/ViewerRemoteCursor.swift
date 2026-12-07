import AppKit
import CoreBridge

/// The local pointer over the video takes the remote pointer's shape, so it stays
/// under the user's hand with no network delay. When the peer draws its pointer
/// into the frames (or reports it hidden), the local pointer is hidden instead,
/// so only one pointer is visible.
final class ViewerRemoteCursor {
    private static let maximumCachedShapes = 128
    private static let hidden = NSCursor(
        image: NSImage(size: NSSize(width: 1, height: 1)), hotSpot: .zero)

    private var shapes: [UInt64: CoreCursorShape] = [:]
    private var shapeOrder: [UInt64] = []
    private var current: CoreCursorShape?
    private var embedded = false
    private var built: (id: UInt64, scale: CGFloat, cursor: NSCursor)?

    /// Applies a Core event; returns true when the visible cursor may have changed.
    func apply(_ event: CoreCursorEvent) -> Bool {
        switch event {
        case .shape(let shape):
            if shapes.updateValue(shape, forKey: shape.id) == nil {
                shapeOrder.append(shape.id)
                if shapeOrder.count > Self.maximumCachedShapes {
                    shapes.removeValue(forKey: shapeOrder.removeFirst())
                }
            }
            if built?.id == shape.id { built = nil }
            current = shape
            return true
        case .select(let id):
            guard let shape = shapes[id] else { return false }
            current = shape
            return true
        case .embedded(let value):
            guard embedded != value else { return false }
            embedded = value
            return true
        }
    }

    func reset() {
        shapes.removeAll()
        shapeOrder.removeAll()
        current = nil
        embedded = false
        built = nil
    }

    /// `scale` is local points per remote video pixel, so the pointer matches the
    /// video; `remoteDisplayScale` is the remote display's backing scale.
    func cursor(scale: CGFloat, remoteDisplayScale: Double) -> NSCursor {
        if embedded { return Self.hidden }
        guard let shape = current else { return .arrow }
        if shape.isTransparent { return Self.hidden }
        let pixels = CGFloat(shape.videoPixelsPerShapePixel(remoteDisplayScale: remoteDisplayScale))
        let scale = min(max(scale * pixels, 0.25), 4)
        if let built, built.id == shape.id, abs(built.scale - scale) < 0.001 {
            return built.cursor
        }
        guard let cursor = Self.makeCursor(shape, scale: scale) else { return .arrow }
        built = (id: shape.id, scale: scale, cursor: cursor)
        return cursor
    }

    private static func makeCursor(_ shape: CoreCursorShape, scale: CGFloat) -> NSCursor? {
        guard
            let representation = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: shape.width, pixelsHigh: shape.height,
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bitmapFormat: [.alphaNonpremultiplied],
                bytesPerRow: shape.width * 4, bitsPerPixel: 32),
            let pixels = representation.bitmapData
        else { return nil }
        shape.rgba.copyBytes(to: pixels, count: shape.rgba.count)
        let size = NSSize(
            width: max(1, CGFloat(shape.width) * scale),
            height: max(1, CGFloat(shape.height) * scale))
        representation.size = size
        let image = NSImage(size: size)
        image.addRepresentation(representation)
        return NSCursor(
            image: image,
            hotSpot: NSPoint(x: CGFloat(shape.hotX) * scale, y: CGFloat(shape.hotY) * scale))
    }
}

import CoreBridgeShim
import Foundation

/// A remote pointer shape: straight RGBA, row-major, `width * height * 4` bytes.
public struct CoreCursorShape: Sendable, Equatable {
    public let id: UInt64
    public let hotX: Int
    public let hotY: Int
    public let width: Int
    public let height: Int
    public let rgba: Data
    /// macOS peers measure the shape in display points, not video pixels.
    public let inDisplayPoints: Bool

    public init?(
        id: UInt64, hotX: Int, hotY: Int, width: Int, height: Int, rgba: Data,
        inDisplayPoints: Bool = false
    ) {
        let maximum = Int(RDN_MAX_CURSOR_DIMENSION)
        guard width > 0, height > 0, width <= maximum, height <= maximum,
            rgba.count == width * height * 4
        else { return nil }
        self.id = id
        self.hotX = min(max(0, hotX), width - 1)
        self.hotY = min(max(0, hotY), height - 1)
        self.width = width
        self.height = height
        self.rgba = rgba
        self.inDisplayPoints = inDisplayPoints
    }

    /// Remote video pixels per shape pixel on a display with this backing scale.
    public func videoPixelsPerShapePixel(remoteDisplayScale: Double) -> Double {
        guard inDisplayPoints, remoteDisplayScale.isFinite, remoteDisplayScale > 0 else { return 1 }
        return remoteDisplayScale
    }

    /// Peers send a fully transparent shape (Linux: a 1×1 sentinel) while the
    /// pointer is hidden or drawn into the video frames instead.
    public var isTransparent: Bool {
        stride(from: 3, to: rgba.count, by: 4).allSatisfy { rgba[rgba.startIndex + $0] == 0 }
    }
}

public enum CoreCursorEvent: Sendable, Equatable {
    case shape(CoreCursorShape)
    case select(id: UInt64)
    case embedded(Bool)
}

func coreCursorEvent(from raw: RDNCursorEvent) -> CoreCursorEvent? {
    guard raw.abi_version == RDN_ABI_VERSION else { return nil }
    switch raw.kind {
    case UInt32(RDN_CURSOR_EVENT_SHAPE.rawValue):
        guard let bytes = raw.rgba, raw.length > 0,
            raw.length <= Int(RDN_MAX_CURSOR_DIMENSION) * Int(RDN_MAX_CURSOR_DIMENSION) * 4,
            let shape = CoreCursorShape(
                id: raw.id, hotX: Int(raw.hot_x), hotY: Int(raw.hot_y), width: Int(raw.width),
                height: Int(raw.height), rgba: Data(bytes: bytes, count: raw.length),
                inDisplayPoints: raw.display_points)
        else { return nil }
        return .shape(shape)
    case UInt32(RDN_CURSOR_EVENT_SELECT.rawValue):
        return .select(id: raw.id)
    case UInt32(RDN_CURSOR_EVENT_EMBEDDED.rawValue):
        return .embedded(raw.embedded)
    default:
        return nil
    }
}

let cursorCallback: RDNCursorCallback = { context, eventPointer in
    guard let context, let eventPointer, let event = coreCursorEvent(from: eventPointer.pointee)
    else { return }
    let box = Unmanaged<CallbackBox>.fromOpaque(context).takeUnretainedValue()
    box.deliverCursor(event)
}

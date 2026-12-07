import CoreBridge
import XCTest

final class CoreCursorShapeTests: XCTestCase {
    func testAcceptsExactRGBAAndClampsHotspot() throws {
        let shape = try XCTUnwrap(
            CoreCursorShape(
                id: 7, hotX: 9, hotY: -1, width: 2, height: 2, rgba: Data(repeating: 255, count: 16)
            ))
        XCTAssertEqual(shape.hotX, 1)
        XCTAssertEqual(shape.hotY, 0)
        XCTAssertFalse(shape.isTransparent)
    }

    func testRejectsMalformedShapes() {
        XCTAssertNil(CoreCursorShape(id: 1, hotX: 0, hotY: 0, width: 0, height: 1, rgba: Data()))
        XCTAssertNil(
            CoreCursorShape(
                id: 1, hotX: 0, hotY: 0, width: 2, height: 2, rgba: Data(count: 12)))
        XCTAssertNil(
            CoreCursorShape(
                id: 1, hotX: 0, hotY: 0, width: 513, height: 1, rgba: Data(count: 513 * 4)))
    }

    func testFullyTransparentShapeIsTheHiddenSentinel() throws {
        let hidden = try XCTUnwrap(
            CoreCursorShape(id: 2, hotX: 0, hotY: 0, width: 1, height: 1, rgba: Data(count: 4)))
        XCTAssertTrue(hidden.isTransparent)
    }

    func testMacOSPointShapeScalesToRetinaVideoPixels() throws {
        let rgba = Data(repeating: 255, count: 16)
        let points = try XCTUnwrap(
            CoreCursorShape(
                id: 3, hotX: 0, hotY: 0, width: 2, height: 2, rgba: rgba, inDisplayPoints: true))
        XCTAssertEqual(points.videoPixelsPerShapePixel(remoteDisplayScale: 2), 2)
        let pixels = try XCTUnwrap(
            CoreCursorShape(id: 4, hotX: 0, hotY: 0, width: 2, height: 2, rgba: rgba))
        XCTAssertEqual(pixels.videoPixelsPerShapePixel(remoteDisplayScale: 2), 1)
    }
}

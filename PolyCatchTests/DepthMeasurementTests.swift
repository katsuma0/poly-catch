import XCTest
import PolyCatchCore

final class DepthMeasurementTests: XCTestCase {
    private let intrinsics = CameraIntrinsics(fx: 1000, fy: 1000, cx: 960, cy: 720)

    private func frame(orientation: CaptureOrientation, depth: (Int, Int) -> Float) -> DepthFrame {
        let w = 256, h = 192
        var values = [Float](repeating: 0, count: w * h)
        for y in 0..<h { for x in 0..<w { values[y * w + x] = depth(x, y) } }
        return DepthFrame(width: w, height: h, depths: values, intrinsics: intrinsics,
                          sensorWidth: 1920, sensorHeight: 1440, orientation: orientation)
    }

    func testFlatPlaneLandscape() throws {
        let f = frame(orientation: .landscapeRight) { _, _ in 0.5 }
        // 400 px apart at 0.5 m with fx 1000 -> 0.2 m
        let length = try XCTUnwrap(DepthMeasurement.length(
            from: Point2(760, 720), to: Point2(1160, 720), imageSize: (1920, 1440), frame: f))
        XCTAssertEqual(length, 0.2, accuracy: 1e-6)
    }

    func testFlatPlanePortraitAndDownscaledImage() throws {
        let f = frame(orientation: .portrait) { _, _ in 0.5 }
        let a = CaptureOrientation.portrait.uprightPoint(fromSensor: Point2(760, 720), sensorWidth: 1920, sensorHeight: 1440)
        let b = CaptureOrientation.portrait.uprightPoint(fromSensor: Point2(1160, 720), sensorWidth: 1920, sensorHeight: 1440)
        // Upright portrait image is 1440 x 1920. Use a half size working copy.
        let length = try XCTUnwrap(DepthMeasurement.length(
            from: a * 0.5, to: b * 0.5, imageSize: (720, 960), frame: f))
        XCTAssertEqual(length, 0.2, accuracy: 1e-6)
    }

    func testTiltedFishUsesBothDepths() throws {
        let f = frame(orientation: .landscapeRight) { x, _ in x < 128 ? 0.5 : 0.6 }
        let length = try XCTUnwrap(DepthMeasurement.length(
            from: Point2(760, 720), to: Point2(1160, 720), imageSize: (1920, 1440), frame: f))
        let expected = ((0.22 * 0.22) + (0.1 * 0.1)).squareRoot()
        XCTAssertEqual(length, expected, accuracy: 1e-6)
    }

    func testHolesAreIgnoredAndEmptyDepthGivesNil() {
        let holes = frame(orientation: .landscapeRight) { x, _ in x % 2 == 0 ? 0 : 0.5 }
        XCTAssertNotNil(DepthMeasurement.length(from: Point2(760, 720), to: Point2(1160, 720),
                                                imageSize: (1920, 1440), frame: holes))
        let empty = frame(orientation: .landscapeRight) { _, _ in 0 }
        XCTAssertNil(DepthMeasurement.length(from: Point2(760, 720), to: Point2(1160, 720),
                                             imageSize: (1920, 1440), frame: empty))
    }

    func testOrientationRoundTrips() {
        let sensor = Point2(300, 1100)
        for o in [CaptureOrientation.landscapeRight, .portrait, .landscapeLeft, .portraitUpsideDown] {
            let up = o.uprightPoint(fromSensor: sensor, sensorWidth: 1920, sensorHeight: 1440)
            let back = o.sensorPoint(fromUpright: up, sensorWidth: 1920, sensorHeight: 1440)
            XCTAssertEqual(back.x, sensor.x, accuracy: 1e-9, "\(o)")
            XCTAssertEqual(back.y, sensor.y, accuracy: 1e-9, "\(o)")
            let size = o.uprightSize(sensorWidth: 1920, sensorHeight: 1440)
            XCTAssertTrue(up.x >= 0 && up.x <= size.width && up.y >= 0 && up.y <= size.height, "\(o)")
        }
    }

    func testPortraitRotatesClockwise() {
        // Sensor top left lands at the upright top right when the phone is upright.
        let p = CaptureOrientation.portrait.uprightPoint(fromSensor: .zero, sensorWidth: 1920, sensorHeight: 1440)
        XCTAssertEqual(p, Point2(1440, 0))
    }
}

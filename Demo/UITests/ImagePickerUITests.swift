import UIKit
import XCTest

final class ImagePickerUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    @MainActor
    func testCancellingPhotoPickerAllowsAnotherPresentation() {
        let app = launchDemo()
        let choosePhoto = app.buttons["choose-photo"]
        let cancel = app.buttons["Cancel"]

        for _ in 0..<2 {
            XCTAssertTrue(choosePhoto.wait(for: \.isHittable, toEqual: true, timeout: 5))
            choosePhoto.tap()

            XCTAssertTrue(cancel.waitForExistence(timeout: 10))
            tapCenter(of: cancel, in: app)

            XCTAssertTrue(cancel.waitForNonExistence(timeout: 5))
            XCTAssertTrue(app.staticTexts["Selection cancelled."].waitForExistence(timeout: 5))
        }
    }

    @MainActor
    func testSwipingDownDismissesPickerAndAllowsReopening() {
        let app = launchDemo()
        let choosePhoto = app.buttons["choose-photo"]
        let cancel = app.buttons["Cancel"]
        let status = app.staticTexts["Selection cancelled."]
        choosePhoto.tap()
        XCTAssertTrue(cancel.waitForExistence(timeout: 10))

        let navigationBar = app.navigationBars.containing(.button, identifier: "Cancel").firstMatch
        let frame = settledFrame(of: navigationBar, in: app)
        let sheetTop = coordinate(in: app, x: frame.midX, y: frame.minY - 8)
        let bottom = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9))
        sheetTop.press(forDuration: 0.05, thenDragTo: bottom)

        XCTAssertTrue(cancel.waitForNonExistence(timeout: 5))
        XCTAssertTrue(status.waitForExistence(timeout: 5))
        XCTAssertTrue(choosePhoto.wait(for: \.isHittable, toEqual: true, timeout: 5))
        choosePhoto.tap()
        XCTAssertTrue(cancel.waitForExistence(timeout: 10))
        tapCenter(of: cancel, in: app)
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 5))
        XCTAssertTrue(status.waitForExistence(timeout: 5))
    }

    @MainActor
    func testSelectingOnePhotoShowsItsPreview() {
        let app = launchDemo()
        app.buttons["choose-photo"].tap()

        let photo = photos(in: app).firstMatch
        XCTAssertTrue(photo.waitForExistence(timeout: 10), app.debugDescription)
        tapCenter(of: photo, in: app)

        assertSelection("1 photo selected.", in: app)
    }

    @MainActor
    func testSelectingMultiplePhotosShowsCountAndPreview() {
        let app = launchDemo()
        app.buttons["choose-multiple"].tap()

        let photos = photos(in: app)
        let secondPhoto = photos.element(boundBy: 1)
        XCTAssertTrue(secondPhoto.waitForExistence(timeout: 10), app.debugDescription)
        tapCenter(of: photos.element(boundBy: 0), in: app)
        tapCenter(of: secondPhoto, in: app)
        app.buttons.matching(NSPredicate(format: "label IN %@", ["Add", "Done"])).firstMatch.tap()

        assertSelection("2 photos selected.", in: app)
    }

    @MainActor
    func testCameraButtonReflectsRearCameraAvailability() {
        let app = launchDemo()
        let camera = app.buttons["take-photo"]
        let isAvailable = UIImagePickerController.isSourceTypeAvailable(.camera)
            && UIImagePickerController.isCameraDeviceAvailable(.rear)

        XCTAssertTrue(camera.waitForExistence(timeout: 5))
        XCTAssertEqual(camera.isEnabled, isAvailable)
    }

    @MainActor
    private func launchDemo() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(en)"]
        app.launch()
        return app
    }

    @MainActor
    private func assertSelection(_ status: String, in app: XCUIApplication) {
        XCTAssertTrue(app.staticTexts[status].waitForExistence(timeout: 5))
        let preview = app.descendants(matching: .any)["photo-preview"]
        XCTAssertTrue(preview.wait(for: \.label, toEqual: "Selected photo preview", timeout: 5))
    }

    @MainActor
    private func photos(in app: XCUIApplication) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(NSPredicate(
            format: "(elementType == %d OR elementType == %d) AND label BEGINSWITH %@",
            XCUIElement.ElementType.image.rawValue,
            XCUIElement.ElementType.cell.rawValue,
            "Photo,"
        ))
    }

    @MainActor
    private func tapCenter(of element: XCUIElement, in app: XCUIApplication) {
        let frame = settledFrame(of: element, in: app)
        coordinate(in: app, x: frame.midX, y: frame.midY).tap()
    }

    @MainActor
    private func settledFrame(of element: XCUIElement, in app: XCUIApplication) -> CGRect {
        let appFrame = app.frame
        let deadline = ContinuousClock.now + .seconds(5)
        var previous = CGRect.null
        while ContinuousClock.now < deadline {
            let frame = element.frame
            if frame == previous, !frame.isEmpty,
               appFrame.contains(CGPoint(x: frame.midX, y: frame.midY)) {
                return frame
            }
            previous = frame
            // The picker runs outside the test process and can still be animating.
            Thread.sleep(forTimeInterval: 0.25)
        }
        XCTFail("The picker element frame did not settle on screen")
        return previous
    }

    @MainActor
    private func coordinate(in app: XCUIApplication, x: CGFloat, y: CGFloat) -> XCUICoordinate {
        let frame = app.frame
        return app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: x - frame.minX, dy: y - frame.minY))
    }
}

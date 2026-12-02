import PhotosUI
import SwanDevice
import UIKit
import XCTest

final class ImagePickerPresentationTests: XCTestCase {
    @MainActor
    func testCancellingActiveTaskDismissesPickerAndAllowsReopening() async throws {
        let presenter = try await rootController()
        let picker = ImagePicker()
        var result: ImagePicker.PickerResult?
        let selection = Task {
            result = await picker.presentLibrary(on: presenter)
        }
        defer { selection.cancel() }

        _ = try await presentedPicker(on: presenter)
        selection.cancel()

        assertCancelled(try await waitFor("cancelled selection") { result })
        XCTAssertNil(presenter.presentedViewController)

        var nextResult: ImagePicker.PickerResult?
        let nextSelection = Task {
            nextResult = await picker.presentLibrary(on: presenter)
        }
        defer { nextSelection.cancel() }

        let nextPicker = try await presentedPicker(on: presenter)
        try cancelFromPicker(nextPicker)
        assertCancelled(try await waitFor("second selection to finish") { nextResult })
        XCTAssertNil(presenter.presentedViewController)
    }

    @MainActor
    func testOverlappingRequestLeavesFirstPickerActive() async throws {
        let presenter = try await rootController()
        let picker = ImagePicker()
        var firstResult: ImagePicker.PickerResult?
        let first = Task {
            firstResult = await picker.presentLibrary(on: presenter)
        }
        defer { first.cancel() }
        let firstPicker = try await presentedPicker(on: presenter)

        var secondResult: ImagePicker.PickerResult?
        let second = Task {
            secondResult = await picker.presentLibrary(on: presenter)
        }
        defer { second.cancel() }

        assertCancelled(try await waitFor("overlapping request to return") { secondResult })
        XCTAssertTrue(presenter.presentedViewController === firstPicker)
        XCTAssertNil(firstResult)

        try cancelFromPicker(firstPicker)
        assertCancelled(try await waitFor("first selection to finish") { firstResult })
        XCTAssertNil(presenter.presentedViewController)
    }

    @MainActor
    private func rootController() async throws -> UIViewController {
        try await waitFor("the demo window") {
            UIApplication.shared.connectedScenes
                .compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController }
                .first { $0.viewIfLoaded?.window != nil }
        }
    }

    @MainActor
    private func presentedPicker(on presenter: UIViewController) async throws -> PHPickerViewController {
        try await waitFor("the photo picker to appear") {
            guard let picker = presenter.presentedViewController as? PHPickerViewController,
                  picker.viewIfLoaded?.window != nil, !picker.isBeingPresented else { return nil }
            return picker
        }
    }

    @MainActor
    private func cancelFromPicker(_ picker: PHPickerViewController) throws {
        let delegate = try XCTUnwrap(picker.delegate)
        delegate.picker(picker, didFinishPicking: [])
    }

    @MainActor
    private func waitFor<Value>(
        _ description: String,
        file: StaticString = #filePath,
        line: UInt = #line,
        value: () -> Value?
    ) async throws -> Value {
        let deadline = ContinuousClock.now + .seconds(10)
        while ContinuousClock.now < deadline {
            if let result = value() { return result }
            try await Task.sleep(for: .milliseconds(50))
        }
        return try XCTUnwrap(value(), "Timed out waiting for \(description)", file: file, line: line)
    }

    private func assertCancelled(
        _ result: ImagePicker.PickerResult,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        guard case .cancelled = result else {
            XCTFail("Expected .cancelled, got \(result)", file: file, line: line)
            return
        }
    }
}

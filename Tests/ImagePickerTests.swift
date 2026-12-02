#if os(iOS)

import PhotosUI
import Testing
import UIKit
@testable import SwanDevice

@MainActor
struct ImagePickerTests {
    @Test
    func libraryRequiresAnAttachedPresenter() async {
        let result = await ImagePicker().presentLibrary(on: UIViewController())
        #expect(isCancelled(result))
    }

    @Test
    func cancelledTaskReturnsCancellationBeforePresentation() async {
        let task = Task { @MainActor in
            await ImagePicker().presentCameraCapture(on: UIViewController())
        }
        task.cancel()
        #expect(isCancelled(await task.value))
    }

    @Test(.enabled("Requires an unavailable rear camera") {
        await MainActor.run {
            !UIImagePickerController.isSourceTypeAvailable(.camera)
                || !UIImagePickerController.isCameraDeviceAvailable(.rear)
        }
    })
    func cameraUnavailableReturnsCancellation() async {
        let result = await ImagePicker().presentCameraCapture(on: UIViewController())
        #expect(isCancelled(result))
    }

    @Test
    func capturePrefersEditedImage() async {
        let original = UIImage()
        let edited = UIImage()
        let result = await cameraResult([.originalImage: original, .editedImage: edited])
        guard case .camera(let image) = result else {
            Issue.record("Expected a camera image")
            return
        }
        #expect(image === edited)
    }

    @Test
    func captureFallsBackToOriginalImage() async {
        let original = UIImage()
        let result = await cameraResult([.originalImage: original])
        guard case .camera(let image) = result else {
            Issue.record("Expected a camera image")
            return
        }
        #expect(image === original)
    }

    @Test
    func missingCaptureImageReturnsCancellation() async {
        #expect(isCancelled(await cameraResult([:])))
    }

    @Test
    func cameraCancelCompletesOnlyOnce() async {
        let picker = UIImagePickerController()
        let delegate = ImagePicker.Delegate(picker: picker)
        let result = await withCheckedContinuation { continuation in
            delegate.continuation = continuation
            delegate.imagePickerControllerDidCancel(picker)
            delegate.imagePickerControllerDidCancel(picker)
        }
        #expect(isCancelled(result))
        #expect(delegate.continuation == nil)
    }

    @Test
    func emptyPhotoSelectionReturnsCancellation() async {
        let picker = PHPickerViewController(configuration: PHPickerConfiguration())
        let delegate = ImagePicker.Delegate(picker: picker)
        let result = await withCheckedContinuation { continuation in
            delegate.continuation = continuation
            delegate.picker(picker, didFinishPicking: [])
        }
        #expect(isCancelled(result))
    }

    private func cameraResult(_ info: [UIImagePickerController.InfoKey: Any]) async -> ImagePicker.PickerResult {
        let picker = UIImagePickerController()
        let delegate = ImagePicker.Delegate(picker: picker)
        return await withCheckedContinuation { continuation in
            delegate.continuation = continuation
            delegate.imagePickerController(picker, didFinishPickingMediaWithInfo: info)
        }
    }

    private func isCancelled(_ result: ImagePicker.PickerResult) -> Bool {
        if case .cancelled = result { return true }
        return false
    }
}

#endif

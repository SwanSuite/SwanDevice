//
//  ImagePicker.swift
//  SwanKit
//
//  Created by Stanislav Pletnev on 2026-07-16.
//  Copyright © 2026 Anobisoft. Licensed under the MIT License.
//

#if os(iOS)

import UIKit
import PhotosUI

/// Captures images with the camera or lets the user select photos from the library.
@MainActor
public final class ImagePicker {

    /// The outcome of a camera capture or photo selection.
    public enum PickerResult: Sendable {

        /// The user or task cancelled the operation, or the picker could not be presented.
        case cancelled

        /// A single confirmed image asset captured via native camera hardware devices (handles edited cuts automatically).
        ///
        /// - Parameter image: The raw or cropped `UIImage` instance acquired directly from the device lens context.
        case camera(UIImage)

        /// A single atomic photo catalog selection package containing a singular raw system result wrapper.
        ///
        /// - Parameter result: The native PhotosUI metadata packet returned for single selections.
        case pickerSingle(PHPickerResult)

        /// A collection sequence containing multiple raw system asset result elements.
        ///
        /// - Parameter results: The array of native PhotosUI metadata packets returned during multi-selection streams.
        case pickerMultiple([PHPickerResult])
    }

    /// Instantiates a new, standalone `ImagePicker` coordinator node.
    public init() {}

    private var isPresenting = false

    /// Presents the camera and returns the captured image or cancellation after dismissal.
    ///
    /// - Note: Cancel the calling task to dismiss the picker programmatically.
    ///   Calling `dismiss()` directly can leave the task suspended.
    public func presentCameraCapture(
        on viewController: UIViewController,
        with config: CameraConfig = .default
    ) async -> PickerResult {
        guard !isPresenting, !Task.isCancelled,
              UIImagePickerController.isSourceTypeAvailable(.camera),
              UIImagePickerController.isCameraDeviceAvailable(config.cameraDevice) else {
            return .cancelled
        }

        isPresenting = true
        defer { isPresenting = false }
        let granted = await Access.Capture.Video.requestAccess()
        guard !Task.isCancelled else { return .cancelled }
        guard granted else {
            Access.Capture.Video.openSettings()
            return .cancelled
        }

        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.allowsEditing = config.allowsEditing
        picker.cameraDevice = config.cameraDevice
        if UIImagePickerController.isFlashAvailable(for: config.cameraDevice) {
            picker.cameraFlashMode = config.cameraFlashMode
        }
        let delegate = Delegate(picker: picker)
        picker.delegate = delegate
        return await present(picker, on: viewController, delegate: delegate)
    }

    /// Presents the system photo picker and returns the selection or cancellation after dismissal.
    ///
    /// - Note: Cancel the calling task to dismiss the picker programmatically.
    ///   Calling `dismiss()` directly can leave the task suspended.
    public func presentLibrary(
        on viewController: UIViewController,
        with config: LibraryConfig = .default
    ) async -> PickerResult {
        guard !isPresenting else { return .cancelled }
        isPresenting = true
        defer { isPresenting = false }

        var phConfig = PHPickerConfiguration()
        phConfig.filter = .images
        phConfig.selectionLimit = config.selectionLimit

        let picker = PHPickerViewController(configuration: phConfig)
        let delegate = Delegate(picker: picker)
        picker.delegate = delegate
        return await present(picker, on: viewController, delegate: delegate)
    }

    private func present(
        _ picker: UIViewController,
        on viewController: UIViewController,
        delegate: Delegate
    ) async -> PickerResult {
        guard !Task.isCancelled, viewController.viewIfLoaded?.window != nil,
              !viewController.isBeingDismissed, viewController.presentedViewController == nil else {
            return .cancelled
        }

        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                delegate.continuation = continuation
                picker.presentationController?.delegate = delegate
                viewController.present(picker, animated: true)
                if picker.presentingViewController == nil {
                    delegate.deliver(result: .cancelled)
                }
            }
        } onCancel: {
            Task { @MainActor in
                delegate.deliver(result: .cancelled)
            }
        }
    }
}

// Retroactively inject strict compiler-level concurrency approval flags onto the legacy system result metadata class
extension PHPickerResult: @unchecked @retroactive Sendable {}

#endif

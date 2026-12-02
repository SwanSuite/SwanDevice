//
//  ImagePickerDelegate.swift
//  SwanKit
//
//  Created by Stanislav Pletnev on 2026-07-16.
//  Copyright © 2026 Anobisoft. Licensed under the MIT License.
//

#if os(iOS)

import UIKit
import PhotosUI

extension ImagePicker {

    @MainActor
    final class Delegate: NSObject, UIAdaptivePresentationControllerDelegate {
        var continuation: CheckedContinuation<PickerResult, Never>?
        private weak var picker: UIViewController?

        init(picker: UIViewController) {
            self.picker = picker
        }

        func deliver(result: PickerResult) {
            guard let continuation else { return }
            self.continuation = nil

            if let picker, picker.presentingViewController != nil, !picker.isBeingDismissed {
                picker.dismiss(animated: true) {
                    continuation.resume(returning: result)
                }
            } else {
                continuation.resume(returning: result)
            }
        }

        func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
            deliver(result: .cancelled)
        }
    }
}

// MARK: - Legacy UIImagePickerControllerDelegate Conformance (Camera Operations)

extension ImagePicker.Delegate: UIImagePickerControllerDelegate, UINavigationControllerDelegate {

    public func imagePickerController(
        _ picker: UIImagePickerController,
        didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]
    ) {
        if let image = (info[.editedImage] as? UIImage) ?? (info[.originalImage] as? UIImage) {
            deliver(result: .camera(image))
        } else {
            deliver(result: .cancelled)
        }
    }

    public func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        deliver(result: .cancelled)
    }
}

// MARK: - Modern PHPickerViewControllerDelegate Conformance (Library Multi-selection)

extension ImagePicker.Delegate: PHPickerViewControllerDelegate {

    public func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        guard !results.isEmpty else {
            deliver(result: .cancelled)
            return
        }

        if results.count == 1 {
            deliver(result: .pickerSingle(results[0]))
        } else {
            deliver(result: .pickerMultiple(results))
        }
    }
}

#endif

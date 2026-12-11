//
//  PickerViewController.swift
//  SwanDeviceDemo
//
//  Created by Stanislav Pletnev on 2026-07-16.
//  Copyright © 2026 Anobisoft. Licensed under the MIT License.
//

import PhotosUI
import SwanDevice
import UIKit

final class PickerViewController: UIViewController {
    private let picker = ImagePicker()
    private let statusLabel = UILabel()
    private let preview = UIImageView()
    private var previewRequestID = UUID()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        let title = UILabel()
        title.text = "SwanDevice"
        title.font = .preferredFont(forTextStyle: .largeTitle)
        title.adjustsFontForContentSizeCategory = true

        statusLabel.text = "Choose a photo source."
        statusLabel.numberOfLines = 0
        statusLabel.accessibilityIdentifier = "picker-status"

        preview.contentMode = .scaleAspectFit
        preview.layer.cornerRadius = 12
        preview.clipsToBounds = true
        preview.isAccessibilityElement = true
        preview.accessibilityIdentifier = "photo-preview"

        let library = makeButton("Choose Photo", id: "choose-photo") { [weak self] in
            self?.choosePhotos(limit: 1)
        }
        let multiple = makeButton("Choose Multiple Photos", id: "choose-multiple") { [weak self] in
            self?.choosePhotos(limit: 0)
        }
        let camera = makeButton("Take Photo", id: "take-photo") { [weak self] in
            self?.takePhoto()
        }
        camera.isEnabled = UIImagePickerController.isSourceTypeAvailable(.camera)
            && UIImagePickerController.isCameraDeviceAvailable(.rear)

        let stack = UIStackView(arrangedSubviews: [title, library, multiple, camera, statusLabel, preview])
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        let safeArea = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: safeArea.topAnchor, constant: 24),
            stack.leadingAnchor.constraint(equalTo: safeArea.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: safeArea.trailingAnchor, constant: -24),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: safeArea.bottomAnchor, constant: -24),
            preview.heightAnchor.constraint(equalTo: safeArea.heightAnchor, multiplier: 0.35)
        ])
    }

    private func makeButton(_ title: String, id: String, action: @escaping @MainActor () -> Void) -> UIButton {
        var config = UIButton.Configuration.tinted()
        config.title = title
        let button = UIButton(configuration: config, primaryAction: UIAction { _ in action() })
        button.accessibilityIdentifier = id
        return button
    }

    private func choosePhotos(limit: Int) {
        statusLabel.text = "Selecting photos…"
        Task {
            let result = await picker.presentLibrary(on: self, with: .init(selectionLimit: limit))
            show(result)
        }
    }

    private func takePhoto() {
        statusLabel.text = "Taking photo…"
        Task {
            let result = await picker.presentCameraCapture(on: self)
            show(result)
        }
    }

    private func show(_ result: ImagePicker.PickerResult) {
        previewRequestID = UUID()
        preview.image = nil
        preview.accessibilityLabel = nil
        switch result {
        case .cancelled:
            statusLabel.text = "Selection cancelled."
        case .camera(let image):
            statusLabel.text = "Photo captured."
            showPreview(image)
        case .pickerSingle(let photo):
            statusLabel.text = "1 photo selected."
            loadPreview(from: photo)
        case .pickerMultiple(let photos):
            statusLabel.text = "\(photos.count) photos selected."
            if let first = photos.first {
                loadPreview(from: first)
            }
        }
    }

    private func loadPreview(from photo: PHPickerResult) {
        let requestID = previewRequestID
        photo.itemProvider.loadObject(ofClass: UIImage.self) { [weak self] image, _ in
            let previewImage = image as? UIImage
            Task { @MainActor in
                guard let self, self.previewRequestID == requestID else { return }
                self.showPreview(previewImage)
            }
        }
    }

    private func showPreview(_ image: UIImage?) {
        preview.image = image
        preview.accessibilityLabel = image == nil ? nil : "Selected photo preview"
    }
}

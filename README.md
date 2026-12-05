# SwanDevice

[![Swift 6](https://img.shields.io/badge/Swift-6-52B1F4.svg)](https://www.swift.org/)
[![Swift Package Manager](https://img.shields.io/badge/Swift_Package_Manager-compatible-52B1F4.svg)](https://www.swift.org/documentation/package-manager/)
![Platforms](https://img.shields.io/badge/platforms-macOS_%7C_iOS_%7C_tvOS-lightgrey.svg)
[![MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
![Repository Size](https://img.shields.io/github/repo-size/SwanSuite/SwanDevice?color=lightgrey)
![GitHub release (latest by date)](https://img.shields.io/github/v/release/SwanSuite/SwanDevice?color=52B1F4)

[![Русский](https://img.shields.io/badge/Language-%D0%A0%D1%83%D1%81%D1%81%D0%BA%D0%B8%D0%B9-52B1F4.svg)](README.ru.md)

SwanDevice is a Swift package for requesting media permissions, capturing or selecting images, and transcribing microphone audio.

## Requirements

Swift 6.0 or later. SwanCore is a dependency of the iOS target.

| API | iOS 17+ | macOS 14+ | tvOS 17+ |
| --- | --- | --- | --- |
| `Access.PhotoLibrary` | Yes | Yes | Yes |
| `Access.Capture.Audio`, `Access.Capture.Video` | Yes | Yes | Yes |
| `Access.SpeechRecognizer`, `SpeechRecognizer` | Yes | Yes | — |
| `ImagePicker` | Yes | — | — |

## Installation

Add the GitHub package dependency and reference its product in your target.

```swift
.package(url: "https://github.com/SwanSuite/SwanDevice", from: "1.0.0")
```

```swift
.product(name: "SwanDevice", package: "SwanDevice")
```

For a local checkout, use `.package(path: "../SwanDevice")` with a path relative to the consuming package. In Xcode, add the GitHub URL or the local package directory and link the `SwanDevice` product.

## Permissions

Add the usage descriptions for the APIs your app calls to the app target's `Info.plist`.

| Feature | Usage description key |
| --- | --- |
| Microphone access | `NSMicrophoneUsageDescription` |
| Speech recognition | `NSSpeechRecognitionUsageDescription` |
| Camera capture | `NSCameraUsageDescription` |
| Read/write access through `Access.PhotoLibrary` | `NSPhotoLibraryUsageDescription` |
| Add-only access through `Access.PhotoLibrary` | `NSPhotoLibraryAddUsageDescription` |

For a sandboxed macOS app, enable **Audio Input** in App Sandbox to use the microphone. The `Access` types expose async permission requests and `openSettings()`.

## Image selection on iOS

Call `presentLibrary` or `presentCameraCapture` on the main actor with a visible view controller. Each method returns a `PickerResult` after dismissal. A concurrent call on the same instance returns `.cancelled`.

```swift
import SwanDevice

let picker = ImagePicker()
let result = await picker.presentLibrary(on: viewController, with: .init(selectionLimit: 0))
switch result {
case .pickerSingle(let photo):
    print(photo.itemProvider)
case .pickerMultiple(let photos):
    print(photos.count)
default:
    break
}
```

A selection limit of `0` allows multiple selections without a count limit. The system picker provides the selected items without requesting direct photo-library access. Camera capture returns the image in `.camera(image)`.

<sub>For programmatic dismissal, cancel the task awaiting the picker. Calling <code>dismiss()</code> directly can leave the task suspended.</sub>

## ImagePicker demo

Open [SwanDeviceDemo.xcodeproj](Demo/SwanDeviceDemo.xcodeproj) in Xcode and select the `SwanDeviceDemo` scheme and an iPhone simulator. Before running **Product → Test**, launch the simulator and run `bash Demo/seed-simulator-photos.sh` from the package root to add two sample images. If several simulators are booted, pass the target simulator's UUID as the first argument.

The tests cover single and multiple selection, image previews, camera availability, dismissal by button or swipe, cancellation of an active task, and overlapping requests. Run on a device to try camera capture.

## Speech recognition on iOS and macOS

Keep the same `SpeechRecognizer` instance between the start and stop actions. Call both methods on the main actor. `startRecording()` requests microphone and speech permissions. `stopRecording()` returns the final transcription or throws an error. Observe `state` to update the recording UI.

```swift
import SwanDevice

let recognizer = SpeechRecognizer()
try await recognizer.startRecording()

// Call from the stop action.
let transcript = try await recognizer.stopRecording()
```

On iOS, the default `.automatic` policy assumes exclusive control of the shared `AVAudioSession`. The recognizer selects `.record` and activates the session. When recording ends, it deactivates the session and restores its previous category, mode, and options.

If your app manages the shared session, use `SpeechRecognizer(audioSessionPolicy: .managedByCaller)`. Configure and activate the session before recording. Use `.playAndRecord` for simultaneous recording and playback, and let the app decide when to deactivate the session.

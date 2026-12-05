# SwanDevice

[![Swift 6](https://img.shields.io/badge/Swift-6-52B1F4.svg)](https://www.swift.org/)
[![Swift Package Manager](https://img.shields.io/badge/Swift_Package_Manager-compatible-52B1F4.svg)](https://www.swift.org/documentation/package-manager/)
![Platforms](https://img.shields.io/badge/platforms-macOS_%7C_iOS_%7C_tvOS-lightgrey.svg)
[![MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
![Repository Size](https://img.shields.io/github/repo-size/SwanSuite/SwanDevice?color=lightgrey)
![GitHub release (latest by date)](https://img.shields.io/github/v/release/SwanSuite/SwanDevice?color=52B1F4)

[![English](https://img.shields.io/badge/Language-English-EBAC73.svg)](README.md)

SwanDevice — пакет Swift для запроса разрешений, съёмки и выбора изображений, а также распознавания речи с микрофона.

## Требования

Swift 6.0 или новее. Для целевого модуля на iOS используется зависимость SwanCore.

| API | iOS 17+ | macOS 14+ | tvOS 17+ |
| --- | --- | --- | --- |
| `Access.PhotoLibrary` | Да | Да | Да |
| `Access.Capture.Audio`, `Access.Capture.Video` | Да | Да | Да |
| `Access.SpeechRecognizer`, `SpeechRecognizer` | Да | Да | — |
| `ImagePicker` | Да | — | — |

## Подключение

Добавьте зависимость из GitHub и укажите её продукт в зависимостях целевого модуля.

```swift
.package(url: "https://github.com/SwanSuite/SwanDevice", from: "1.0.0")
```

```swift
.product(name: "SwanDevice", package: "SwanDevice")
```

Для локальной копии используйте `.package(path: "../SwanDevice")` с путём относительно подключающего пакета. В Xcode добавьте URL GitHub или локальную папку пакета и подключите продукт `SwanDevice`.

## Разрешения

Добавьте в `Info.plist` приложения описания для используемых разрешений.

| Возможность | Ключ описания |
| --- | --- |
| Доступ к микрофону | `NSMicrophoneUsageDescription` |
| Распознавание речи | `NSSpeechRecognitionUsageDescription` |
| Съёмка камерой | `NSCameraUsageDescription` |
| Чтение и запись через `Access.PhotoLibrary` | `NSPhotoLibraryUsageDescription` |
| Только добавление фото через `Access.PhotoLibrary` | `NSPhotoLibraryAddUsageDescription` |

Для доступа к микрофону в приложении macOS с песочницей включите **Audio Input** в App Sandbox. Типы `Access` предоставляют асинхронный запрос разрешений и метод `openSettings()`.

## Выбор изображений на iOS

Вызывайте `presentLibrary` или `presentCameraCapture` на главном акторе, передав видимый контроллер. Методы возвращают `PickerResult` после закрытия экрана. Параллельный вызов на том же экземпляре возвращает `.cancelled`.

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

Значение `selectionLimit: 0` позволяет выбрать изображения без ограничения по количеству. Системный пикер возвращает выбранные фото без запроса прямого доступа к медиатеке. При съёмке камера возвращает изображение в результате `.camera(image)`.

<sub>Для программного закрытия пикера отмените ожидающую задачу. Прямой вызов <code>dismiss()</code> может оставить задачу в ожидании результата.</sub>

## Демо ImagePicker

Откройте [SwanDeviceDemo.xcodeproj](Demo/SwanDeviceDemo.xcodeproj) в Xcode и выберите схему `SwanDeviceDemo` и симулятор iPhone. Перед запуском **Product → Test** запустите симулятор и выполните `bash Demo/seed-simulator-photos.sh` из корня пакета, чтобы добавить два тестовых изображения. Если запущено несколько симуляторов, передайте UUID нужного симулятора первым аргументом.

Тесты проверяют выбор одного и нескольких фото, предпросмотр, доступность камеры, закрытие кнопкой или свайпом, отмену активной задачи и параллельные запросы. Съёмку можно попробовать на устройстве.

## Распознавание речи на iOS и macOS

Используйте один экземпляр `SpeechRecognizer` для запуска и остановки записи. Вызывайте оба метода на главном акторе. `startRecording()` запрашивает доступ к микрофону и распознаванию речи. `stopRecording()` возвращает итоговый текст или выбрасывает ошибку. Для обновления интерфейса можно наблюдать за свойством `state`.

```swift
import SwanDevice

let recognizer = SpeechRecognizer()
try await recognizer.startRecording()

// Вызовите в обработчике остановки.
let transcript = try await recognizer.stopRecording()
```

На iOS режим по умолчанию `.automatic` предполагает единоличное управление общей `AVAudioSession`. Распознаватель устанавливает категорию `.record` и активирует сессию. После записи он деактивирует сессию и восстанавливает прежнюю категорию, режим и опции.

Если приложение управляет общей сессией, используйте `SpeechRecognizer(audioSessionPolicy: .managedByCaller)`. Настройте и активируйте сессию до начала записи. Для одновременной записи и воспроизведения используйте `.playAndRecord`. Момент деактивации определяет приложение.

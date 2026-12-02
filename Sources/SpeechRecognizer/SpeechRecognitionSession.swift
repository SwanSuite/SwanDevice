//
//  SpeechRecognitionSession.swift
//  SwanKit
//
//  Created by Stanislav Pletnev on 2026-07-16.
//  Copyright © 2026 Anobisoft. Licensed under the MIT License.
//

#if os(iOS) || os(macOS)

import AVFoundation
import Speech

@MainActor
protocol SpeechRecognitionSessionProtocol {
    func requestPermission() async throws
    func start(completion: @escaping @Sendable (Result<String, any Error>) -> Void) throws
        -> any SpeechRecognitionAudioInput
    func cancel()
}

protocol SpeechRecognitionAudioInput: Sendable {
    func append(_ buffer: AVAudioPCMBuffer)
    func endAudio()
}

@MainActor
final class SpeechRecognitionSession<Permission: AccessProvider>: SpeechRecognitionSessionProtocol
where Permission.AuthorizationStatus == SFSpeechRecognizerAuthorizationStatus {
    private let recognizer = SFSpeechRecognizer() ?? SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var task: SFSpeechRecognitionTask?

    func requestPermission() async throws {
        let status = await Permission.requestAccess()
        try Task.checkCancellation()
        guard status == .authorized else {
            Permission.openSettings()
            throw SpeechRecognizer.RecordingError.speechRecognitionAccessDenied(status: status)
        }
    }

    func start(completion: @escaping @Sendable (Result<String, any Error>) -> Void) throws
        -> any SpeechRecognitionAudioInput {
        guard let recognizer, recognizer.isAvailable else {
            throw SpeechRecognizer.RecordingError.speechRecognizerUnavailable
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = false
        let input = RecognitionAudioInput(request: request)
        task = recognizer.recognitionTask(with: request) { @Sendable result, error in
            if let error {
                completion(.failure(error))
            } else if let result, result.isFinal {
                completion(.success(result.bestTranscription.formattedString))
            }
        }
        return input
    }

    func cancel() {
        task?.cancel()
        task = nil
    }
}

/// Serializes audio delivery with the end-of-input signal for one request.
private final class RecognitionAudioInput: SpeechRecognitionAudioInput, @unchecked Sendable {
    private let request: SFSpeechAudioBufferRecognitionRequest
    private let lock = NSLock()
    private var ended = false

    init(request: SFSpeechAudioBufferRecognitionRequest) {
        self.request = request
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        lock.lock()
        defer { lock.unlock() }
        guard !ended else { return }
        request.append(buffer)
    }

    func endAudio() {
        lock.withLock {
            ended = true
            request.endAudio()
        }
    }
}

#endif

#if os(iOS) || os(macOS)

import AVFoundation
import Testing
@testable import SwanDevice

@MainActor
struct SpeechRecognizerTests {
    private let recorder = TestAudioRecorder()
    private let recognition = TestRecognitionSession()
    private let recognizer: SpeechRecognizer

    init() {
        recognizer = SpeechRecognizer(recorder: recorder, recognition: recognition)
    }

    @Test
    func stopReturnsFinalTranscription() async throws {
        recognition.resultOnEndAudio = .success("Recognized text")

        try await recognizer.startRecording()
        #expect(recognizer.state == .recording)

        let transcript = try await recognizer.stopRecording()
        #expect(transcript == "Recognized text")
        #expect(recorder.stopCount == 1)
        #expect(recognizer.state == .idle)
    }

    @Test
    func rejectsStopWhileIdleAndSecondStartWhileRecording() async throws {
        await #expect(throws: SpeechRecognizer.StateError.invalidStop(state: .idle)) {
            try await recognizer.stopRecording()
        }

        try await recognizer.startRecording()
        await #expect(throws: SpeechRecognizer.StateError.invalidStart(state: .recording)) {
            try await recognizer.startRecording()
        }
        #expect(recognition.startCount == 1)

        recognition.resultOnEndAudio = .success("")
        _ = try await recognizer.stopRecording()
    }

    @Test
    func permissionFailureReturnsToIdleAndAllowsRetry() async throws {
        recognition.permissionError = .permissionDenied
        await #expect(throws: TestError.permissionDenied) {
            try await recognizer.startRecording()
        }
        #expect(recognizer.state == .idle)
        #expect(recognition.startCount == 0)

        recognition.permissionError = nil
        recognition.resultOnEndAudio = .success("Retried")
        try await recognizer.startRecording()
        let transcript = try await recognizer.stopRecording()
        #expect(transcript == "Retried")
    }

    @Test
    func recognitionFailureIsReturnedByStop() async throws {
        recognition.resultOnEndAudio = .failure(TestError.recognitionFailed)
        try await recognizer.startRecording()

        await #expect(throws: TestError.recognitionFailed) {
            try await recognizer.stopRecording()
        }
        #expect(recorder.stopCount == 1)
        #expect(recognizer.state == .idle)
    }

    @Test
    func cancellingStopCancelsRecognitionAndReturnsToIdle() async throws {
        try await recognizer.startRecording()
        let stop = Task { @MainActor in
            try await recognizer.stopRecording()
        }
        stop.cancel()

        await #expect(throws: CancellationError.self) {
            try await stop.value
        }
        #expect(recognition.cancelCount == 1)
        #expect(recorder.stopCount == 1)
        #expect(recognizer.state == .idle)
    }
}

private enum TestError: Error, Equatable {
    case permissionDenied
    case recognitionFailed
}

@MainActor
private final class TestAudioRecorder: AudioRecording {
    private(set) var stopCount = 0

    func start(prepareAudioReceiver: @MainActor () async throws -> AudioBufferReceiver) async throws {
        _ = try await prepareAudioReceiver()
    }

    func stop() throws {
        stopCount += 1
    }
}

@MainActor
private final class TestRecognitionSession: SpeechRecognitionSessionProtocol {
    var permissionError: TestError?
    var resultOnEndAudio: Result<String, any Error>?
    private(set) var startCount = 0
    private(set) var cancelCount = 0

    func requestPermission() async throws {
        if let permissionError { throw permissionError }
    }

    func start(completion: @escaping @Sendable (Result<String, any Error>) -> Void) throws
        -> any SpeechRecognitionAudioInput {
        startCount += 1
        return TestAudioInput { [weak self] in
            Task { @MainActor in
                if let result = self?.resultOnEndAudio {
                    completion(result)
                }
            }
        }
    }

    func cancel() {
        cancelCount += 1
    }
}

private struct TestAudioInput: SpeechRecognitionAudioInput {
    let onEnd: @Sendable () -> Void

    func append(_ buffer: AVAudioPCMBuffer) {}

    func endAudio() {
        onEnd()
    }
}

#endif

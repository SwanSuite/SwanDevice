//
//  SpeechRecognizer.swift
//  SwanKit
//
//  Created by Stanislav Pletnev on 2026-07-16.
//  Copyright © 2026 Anobisoft. Licensed under the MIT License.
//

#if os(iOS) || os(macOS)

import AVFoundation
import Observation
import Speech

/// Captures microphone audio and transcribes it using Apple's Speech framework.
@MainActor
@Observable
public class SpeechRecognizer {

    /// The current phase of a recording session.
    public enum State: Equatable, Sendable {
        case idle
        case requestingPermissions
        case recording
        /// Recognition is finishing after a call to `stopRecording()`.
        case finishing
        /// Recognition ended and its outcome is ready for `stopRecording()`.
        case resultReady
    }

    /// An operation was called in a state that does not allow it.
    public enum StateError: Error, Equatable, Sendable {
        case invalidStart(state: State)
        case invalidStop(state: State)
    }

    public enum RecordingError: Error, Equatable, Sendable {
        case speechRecognitionAccessDenied(status: SFSpeechRecognizerAuthorizationStatus)
        case speechRecognizerUnavailable
    }

#if os(iOS)
    public enum AudioSessionPolicy: Sendable {
        /// Gives the recognizer exclusive control of the app's shared audio session while recording.
        ///
        /// The recognizer sets the category to `.record` and activates the session.
        /// When recording ends, it deactivates the session and restores the previous configuration.
        /// Use `.managedByCaller` if the app already manages the shared session or needs playback during recording.
        case automatic
        /// Leaves configuration, activation, and deactivation of the shared audio session to the app.
        ///
        /// Configure and activate the session before starting recording. Use `.playAndRecord`
        /// if the app needs to play audio while recording.
        case managedByCaller
    }
#endif

    public private(set) var state: State = .idle

    private let recorder: any AudioRecording
    private let recognition: any SpeechRecognitionSessionProtocol
    @ObservationIgnored private var audioInput: (any SpeechRecognitionAudioInput)?
    @ObservationIgnored private var recordingID: UUID?
    @ObservationIgnored private var pendingResult: Result<String, any Error>?
    @ObservationIgnored private var stopContinuation: CheckedContinuation<String, any Error>?

    init(recorder: any AudioRecording, recognition: any SpeechRecognitionSessionProtocol) {
        self.recorder = recorder
        self.recognition = recognition
    }

#if os(iOS)
    /// Creates a speech recognizer with the specified audio session policy.
    ///
    /// - Parameter audioSessionPolicy: Defaults to `.automatic`, which assumes exclusive control
    ///   of the app's shared audio session. Pass `.managedByCaller` when the app manages the session.
    public convenience init(audioSessionPolicy: AudioSessionPolicy = .automatic) {
        let audioSession: any RecordingAudioSession
        switch audioSessionPolicy {
        case .automatic:
            audioSession = AutomaticRecordingAudioSession()
        case .managedByCaller:
            audioSession = CallerManagedAudioSession()
        }
        self.init(
            recorder: AudioRecorder<Access.Capture.Audio>(audioSession: audioSession),
            recognition: SpeechRecognitionSession<Access.SpeechRecognizer>()
        )
    }
#else
    public convenience init() {
        self.init(
            recorder: AudioRecorder<Access.Capture.Audio>(),
            recognition: SpeechRecognitionSession<Access.SpeechRecognizer>()
        )
    }
#endif

    /// Requests microphone and speech permissions, then starts recording.
    public func startRecording() async throws {
        guard state == .idle else { throw StateError.invalidStart(state: state) }
        state = .requestingPermissions

        let id = UUID()
        recordingID = id
        do {
            try Task.checkCancellation()
            try await recorder.start {
                try await recognition.requestPermission()
                try Task.checkCancellation()
                let input = try recognition.start { [weak self] result in
                    Task { @MainActor in
                        self?.completeRecording(id: id, result: result)
                    }
                }
                audioInput = input
                return { buffer in input.append(buffer) }
            }
            state = .recording
            if let result = pendingResult {
                pendingResult = nil
                completeRecording(id: id, result: result)
            }
        } catch {
            if audioInput != nil {
                recognition.cancel()
            }
            clearRecording()
            pendingResult = nil
            state = .idle
            throw error
        }
    }

    /// Stops capturing audio and returns the final transcription.
    /// If recognition ended on its own, returns or throws its saved outcome.
    public func stopRecording() async throws -> String {
        if state == .resultReady, let result = pendingResult {
            pendingResult = nil
            state = .idle
            return try result.get()
        }

        guard state == .recording, let id = recordingID, let audioInput else {
            throw StateError.invalidStop(state: state)
        }

        state = .finishing
        do {
            try recorder.stop()
        } catch {
            recognition.cancel()
            clearRecording()
            state = .idle
            throw error
        }

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                stopContinuation = continuation
                audioInput.endAudio()
            }
        } onCancel: {
            Task { @MainActor in
                guard self.recordingID == id, self.stopContinuation != nil else { return }
                self.recognition.cancel()
                self.completeRecording(id: id, result: .failure(CancellationError()))
            }
        }
    }

    private func completeRecording(id: UUID, result: Result<String, any Error>) {
        guard recordingID == id else { return }
        if state == .requestingPermissions {
            if pendingResult == nil { pendingResult = result }
            return
        }
        var outcome = result
        if state == .recording {
            do {
                try recorder.stop()
            } catch {
                if case .success = result {
                    outcome = .failure(error)
                }
            }
        }

        clearRecording()
        if let continuation = stopContinuation {
            stopContinuation = nil
            state = .idle
            continuation.resume(with: outcome)
        } else {
            pendingResult = outcome
            state = .resultReady
        }
    }

    private func clearRecording() {
        recordingID = nil
        audioInput = nil
    }
}

#endif

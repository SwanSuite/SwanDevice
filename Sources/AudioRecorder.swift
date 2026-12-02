//
//  AudioRecorder.swift
//  SwanKit
//
//  Created by Stanislav Pletnev on 2026-07-16.
//  Copyright © 2026 Anobisoft. Licensed under the MIT License.
//

#if os(iOS) || os(macOS)

import AVFoundation

public enum AudioRecordingError: Error, Equatable, Sendable {
    case microphoneAccessDenied(status: AVAuthorizationStatus)
    case audioInputUnavailable
#if os(iOS)
    case audioSessionInUse
#endif
}

typealias AudioBufferReceiver = @Sendable (AVAudioPCMBuffer) -> Void

@MainActor
protocol AudioRecording {
    func start(prepareAudioReceiver: @MainActor () async throws -> AudioBufferReceiver) async throws
    func stop() throws
}

@MainActor
final class AudioRecorder<Permission: AccessProvider>: AudioRecording where Permission.AuthorizationStatus == Bool {
    private let audioEngine = AVAudioEngine()

#if os(iOS)
    private let audioSession: any RecordingAudioSession

    init(audioSession: any RecordingAudioSession) {
        self.audioSession = audioSession
    }
#endif

    func start(prepareAudioReceiver: @MainActor () async throws -> AudioBufferReceiver) async throws {
        let granted = await Permission.requestAccess()
        try Task.checkCancellation()
        guard granted else {
            let status = AVCaptureDevice.authorizationStatus(for: .audio)
            Permission.openSettings()
            throw AudioRecordingError.microphoneAccessDenied(status: status)
        }

        let receivingAudio = try await prepareAudioReceiver()
        try Task.checkCancellation()
#if os(iOS)
        try audioSession.activate()
#endif
        do {
            let node = audioEngine.inputNode
            let format = node.outputFormat(forBus: 0)
            guard format.channelCount > 0, format.sampleRate > 0 else {
                throw AudioRecordingError.audioInputUnavailable
            }

            node.installTap(onBus: 0, bufferSize: 1024, format: nil) { @Sendable buffer, _ in
                receivingAudio(buffer)
            }
            audioEngine.prepare()
            do {
                try audioEngine.start()
            } catch {
                stopCapture()
                throw error
            }
        } catch {
#if os(iOS)
            try? audioSession.release()
#endif
            throw error
        }
    }

    func stop() throws {
        stopCapture()
#if os(iOS)
        try audioSession.release()
#endif
    }

    private func stopCapture() {
        audioEngine.inputNode.removeTap(onBus: 0)
        audioEngine.stop()
    }
}

#if os(iOS)
@MainActor
protocol RecordingAudioSession {
    func activate() throws
    func release() throws
}

struct CallerManagedAudioSession: RecordingAudioSession {
    func activate() throws {}
    func release() throws {}
}

@MainActor
final class AutomaticRecordingAudioSession: RecordingAudioSession {
    private struct AudioSessionConfiguration {
        let category: AVAudioSession.Category
        let mode: AVAudioSession.Mode
        let options: AVAudioSession.CategoryOptions
    }

    private static weak var owner: AutomaticRecordingAudioSession?
    private var previousAudioSessionConfiguration: AudioSessionConfiguration?

    func activate() throws {
        guard Self.owner == nil else { throw AudioRecordingError.audioSessionInUse }

        let session = AVAudioSession.sharedInstance()
        let previous = AudioSessionConfiguration(
            category: session.category,
            mode: session.mode,
            options: session.categoryOptions
        )
        try session.setCategory(.record, mode: .measurement)
        do {
            try session.setActive(true)
        } catch {
            try? session.setCategory(previous.category, mode: previous.mode, options: previous.options)
            throw error
        }

        previousAudioSessionConfiguration = previous
        Self.owner = self
    }

    func release() throws {
        guard let previous = previousAudioSessionConfiguration else { return }
        defer {
            previousAudioSessionConfiguration = nil
            Self.owner = nil
        }

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            try? session.setCategory(previous.category, mode: previous.mode, options: previous.options)
            throw error
        }
        try session.setCategory(previous.category, mode: previous.mode, options: previous.options)
    }
}
#endif

#endif

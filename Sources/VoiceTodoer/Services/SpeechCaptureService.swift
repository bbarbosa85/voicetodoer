@preconcurrency import AVFoundation
import Foundation
import Observation
@preconcurrency import Speech

/// Captura áudio do microfone e transcreve 100% localmente usando Speech framework.
@MainActor
@Observable
final class SpeechCaptureService {
    static let maxDurationSeconds: Int = 60

    var transcript: String = ""
    var isRecording: Bool = false
    var elapsedSeconds: Int = 0
    var errorMessage: String?

    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var durationTimer: Timer?
    private var committedText: String = ""
    private var currentSegmentText: String = ""

    func startRecording(localeIdentifier: String = "pt-BR") async {
        guard !isRecording else { return }
        errorMessage = nil
        transcript = ""
        committedText = ""
        currentSegmentText = ""
        elapsedSeconds = 0

        let authorized = await Self.requestPermissions()
        guard authorized else {
            errorMessage = "Microphone or speech recognition permission denied."
            return
        }

        let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: localeIdentifier))
        guard let speechRecognizer, speechRecognizer.isAvailable else {
            errorMessage = "Speech recognition is unavailable for \(localeIdentifier)."
            return
        }

        guard speechRecognizer.supportsOnDeviceRecognition else {
            errorMessage = "Offline dictation for \(localeIdentifier) is not downloaded. Check Settings > Dictation."
            return
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = true
        self.recognitionRequest = request

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            errorMessage = "No microphone available."
            return
        }

        Self.installAudioTap(on: inputNode, format: format, request: request)

        do {
            audioEngine.prepare()
            try audioEngine.start()
            isRecording = true
            startDurationTimer()
        } catch {
            errorMessage = "Failed to start audio: \(error.localizedDescription)"
            stopRecording()
            return
        }

        recognitionTask = Self.startRecognitionTask(
            recognizer: speechRecognizer,
            request: request
        ) { [weak self] text, isFinal, errText in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if let text {
                    self.handleTranscriptUpdate(text, isFinal: isFinal)
                }
                if let errText, self.isRecording {
                    if errText.localizedCaseInsensitiveContains("assets") {
                        self.errorMessage = "Offline speech model not found. Enable Dictation in System Settings > Keyboard > Dictation."
                    } else {
                        self.errorMessage = errText
                    }
                }
            }
        }
    }

    private func handleTranscriptUpdate(_ newText: String, isFinal: Bool) {
        let trimmedNew = newText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedNew.isEmpty else { return }

        // Se o reconhecedor reiniciou após uma pausa, preserva o segmento anterior
        if !currentSegmentText.isEmpty && trimmedNew.count + 3 < currentSegmentText.count {
            committedText = [committedText, currentSegmentText]
                .filter { !$0.isEmpty }
                .joined(separator: " ")
        }

        if isFinal {
            committedText = [committedText, trimmedNew]
                .filter { !$0.isEmpty }
                .joined(separator: " ")
            currentSegmentText = ""
        } else {
            currentSegmentText = trimmedNew
        }

        transcript = [committedText, currentSegmentText]
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    func stopRecording() {
        durationTimer?.invalidate()
        durationTimer = nil
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionRequest = nil
        recognitionTask = nil
        isRecording = false
    }

    private func startDurationTimer() {
        durationTimer?.invalidate()
        durationTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isRecording else { return }
                self.elapsedSeconds += 1
                if self.elapsedSeconds >= Self.maxDurationSeconds {
                    self.stopRecording()
                }
            }
        }
    }

    // MARK: - Nonisolated Helpers (evitam crash de isolamento Swift 6 em threads de áudio/TCC)

    nonisolated private static func installAudioTap(
        on inputNode: AVAudioInputNode,
        format: AVAudioFormat,
        request: SFSpeechAudioBufferRecognitionRequest
    ) {
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
    }

    nonisolated private static func startRecognitionTask(
        recognizer: SFSpeechRecognizer,
        request: SFSpeechAudioBufferRecognitionRequest,
        onUpdate: @escaping @Sendable (String?, Bool, String?) -> Void
    ) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, error in
            let text = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            let errText = error?.localizedDescription
            onUpdate(text, isFinal, errText)
        }
    }

    nonisolated private static func requestPermissions() async -> Bool {
        let speechStatus = SFSpeechRecognizer.authorizationStatus()
        let speechOK: Bool
        if speechStatus == .authorized {
            speechOK = true
        } else {
            speechOK = await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { status in
                    continuation.resume(returning: status == .authorized)
                }
            }
        }
        guard speechOK else { return false }

        let audioStatus = AVCaptureDevice.authorizationStatus(for: .audio)
        if audioStatus == .authorized {
            return true
        }
        return await withCheckedContinuation { continuation in
            AVCaptureDevice.requestAccess(for: .audio) { granted in
                continuation.resume(returning: granted)
            }
        }
    }
}

import Foundation
import AVFoundation
import MediaPlayer

enum SleepTimerOption: Equatable, Identifiable {
    case off
    case minutes(Int)
    case endOfChapter

    var id: String {
        switch self {
        case .off: return "off"
        case .minutes(let m): return "min_\(m)"
        case .endOfChapter: return "chapter"
        }
    }

    var displayName: String {
        switch self {
        case .off: return "关闭"
        case .minutes(let m): return "\(m) 分钟"
        case .endOfChapter: return "播完本章"
        }
    }
}

@MainActor
final class SpeechManager: NSObject, ObservableObject {
    @Published var isSpeaking: Bool = false
    @Published var isPaused: Bool = false
    @Published var currentParagraphIndex: Int = 0
    @Published var currentSentencePreview: String = ""
    @Published var sleepTimerOption: SleepTimerOption = .off
    @Published var sleepTimerRemainingSeconds: Int? = nil

    var onRequestNextChapter: (() -> Void)?
    var onRequestPreviousChapter: (() -> Void)?

    private let synthesizer = AVSpeechSynthesizer()
    private var paragraphs: [String] = []
    private var currentBookTitle: String = ""
    private var currentChapterTitle: String = ""
    private var currentRate: Float = AVSpeechUtteranceDefaultSpeechRate
    private var currentVoiceIdentifier: String = ""
    private var sleepTimerTask: Task<Void, Never>?
    private var remoteCommandsConfigured = false
    private var stopToken: UUID = UUID()

    override init() {
        super.init()
        synthesizer.delegate = self
        configureInterruptionObserver()
    }

    func availableChineseVoices() -> [AVSpeechSynthesisVoice] {
        let voices = AVSpeechSynthesisVoice.speechVoices().filter {
            $0.language.hasPrefix("zh")
        }
        return voices.sorted { lhs, rhs in
            if lhs.quality != rhs.quality {
                return lhs.quality.rawValue > rhs.quality.rawValue
            }
            if lhs.language != rhs.language {
                return lhs.language == "zh-CN"
            }
            return lhs.name < rhs.name
        }
    }

    func resolvedVoice(preferredIdentifier: String) -> AVSpeechSynthesisVoice? {
        if !preferredIdentifier.isEmpty,
           let selected = AVSpeechSynthesisVoice(identifier: preferredIdentifier) {
            return selected
        }
        let cnVoices = availableChineseVoices().filter { $0.language == "zh-CN" }
        return cnVoices.first ?? availableChineseVoices().first ?? AVSpeechSynthesisVoice(language: "zh-CN")
    }

    func startReading(
        bookTitle: String,
        chapterTitle: String,
        body: String,
        startParagraphIndex: Int = 0,
        rate: Float,
        voiceIdentifier: String
    ) {
        let speakable = PagePaginator.formatParagraphs(from: body)
        guard !speakable.isEmpty else { return }

        stopToken = UUID()
        if synthesizer.isSpeaking || synthesizer.isPaused {
            synthesizer.stopSpeaking(at: .immediate)
        }

        self.currentBookTitle = bookTitle
        self.currentChapterTitle = chapterTitle
        self.paragraphs = [chapterTitle] + speakable
        self.currentRate = rate
        self.currentVoiceIdentifier = voiceIdentifier
        self.currentParagraphIndex = min(max(0, startParagraphIndex), self.paragraphs.count - 1)

        activateAudioSession()
        configureRemoteCommandsIfNeeded()
        updateNowPlayingInfo()

        isSpeaking = true
        isPaused = false
        speakCurrentParagraph()
    }

    func updateRateAndVoice(rate: Float, voiceIdentifier: String) {
        currentRate = rate
        currentVoiceIdentifier = voiceIdentifier
        if isSpeaking && !isPaused {
            stopToken = UUID()
            synthesizer.stopSpeaking(at: .immediate)
            speakCurrentParagraph()
        }
    }

    func togglePlayPause() {
        guard isSpeaking else { return }
        if isPaused {
            resume()
        } else {
            pause()
        }
    }

    func pause() {
        guard isSpeaking, !isPaused else { return }
        synthesizer.pauseSpeaking(at: .word)
        isPaused = true
        updateNowPlayingInfo()
    }

    func resume() {
        guard isSpeaking, isPaused else { return }
        activateAudioSession()
        synthesizer.continueSpeaking()
        isPaused = false
        updateNowPlayingInfo()
    }

    func stop() {
        stopToken = UUID()
        synthesizer.stopSpeaking(at: .immediate)
        isSpeaking = false
        isPaused = false
        currentSentencePreview = ""
        cancelSleepTimer()
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    func setSleepTimer(_ option: SleepTimerOption) {
        cancelSleepTimer()
        sleepTimerOption = option

        switch option {
        case .off, .endOfChapter:
            sleepTimerRemainingSeconds = nil
        case .minutes(let minutes):
            let totalSeconds = minutes * 60
            sleepTimerRemainingSeconds = totalSeconds
            sleepTimerTask = Task { [weak self] in
                var remaining = totalSeconds
                while remaining > 0 && !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    guard !Task.isCancelled else { return }
                    remaining -= 1
                    await MainActor.run {
                        self?.sleepTimerRemainingSeconds = remaining
                    }
                }
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    self?.stop()
                }
            }
        }
    }

    private func cancelSleepTimer() {
        sleepTimerTask?.cancel()
        sleepTimerTask = nil
        sleepTimerRemainingSeconds = nil
    }

    private func speakCurrentParagraph() {
        guard isSpeaking, paragraphs.indices.contains(currentParagraphIndex) else {
            handleChapterFinished()
            return
        }

        let text = paragraphs[currentParagraphIndex]
        currentSentencePreview = text

        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = currentRate
        utterance.pitchMultiplier = 1.0
        utterance.postUtteranceDelay = 0.22
        utterance.voice = resolvedVoice(preferredIdentifier: currentVoiceIdentifier)

        synthesizer.speak(utterance)
    }

    private func handleChapterFinished() {
        if sleepTimerOption == .endOfChapter {
            stop()
            return
        }
        onRequestNextChapter?()
    }

    private func activateAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .spokenAudio)
            try session.setActive(true)
        } catch {
            print("Failed to activate audio session: \(error)")
        }
    }

    private func configureInterruptionObserver() {
        NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let info = notification.userInfo,
                  let typeValue = info[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: typeValue) else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                if type == .began && self.isSpeaking && !self.isPaused {
                    self.pause()
                }
            }
        }
    }

    private func configureRemoteCommandsIfNeeded() {
        guard !remoteCommandsConfigured else { return }
        remoteCommandsConfigured = true

        let center = MPRemoteCommandCenter.shared()
        center.playCommand.isEnabled = true
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.resume() }
            return .success
        }
        center.pauseCommand.isEnabled = true
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        center.togglePlayPauseCommand.isEnabled = true
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.togglePlayPause() }
            return .success
        }
        center.nextTrackCommand.isEnabled = true
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.onRequestNextChapter?() }
            return .success
        }
        center.previousTrackCommand.isEnabled = true
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.onRequestPreviousChapter?() }
            return .success
        }
    }

    private func updateNowPlayingInfo() {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: currentChapterTitle,
            MPMediaItemPropertyArtist: currentBookTitle,
            MPNowPlayingInfoPropertyPlaybackRate: isPaused ? 0.0 : 1.0
        ]
        if !paragraphs.isEmpty {
            info[MPMediaItemPropertyPlaybackDuration] = Double(paragraphs.count)
            info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = Double(currentParagraphIndex)
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}

extension SpeechManager: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            guard let self, self.isSpeaking, !self.isPaused else { return }
            let nextIndex = self.currentParagraphIndex + 1
            if nextIndex < self.paragraphs.count {
                self.currentParagraphIndex = nextIndex
                self.updateNowPlayingInfo()
                self.speakCurrentParagraph()
            } else {
                self.handleChapterFinished()
            }
        }
    }
}

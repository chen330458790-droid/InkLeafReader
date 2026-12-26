import SwiftUI
import AVFoundation

struct TTSControlSheet: View {
    @EnvironmentObject private var speech: SpeechManager
    @EnvironmentObject private var settings: ReaderSettings
    @Environment(\.dismiss) private var dismiss

    let chapterTitle: String
    let onStart: () -> Void
    let onPreviousChapter: () -> Void
    let onNextChapter: () -> Void

    @State private var voices: [AVSpeechSynthesisVoice] = []
    @State private var speedMultiplier: Double = 1.0

    private let timerOptions: [SleepTimerOption] = [
        .off,
        .minutes(15),
        .minutes(30),
        .minutes(60),
        .endOfChapter
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Status & preview
                    VStack(spacing: 8) {
                        Text(chapterTitle)
                            .font(.headline)
                            .lineLimit(1)

                        Text(
                            speech.currentSentencePreview.isEmpty
                            ? "点击下方播放按钮，支持锁屏与后台继续听书"
                            : speech.currentSentencePreview
                        )
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .padding(.horizontal, 12)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                    // Playback controls
                    HStack(spacing: 34) {
                        Button {
                            onPreviousChapter()
                        } label: {
                            Image(systemName: "backward.end.fill")
                                .font(.title2)
                        }

                        Button {
                            if speech.isSpeaking {
                                speech.togglePlayPause()
                            } else {
                                onStart()
                            }
                        } label: {
                            Image(systemName: speech.isSpeaking && !speech.isPaused ? "pause.circle.fill" : "play.circle.fill")
                                .font(.system(size: 56))
                                .foregroundColor(.accentColor)
                        }

                        Button {
                            onNextChapter()
                        } label: {
                            Image(systemName: "forward.end.fill")
                                .font(.title2)
                        }
                    }
                    .foregroundColor(.primary)

                    // Rate slider
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("朗读语速")
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Text(String(format: "%.2fx", speedMultiplier))
                                .font(.subheadline.monospacedDigit())
                                .foregroundColor(.accentColor)
                        }
                        Slider(value: $speedMultiplier, in: 0.5...2.0, step: 0.05)
                            .onChange(of: speedMultiplier) { newValue in
                                settings.setTTSDisplayMultiplier(newValue)
                                speech.updateRateAndVoice(
                                    rate: settings.ttsRate,
                                    voiceIdentifier: settings.ttsVoiceIdentifier
                                )
                            }
                    }

                    // Voice picker
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("朗读音色")
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Menu {
                                Button("自动选择最佳中文音色") {
                                    settings.ttsVoiceIdentifier = ""
                                    speech.updateRateAndVoice(rate: settings.ttsRate, voiceIdentifier: "")
                                }
                                ForEach(voices, id: \.identifier) { voice in
                                    Button {
                                        settings.ttsVoiceIdentifier = voice.identifier
                                        speech.updateRateAndVoice(
                                            rate: settings.ttsRate,
                                            voiceIdentifier: voice.identifier
                                        )
                                    } label: {
                                        Text("\(voice.name) (\(voice.language))")
                                    }
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Text(currentVoiceDisplayName)
                                        .lineLimit(1)
                                    Image(systemName: "chevron.up.chevron.down")
                                        .font(.caption2)
                                }
                                .font(.subheadline)
                            }
                        }
                        Text("提示：可在 iPhone「设置 → 辅助功能 → 朗读内容 → 声音」下载增强版中文语音，听感更自然。")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }

                    // Sleep timer pills
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("定时停止")
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            if let remaining = speech.sleepTimerRemainingSeconds {
                                Text(formatRemaining(remaining))
                                    .font(.caption.monospacedDigit())
                                    .foregroundColor(.accentColor)
                            }
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(timerOptions) { option in
                                    let isSelected = (speech.sleepTimerOption == option)
                                    Button {
                                        speech.setSleepTimer(option)
                                    } label: {
                                        Text(option.displayName)
                                            .font(.caption.weight(.medium))
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            .background(
                                                isSelected ? Color.accentColor : Color.secondary.opacity(0.12),
                                                in: Capsule()
                                            )
                                            .foregroundColor(isSelected ? .white : .primary)
                                    }
                                }
                            }
                        }
                    }

                    if speech.isSpeaking {
                        Button(role: .destructive) {
                            speech.stop()
                        } label: {
                            Label("停止朗读", systemImage: "stop.fill")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .padding(20)
            }
            .navigationTitle("离线听书")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
            .onAppear {
                voices = speech.availableChineseVoices()
                speedMultiplier = settings.ttsDisplayMultiplier
            }
        }
    }

    private var currentVoiceDisplayName: String {
        if settings.ttsVoiceIdentifier.isEmpty {
            return "自动最佳"
        }
        return voices.first { $0.identifier == settings.ttsVoiceIdentifier }?.name ?? "自动最佳"
    }

    private func formatRemaining(_ seconds: Int) -> String {
        let m = seconds / 60
        let s = seconds % 60
        return String(format: "剩余 %02d:%02d", m, s)
    }
}

import SwiftUI
import UIKit

struct ReaderSettingsSheet: View {
    @EnvironmentObject private var settings: ReaderSettings
    @Environment(\.dismiss) private var dismiss
    let onOpenResplit: () -> Void

    @State private var screenBrightness: Double = Double(UIScreen.main.brightness)

    var body: some View {
        NavigationStack {
            Form {
                Section("阅读主题") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 10)], spacing: 10) {
                        ForEach(ReaderTheme.allCases) { theme in
                            Button {
                                settings.theme = theme
                            } label: {
                                VStack(spacing: 6) {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(theme.backgroundColor)
                                        .frame(height: 44)
                                        .overlay {
                                            Text("Aa")
                                                .font(.headline)
                                                .foregroundColor(theme.textColor)
                                        }
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                .stroke(
                                                    settings.theme == theme ? Color.accentColor : Color.secondary.opacity(0.25),
                                                    lineWidth: settings.theme == theme ? 2.5 : 1
                                                )
                                        }
                                    Text(theme.displayName)
                                        .font(.caption2)
                                        .foregroundColor(settings.theme == theme ? .accentColor : .primary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("翻页与排版") {
                    Picker("翻页方式", selection: $settings.readingMode) {
                        ForEach(ReadingMode.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    HStack {
                        Text("字号")
                        Spacer()
                        Button {
                            settings.fontSize -= 1
                        } label: {
                            Image(systemName: "minus.circle")
                                .font(.title3)
                        }
                        .buttonStyle(.plain)

                        Text("\(Int(settings.fontSize))")
                            .font(.body.monospacedDigit().weight(.medium))
                            .frame(minWidth: 32)

                        Button {
                            settings.fontSize += 1
                        } label: {
                            Image(systemName: "plus.circle")
                                .font(.title3)
                        }
                        .buttonStyle(.plain)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("行间距")
                            Spacer()
                            Text("\(Int(settings.lineSpacing)) pt")
                                .font(.caption.monospacedDigit())
                                .foregroundColor(.secondary)
                        }
                        Slider(value: $settings.lineSpacing, in: 4...22, step: 1)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("左右边距")
                            Spacer()
                            Text("\(Int(settings.horizontalPadding)) pt")
                                .font(.caption.monospacedDigit())
                                .foregroundColor(.secondary)
                        }
                        Slider(value: $settings.horizontalPadding, in: 12...36, step: 2)
                    }

                    Picker("字体", selection: $settings.fontChoice) {
                        ForEach(ReaderFontChoice.allCases) { choice in
                            Text(choice.displayName).tag(choice)
                        }
                    }
                }

                Section("屏幕与分章") {
                    HStack(spacing: 12) {
                        Image(systemName: "sun.min")
                            .foregroundColor(.secondary)
                        Slider(value: $screenBrightness, in: 0.05...1.0)
                            .onChange(of: screenBrightness) { newValue in
                                UIScreen.main.brightness = CGFloat(newValue)
                            }
                        Image(systemName: "sun.max.fill")
                            .foregroundColor(.secondary)
                    }

                    Toggle("阅读时保持屏幕常亮", isOn: $settings.keepScreenAwake)

                    Button {
                        onOpenResplit()
                    } label: {
                        Label("重新分章设置", systemImage: "list.bullet.indent")
                    }
                }
            }
            .navigationTitle("阅读设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}

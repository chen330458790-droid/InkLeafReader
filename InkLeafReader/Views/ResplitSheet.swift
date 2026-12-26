import SwiftUI

struct ResplitSheet: View {
    let bookID: UUID

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var library: LibraryStore

    @State private var selectedPreset: SplitRulePreset = .standard
    @State private var customRegex: String = ""
    @State private var previewChapters: [Chapter] = []
    @State private var isPreviewing: Bool = false
    @State private var isApplying: Bool = false
    @State private var hasLoaded: Bool = false

    private var book: Book? {
        library.book(with: bookID)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("分章规则") {
                    Picker("预设模式", selection: $selectedPreset) {
                        ForEach(SplitRulePreset.allCases) { preset in
                            Text(preset.displayName).tag(preset)
                        }
                    }

                    Text(selectedPreset.descriptionText)
                        .font(.caption)
                        .foregroundColor(.secondary)

                    if selectedPreset == .custom {
                        TextField("例如：^第[0-9]+节", text: $customRegex)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(.footnote.monospaced())
                    }

                    Button {
                        runPreview()
                    } label: {
                        HStack {
                            Text("预览分章结果")
                            Spacer()
                            if isPreviewing {
                                ProgressView()
                            }
                        }
                    }
                }

                Section("预览（共识别 \(previewChapters.count) 章）") {
                    if previewChapters.isEmpty {
                        Text("点击“预览分章结果”查看前 15 章标题")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(previewChapters.prefix(15)) { chapter in
                            HStack {
                                Text(chapter.title)
                                    .font(.subheadline)
                                    .lineLimit(1)
                                Spacer()
                                Text("\(chapter.charCount) 字")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundColor(.secondary)
                            }
                        }
                        if previewChapters.count > 15 {
                            Text("… 以及其余 \(previewChapters.count - 15) 章")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("重新分章")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("应用") {
                        applyResplit()
                    }
                    .fontWeight(.semibold)
                    .disabled(isApplying)
                }
            }
            .onAppear {
                guard !hasLoaded, let book else { return }
                hasLoaded = true
                selectedPreset = book.splitPreset
                customRegex = book.customRegex
                runPreview()
            }
            .onChange(of: selectedPreset) { _ in
                if selectedPreset != .custom {
                    runPreview()
                }
            }
        }
    }

    private func runPreview() {
        isPreviewing = true
        Task {
            previewChapters = await library.previewSplit(
                bookID: bookID,
                preset: selectedPreset,
                customRegex: customRegex
            )
            isPreviewing = false
        }
    }

    private func applyResplit() {
        isApplying = true
        Task {
            await library.resplitBook(
                bookID: bookID,
                preset: selectedPreset,
                customRegex: customRegex
            )
            isApplying = false
            dismiss()
        }
    }
}

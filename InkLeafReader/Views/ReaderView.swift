import SwiftUI
import UIKit

struct ReaderView: View {
    let bookID: UUID

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var settings: ReaderSettings
    @EnvironmentObject private var speech: SpeechManager

    @State private var currentChapterIndex: Int = 0
    @State private var currentPageIndex: Int = 0
    @State private var chapterHeading: String = ""
    @State private var chapterBody: String = ""
    @State private var showHUD: Bool = false
    @State private var pendingGoToLastPage: Bool = false
    @State private var hasLoadedInitial: Bool = false

    @State private var showTOCSheet: Bool = false
    @State private var showSearchSheet: Bool = false
    @State private var showSettingsSheet: Bool = false
    @State private var showTTSSheet: Bool = false
    @State private var showResplitSheet: Bool = false

    private var book: Book? {
        library.book(with: bookID)
    }

    private var totalChapters: Int {
        book?.chapters.count ?? 1
    }

    private var isCurrentPageBookmarked: Bool {
        library.isBookmarked(bookID: bookID, chapterIndex: currentChapterIndex, pageIndex: currentPageIndex)
    }

    var body: some View {
        ZStack {
            settings.theme.backgroundColor
                .ignoresSafeArea()

            if let book {
                Group {
                    switch settings.readingMode {
                    case .horizontalPage:
                        PagedReaderView(
                            chapterIndex: currentChapterIndex,
                            chapterTitle: chapterHeading,
                            chapterBody: chapterBody,
                            pageIndex: $currentPageIndex,
                            goToLastPageTrigger: $pendingGoToLastPage,
                            onToggleHUD: {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    showHUD.toggle()
                                }
                            },
                            onRequestPreviousChapter: {
                                goToPreviousChapter(endAtLastPage: true)
                            },
                            onRequestNextChapter: {
                                goToNextChapter(startSpeakingIfActive: false)
                            }
                        )
                    case .verticalScroll:
                        VerticalReaderView(
                            chapterTitle: chapterHeading,
                            chapterBody: chapterBody,
                            highlightedParagraphIndex: speech.isSpeaking ? speech.currentParagraphIndex : nil,
                            hasPreviousChapter: currentChapterIndex > 0,
                            hasNextChapter: currentChapterIndex < book.chapters.count - 1,
                            onToggleHUD: {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    showHUD.toggle()
                                }
                            },
                            onPreviousChapter: {
                                goToPreviousChapter(endAtLastPage: false)
                            },
                            onNextChapter: {
                                goToNextChapter(startSpeakingIfActive: false)
                            }
                        )
                    }
                }
                .ignoresSafeArea(edges: .bottom)

                // Floating mini TTS control pill when speaking and HUD is hidden
                if speech.isSpeaking && !showHUD {
                    VStack {
                        Spacer()
                        ttsMiniBar
                            .padding(.horizontal, 16)
                            .padding(.bottom, 28)
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                // Top & Bottom Reader HUD
                if showHUD {
                    VStack(spacing: 0) {
                        topHUDBar(for: book)
                        Spacer()
                        bottomHUDBar(for: book)
                    }
                    .transition(.opacity)
                }
            } else {
                VStack(spacing: 12) {
                    Text("书籍不存在或已被删除")
                        .foregroundColor(settings.theme.textColor)
                    Button("返回书架") { dismiss() }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
        .preferredColorScheme(settings.theme.colorScheme)
        .statusBarHidden(!showHUD)
        .onAppear {
            guard !hasLoadedInitial else { return }
            hasLoadedInitial = true
            UIApplication.shared.isIdleTimerDisabled = settings.keepScreenAwake
            if let initialBook = book {
                currentChapterIndex = min(max(0, initialBook.currentChapterIndex), max(0, initialBook.chapters.count - 1))
                currentPageIndex = max(0, initialBook.currentPageIndex)
                loadChapter(index: currentChapterIndex, resetPage: false)
            }
            bindSpeechCallbacks()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            saveCurrentProgress()
        }
        .onChange(of: settings.keepScreenAwake) { awake in
            UIApplication.shared.isIdleTimerDisabled = awake
        }
        .onChange(of: currentPageIndex) { _ in
            saveCurrentProgress()
        }
        .sheet(isPresented: $showTOCSheet) {
            if let book {
                TOCAndBookmarksSheet(
                    book: book,
                    currentChapterIndex: currentChapterIndex,
                    onSelectChapter: { targetIndex in
                        jumpToChapter(index: targetIndex, pageIndex: 0)
                    },
                    onSelectBookmark: { bookmark in
                        jumpToChapter(index: bookmark.chapterIndex, pageIndex: bookmark.pageIndex)
                    },
                    onDeleteBookmark: { bookmarkID in
                        library.deleteBookmark(bookID: bookID, bookmarkID: bookmarkID)
                    }
                )
            }
        }
        .sheet(isPresented: $showSearchSheet) {
            if let book {
                SearchInBookSheet(book: book) { targetChapterIndex in
                    jumpToChapter(index: targetChapterIndex, pageIndex: 0)
                }
                .environmentObject(library)
            }
        }
        .sheet(isPresented: $showSettingsSheet) {
            ReaderSettingsSheet(onOpenResplit: {
                showSettingsSheet = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    showResplitSheet = true
                }
            })
            .environmentObject(settings)
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showTTSSheet) {
            TTSControlSheet(
                chapterTitle: chapterHeading,
                onStart: { startSpeakingCurrentChapter() },
                onPreviousChapter: { goToPreviousChapter(endAtLastPage: false, restartSpeech: true) },
                onNextChapter: { goToNextChapter(startSpeakingIfActive: true) }
            )
            .environmentObject(speech)
            .environmentObject(settings)
            .presentationDetents([.medium])
        }
        .sheet(isPresented: $showResplitSheet) {
            ResplitSheet(bookID: bookID)
                .environmentObject(library)
                .onDisappear {
                    if let updated = book {
                        let clamped = min(max(0, updated.currentChapterIndex), max(0, updated.chapters.count - 1))
                        currentChapterIndex = clamped
                        loadChapter(index: clamped, resetPage: true)
                    }
                }
        }
    }

    private func topHUDBar(for book: Book) -> some View {
        HStack(spacing: 14) {
            Button {
                saveCurrentProgress()
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.title3.weight(.medium))
                    .padding(6)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(book.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(chapterHeading)
                    .font(.caption2)
                    .foregroundColor(settings.theme.secondaryTextColor)
                    .lineLimit(1)
            }

            Spacer()

            Button {
                showSearchSheet = true
            } label: {
                Image(systemName: "magnifyingglass")
                    .font(.body.weight(.medium))
                    .padding(6)
            }

            Button {
                let excerpt = String(chapterBody.prefix(80))
                library.toggleBookmark(
                    bookID: bookID,
                    chapterIndex: currentChapterIndex,
                    pageIndex: currentPageIndex,
                    excerpt: excerpt
                )
            } label: {
                Image(systemName: isCurrentPageBookmarked ? "bookmark.fill" : "bookmark")
                    .font(.body.weight(.medium))
                    .foregroundColor(isCurrentPageBookmarked ? .accentColor : settings.theme.textColor)
                    .padding(6)
            }
        }
        .foregroundColor(settings.theme.textColor)
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .padding(.bottom, 10)
        .background(settings.theme.panelBackgroundColor.opacity(0.96))
        .overlay(alignment: .bottom) {
            Divider().overlay(settings.theme.dividerColor)
        }
    }

    private func bottomHUDBar(for book: Book) -> some View {
        VStack(spacing: 14) {
            // Chapter navigation slider
            HStack(spacing: 12) {
                Button("上一章") {
                    goToPreviousChapter(endAtLastPage: false)
                }
                .font(.footnote.weight(.medium))
                .disabled(currentChapterIndex <= 0)

                if book.chapters.count > 1 {
                    Slider(
                        value: Binding(
                            get: { Double(currentChapterIndex) },
                            set: { newValue in
                                let target = Int(newValue.rounded())
                                if target != currentChapterIndex {
                                    jumpToChapter(index: target, pageIndex: 0)
                                }
                            }
                        ),
                        in: 0...Double(book.chapters.count - 1),
                        step: 1
                    )
                    .tint(.accentColor)
                } else {
                    Spacer()
                    Text("单章全文")
                        .font(.caption)
                        .foregroundColor(settings.theme.secondaryTextColor)
                    Spacer()
                }

                Button("下一章") {
                    goToNextChapter(startSpeakingIfActive: false)
                }
                .font(.footnote.weight(.medium))
                .disabled(currentChapterIndex >= book.chapters.count - 1)
            }
            .foregroundColor(settings.theme.textColor)

            // Bottom action buttons
            HStack {
                hudActionButton(title: "目录", icon: "list.bullet") {
                    showTOCSheet = true
                }

                Spacer()

                hudActionButton(
                    title: settings.theme.isDark ? "日间" : "夜间",
                    icon: settings.theme.isDark ? "sun.max.fill" : "moon.fill"
                ) {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        settings.toggleNightMode()
                    }
                }

                Spacer()

                hudActionButton(
                    title: speech.isSpeaking ? "听书中" : "听书",
                    icon: speech.isSpeaking ? "waveform" : "headphones"
                ) {
                    if !speech.isSpeaking {
                        startSpeakingCurrentChapter()
                    }
                    showTTSSheet = true
                }

                Spacer()

                hudActionButton(title: "设置", icon: "textformat.size") {
                    showSettingsSheet = true
                }
            }
            .padding(.horizontal, 12)
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 26)
        .background(settings.theme.panelBackgroundColor.opacity(0.96))
        .overlay(alignment: .top) {
            Divider().overlay(settings.theme.dividerColor)
        }
    }

    private func hudActionButton(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 18))
                Text(title)
                    .font(.caption2)
            }
            .foregroundColor(settings.theme.textColor)
            .frame(minWidth: 52)
        }
    }

    private var ttsMiniBar: some View {
        HStack(spacing: 12) {
            Image(systemName: speech.isPaused ? "pause.circle.fill" : "waveform.circle.fill")
                .font(.title2)
                .foregroundColor(.accentColor)

            VStack(alignment: .leading, spacing: 2) {
                Text(speech.isPaused ? "已暂停朗读" : "正在语音朗读")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(settings.theme.textColor)
                Text(speech.currentSentencePreview.isEmpty ? chapterHeading : speech.currentSentencePreview)
                    .font(.caption2)
                    .foregroundColor(settings.theme.secondaryTextColor)
                    .lineLimit(1)
            }

            Spacer()

            Button {
                speech.togglePlayPause()
            } label: {
                Image(systemName: speech.isPaused ? "play.fill" : "pause.fill")
                    .font(.body)
                    .foregroundColor(settings.theme.textColor)
                    .padding(6)
            }

            Button {
                showTTSSheet = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.body)
                    .foregroundColor(settings.theme.textColor)
                    .padding(6)
            }

            Button {
                speech.stop()
            } label: {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.bold))
                    .foregroundColor(settings.theme.secondaryTextColor)
                    .padding(6)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(settings.theme.panelBackgroundColor.opacity(0.95), in: Capsule())
        .shadow(color: .black.opacity(0.18), radius: 10, x: 0, y: 4)
    }

    private func bindSpeechCallbacks() {
        speech.onRequestNextChapter = {
            goToNextChapter(startSpeakingIfActive: true)
        }
        speech.onRequestPreviousChapter = {
            goToPreviousChapter(endAtLastPage: false, restartSpeech: true)
        }
    }

    private func startSpeakingCurrentChapter() {
        guard let book else { return }
        speech.startReading(
            bookTitle: book.title,
            chapterTitle: chapterHeading,
            body: chapterBody,
            startParagraphIndex: 0,
            rate: settings.ttsRate,
            voiceIdentifier: settings.ttsVoiceIdentifier
        )
    }

    private func loadChapter(index: Int, resetPage: Bool) {
        guard let book, book.chapters.indices.contains(index) else { return }
        let raw = library.loadChapterText(book: book, chapterIndex: index)
        let split = library.splitChapterHeadingAndBody(
            rawChapterText: raw,
            fallbackTitle: book.chapters[index].title
        )
        chapterHeading = split.heading
        chapterBody = split.body
        if resetPage {
            currentPageIndex = 0
        }
        saveCurrentProgress()
    }

    private func jumpToChapter(index: Int, pageIndex: Int) {
        guard let book, book.chapters.indices.contains(index) else { return }
        currentChapterIndex = index
        pendingGoToLastPage = false
        currentPageIndex = pageIndex
        loadChapter(index: index, resetPage: false)
    }

    private func goToPreviousChapter(endAtLastPage: Bool, restartSpeech: Bool = false) {
        guard currentChapterIndex > 0 else { return }
        currentChapterIndex -= 1
        pendingGoToLastPage = endAtLastPage
        loadChapter(index: currentChapterIndex, resetPage: !endAtLastPage)
        if restartSpeech || speech.isSpeaking {
            startSpeakingCurrentChapter()
        }
    }

    private func goToNextChapter(startSpeakingIfActive: Bool) {
        guard let book, currentChapterIndex < book.chapters.count - 1 else {
            if startSpeakingIfActive {
                speech.stop()
            }
            return
        }
        currentChapterIndex += 1
        pendingGoToLastPage = false
        loadChapter(index: currentChapterIndex, resetPage: true)
        if startSpeakingIfActive || speech.isSpeaking {
            startSpeakingCurrentChapter()
        }
    }

    private func saveCurrentProgress() {
        library.updateProgress(
            bookID: bookID,
            chapterIndex: currentChapterIndex,
            pageIndex: currentPageIndex,
            paragraphIndex: speech.isSpeaking ? speech.currentParagraphIndex : 0
        )
    }
}

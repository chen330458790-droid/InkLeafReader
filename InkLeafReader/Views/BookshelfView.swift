import SwiftUI
import UniformTypeIdentifiers

struct BookshelfView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var settings: ReaderSettings
    @EnvironmentObject private var speech: SpeechManager

    @State private var searchText: String = ""
    @State private var isGridLayout: Bool = true
    @State private var showFileImporter: Bool = false
    @State private var activeBook: ActiveBookSelection?
    @State private var renamingBook: Book?
    @State private var renameText: String = ""
    @State private var resplitTargetBook: Book?

    private let coverGradients: [[Color]] = [
        [Color(hex: 0x2E6F5E), Color(hex: 0x1B4339)],
        [Color(hex: 0x8B5A3C), Color(hex: 0x5A3521)],
        [Color(hex: 0x3D5A80), Color(hex: 0x22334A)],
        [Color(hex: 0x6B4E71), Color(hex: 0x422E47)],
        [Color(hex: 0x4A6B5D), Color(hex: 0x293D34)],
        [Color(hex: 0x7A5C43), Color(hex: 0x4A3626)]
    ]

    private var filteredBooks: [Book] {
        let sorted = library.books.sorted { $0.lastReadAt > $1.lastReadAt }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return sorted }
        return sorted.filter {
            $0.title.localizedCaseInsensitiveContains(query) ||
            $0.currentChapterTitle.localizedCaseInsensitiveContains(query)
        }
    }

    private let gridColumns = [
        GridItem(.adaptive(minimum: 112, maximum: 160), spacing: 18)
    ]

    var body: some View {
        NavigationStack {
            Group {
                if library.books.isEmpty {
                    emptyStateView
                } else if isGridLayout {
                    gridShelfView
                } else {
                    listShelfView
                }
            }
            .navigationTitle("书架")
            .searchable(text: $searchText, prompt: "搜索书名或当前章节")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isGridLayout.toggle()
                        }
                    } label: {
                        Image(systemName: isGridLayout ? "list.bullet" : "square.grid.2x2")
                    }
                    .accessibilityLabel("切换视图")
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showFileImporter = true
                    } label: {
                        Image(systemName: "plus")
                            .fontWeight(.semibold)
                    }
                    .accessibilityLabel("导入 TXT 小说")
                }
            }
            .overlay {
                if library.isImporting {
                    importingOverlay
                }
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.plainText],
                allowsMultipleSelection: true
            ) { result in
                switch result {
                case .success(let urls):
                    Task {
                        await library.importBooks(from: urls)
                    }
                case .failure(let error):
                    library.importError = "打开文件失败：\(error.localizedDescription)"
                }
            }
            .fullScreenCover(item: $activeBook) { selection in
                ReaderView(bookID: selection.id)
                    .environmentObject(library)
                    .environmentObject(settings)
                    .environmentObject(speech)
            }
            .sheet(item: $resplitTargetBook) { book in
                ResplitSheet(bookID: book.id)
                    .environmentObject(library)
            }
            .alert("重命名书籍", isPresented: Binding(
                get: { renamingBook != nil },
                set: { if !$0 { renamingBook = nil } }
            )) {
                TextField("请输入新书名", text: $renameText)
                Button("取消", role: .cancel) { renamingBook = nil }
                Button("保存") {
                    if let book = renamingBook {
                        library.renameBook(bookID: book.id, newTitle: renameText)
                    }
                    renamingBook = nil
                }
            }
            .alert("导入提示", isPresented: Binding(
                get: { library.importError != nil },
                set: { if !$0 { library.importError = nil } }
            )) {
                Button("知道了", role: .cancel) { library.importError = nil }
            } message: {
                Text(library.importError ?? "")
            }
            .alert("导入成功", isPresented: Binding(
                get: { library.lastImportMessage != nil },
                set: { if !$0 { library.lastImportMessage = nil } }
            )) {
                Button("好的", role: .cancel) { library.lastImportMessage = nil }
            } message: {
                Text(library.lastImportMessage ?? "")
            }
        }
    }

    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Spacer()

            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0x2E6F5E).opacity(0.16), Color(hex: 0x2E6F5E).opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 96, height: 96)

                Image(systemName: "books.vertical.fill")
                    .font(.system(size: 40))
                    .foregroundColor(.accentColor)
            }

            VStack(spacing: 8) {
                Text("书架还是空的")
                    .font(.title2.weight(.semibold))

                Text("支持导入任意本地 TXT 小说（自动识别 UTF-8 / GBK / Big5 防乱码，自动分章节）")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 36)
            }

            VStack(spacing: 12) {
                Button {
                    showFileImporter = true
                } label: {
                    Label("导入 TXT 小说", systemImage: "doc.badge.plus")
                        .font(.headline)
                        .frame(maxWidth: 240)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    Task {
                        await library.createSampleBook()
                    }
                } label: {
                    Label("添加示例短篇体验", systemImage: "sparkles")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: 240)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.bordered)
            }
            .padding(.top, 8)

            Spacer()
        }
    }

    private var gridShelfView: some View {
        ScrollView {
            LazyVGrid(columns: gridColumns, spacing: 22) {
                ForEach(filteredBooks) { book in
                    bookGridCard(for: book)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
        }
    }

    private func bookGridCard(for book: Book) -> some View {
        let colors = coverGradients[book.coverColorIndex % coverGradients.count]
        return Button {
            activeBook = ActiveBookSelection(id: book.id)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: colors,
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .shadow(color: .black.opacity(0.18), radius: 6, x: 0, y: 4)

                    // Subtle book spine highlight
                    HStack(spacing: 0) {
                        Rectangle()
                            .fill(Color.white.opacity(0.14))
                            .frame(width: 4)
                        Rectangle()
                            .fill(Color.black.opacity(0.12))
                            .frame(width: 2)
                        Spacer()
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                    VStack(alignment: .leading, spacing: 6) {
                        Text(book.title)
                            .font(.system(size: 15, weight: .semibold, design: .serif))
                            .foregroundColor(.white.opacity(0.95))
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)

                        Spacer()

                        HStack {
                            Text("\(book.chapters.count) 章")
                                .font(.caption2)
                                .foregroundColor(.white.opacity(0.75))
                            Spacer()
                            Text(String(format: "%.0f%%", book.progressPercent))
                                .font(.caption2.monospacedDigit())
                                .foregroundColor(.white.opacity(0.9))
                        }
                    }
                    .padding(12)
                }
                .aspectRatio(0.72, contentMode: .fit)

                Text(book.title)
                    .font(.footnote.weight(.medium))
                    .foregroundColor(.primary)
                    .lineLimit(1)

                Text(book.currentChapterTitle)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            bookContextMenu(for: book)
        }
    }

    private var listShelfView: some View {
        List {
            ForEach(filteredBooks) { book in
                Button {
                    activeBook = ActiveBookSelection(id: book.id)
                } label: {
                    HStack(spacing: 14) {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: coverGradients[book.coverColorIndex % coverGradients.count],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 46, height: 64)
                            .overlay {
                                Image(systemName: "book.closed.fill")
                                    .foregroundColor(.white.opacity(0.85))
                                    .font(.body)
                            }

                        VStack(alignment: .leading, spacing: 5) {
                            Text(book.title)
                                .font(.headline)
                                .foregroundColor(.primary)
                                .lineLimit(1)

                            Text(book.currentChapterTitle)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .lineLimit(1)

                            HStack(spacing: 12) {
                                Text("\(book.chapters.count) 章")
                                Text(book.formattedCharCount)
                                Spacer()
                                Text(String(format: "已读 %.0f%%", book.progressPercent))
                                    .monospacedDigit()
                            }
                            .font(.caption)
                            .foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    bookContextMenu(for: book)
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        library.deleteBook(bookID: book.id)
                    } label: {
                        Label("删除", systemImage: "trash")
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    @ViewBuilder
    private func bookContextMenu(for book: Book) -> some View {
        Button {
            renameText = book.title
            renamingBook = book
        } label: {
            Label("重命名", systemImage: "pencil")
        }

        Button {
            resplitTargetBook = book
        } label: {
            Label("重新分章", systemImage: "list.bullet.indent")
        }

        Divider()

        Button(role: .destructive) {
            library.deleteBook(bookID: book.id)
        } label: {
            Label("删除", systemImage: "trash")
        }
    }

    private var importingOverlay: some View {
        ZStack {
            Color.black.opacity(0.25)
                .ignoresSafeArea()
            VStack(spacing: 12) {
                ProgressView()
                    .controlSize(.large)
                Text("正在解析编码并自动分章…")
                    .font(.subheadline.weight(.medium))
            }
            .padding(24)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }
}

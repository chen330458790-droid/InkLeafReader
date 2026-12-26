import SwiftUI

struct TOCAndBookmarksSheet: View {
    let book: Book
    let currentChapterIndex: Int
    let onSelectChapter: (Int) -> Void
    let onSelectBookmark: (Bookmark) -> Void
    let onDeleteBookmark: (UUID) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var selectedTab: Int = 0
    @State private var isReversed: Bool = false
    @State private var filterText: String = ""

    private var displayedChapters: [Chapter] {
        let query = filterText.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = query.isEmpty
            ? book.chapters
            : book.chapters.filter { $0.title.localizedCaseInsensitiveContains(query) }
        return isReversed ? base.reversed() : base
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("视图", selection: $selectedTab) {
                    Text("目录 (\(book.chapters.count))").tag(0)
                    Text("书签 (\(book.bookmarks.count))").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)

                if selectedTab == 0 {
                    directoryList
                } else {
                    bookmarksList
                }
            }
            .navigationTitle(book.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if selectedTab == 0 {
                        Button {
                            isReversed.toggle()
                        } label: {
                            Label(isReversed ? "倒序" : "正序", systemImage: "arrow.up.arrow.down")
                                .font(.footnote)
                        }
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
            .searchable(text: $filterText, prompt: "筛选章节标题")
        }
    }

    private var directoryList: some View {
        ScrollViewReader { proxy in
            List(displayedChapters) { chapter in
                Button {
                    onSelectChapter(chapter.id)
                    dismiss()
                } label: {
                    HStack {
                        Text(chapter.title)
                            .font(.subheadline)
                            .foregroundColor(chapter.id == currentChapterIndex ? .accentColor : .primary)
                            .fontWeight(chapter.id == currentChapterIndex ? .semibold : .regular)
                            .lineLimit(1)

                        Spacer()

                        if chapter.id == currentChapterIndex {
                            Text("当前")
                                .font(.caption2.weight(.semibold))
                                .foregroundColor(.accentColor)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .buttonStyle(.plain)
                .id(chapter.id)
            }
            .listStyle(.plain)
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                    proxy.scrollTo(currentChapterIndex, anchor: .center)
                }
            }
        }
    }

    private var bookmarksList: some View {
        Group {
            if book.bookmarks.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: "bookmark")
                        .font(.largeTitle)
                        .foregroundColor(.secondary)
                    Text("还没有书签")
                        .font(.headline)
                        .foregroundColor(.secondary)
                    Text("阅读时点击右上角书签图标即可收藏当前页")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                }
                .padding()
            } else {
                List {
                    ForEach(book.bookmarks) { bookmark in
                        Button {
                            onSelectBookmark(bookmark)
                            dismiss()
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(bookmark.chapterTitle)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundColor(.primary)
                                        .lineLimit(1)
                                    Spacer()
                                    Text("第 \(bookmark.pageIndex + 1) 页")
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                }

                                Text(bookmark.excerpt)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .lineLimit(2)

                                Text(bookmark.createdAt.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption2)
                                    .foregroundColor(.secondary.opacity(0.8))
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                onDeleteBookmark(bookmark.id)
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
    }
}

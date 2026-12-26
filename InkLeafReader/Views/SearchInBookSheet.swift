import SwiftUI

struct SearchInBookSheet: View {
    let book: Book
    let onSelectChapter: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var library: LibraryStore

    @State private var query: String = ""
    @State private var results: [SearchMatch] = []
    @State private var isSearching: Bool = false
    @State private var hasSearched: Bool = false
    @State private var searchTask: Task<Void, Never>?

    var body: some View {
        NavigationStack {
            Group {
                if isSearching {
                    VStack(spacing: 12) {
                        Spacer()
                        ProgressView()
                        Text("正在搜索全书内容…")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                } else if hasSearched && results.isEmpty {
                    VStack(spacing: 10) {
                        Spacer()
                        Image(systemName: "magnifyingglass")
                            .font(.largeTitle)
                            .foregroundColor(.secondary)
                        Text("未找到相关内容")
                            .font(.headline)
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                } else if results.isEmpty {
                    VStack(spacing: 10) {
                        Spacer()
                        Image(systemName: "doc.text.magnifyingglass")
                            .font(.largeTitle)
                            .foregroundColor(.secondary)
                        Text("输入关键词搜索全书")
                            .font(.headline)
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                } else {
                    List {
                        Section("共找到 \(results.count) 处匹配（最多显示 200 条）") {
                            ForEach(results) { match in
                                Button {
                                    onSelectChapter(match.chapterIndex)
                                    dismiss()
                                } label: {
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(match.chapterTitle)
                                            .font(.caption.weight(.semibold))
                                            .foregroundColor(.accentColor)
                                            .lineLimit(1)

                                        (
                                            Text(match.prefix)
                                                .foregroundColor(.secondary)
                                            + Text(match.matched)
                                                .foregroundColor(.primary)
                                                .fontWeight(.bold)
                                            + Text(match.suffix)
                                                .foregroundColor(.secondary)
                                        )
                                        .font(.subheadline)
                                        .lineLimit(2)
                                    }
                                    .padding(.vertical, 3)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("全文搜索")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: "输入人名、地名或台词")
            .onSubmit(of: .search) {
                triggerSearch()
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("关闭") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("搜索") {
                        triggerSearch()
                    }
                    .disabled(query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func triggerSearch() {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        searchTask?.cancel()
        isSearching = true
        hasSearched = true

        searchTask = Task {
            let matches = await library.searchInBook(book: book, query: trimmed)
            guard !Task.isCancelled else { return }
            results = matches
            isSearching = false
        }
    }
}

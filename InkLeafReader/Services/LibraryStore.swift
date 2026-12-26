import Foundation
import SwiftUI

@MainActor
final class LibraryStore: ObservableObject {
    @Published var books: [Book] = []
    @Published var isImporting: Bool = false
    @Published var importError: String?
    @Published var lastImportMessage: String?

    private let fileManager = FileManager.default

    private var documentsURL: URL {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private var booksDirectoryURL: URL {
        documentsURL.appendingPathComponent("Books", isDirectory: true)
    }

    private var libraryIndexURL: URL {
        documentsURL.appendingPathComponent("library.json")
    }

    init() {
        ensureDirectories()
        loadLibrary()
    }

    private func ensureDirectories() {
        if !fileManager.fileExists(atPath: booksDirectoryURL.path) {
            try? fileManager.createDirectory(at: booksDirectoryURL, withIntermediateDirectories: true)
        }
    }

    func bookFileURL(for book: Book) -> URL {
        booksDirectoryURL.appendingPathComponent(book.fileName)
    }

    func book(with id: UUID) -> Book? {
        books.first { $0.id == id }
    }

    func loadLibrary() {
        guard fileManager.fileExists(atPath: libraryIndexURL.path) else {
            books = []
            return
        }
        do {
            let data = try Data(contentsOf: libraryIndexURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            books = try decoder.decode([Book].self, from: data)
        } catch {
            books = []
        }
    }

    private func saveLibrary() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted]
            let data = try encoder.encode(books)
            try data.write(to: libraryIndexURL, options: [.atomic])
        } catch {
            print("Failed to save library index: \(error)")
        }
    }

    func importBooks(from urls: [URL]) async {
        for url in urls {
            await importBook(from: url)
        }
    }

    func importBook(from url: URL) async {
        isImporting = true
        defer { isImporting = false }

        let bookID = UUID()
        let fileName = "\(bookID.uuidString).txt"
        let destinationURL = booksDirectoryURL.appendingPathComponent(fileName)
        let rawTitle = url.deletingPathExtension().lastPathComponent
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let title = rawTitle.isEmpty ? "未命名小说" : rawTitle

        do {
            let result = try await Task.detached(priority: .userInitiated) { () -> (Book, String) in
                let didAccess = url.startAccessingSecurityScopedResource()
                defer {
                    if didAccess {
                        url.stopAccessingSecurityScopedResource()
                    }
                }

                let data = try Data(contentsOf: url, options: .mappedIfSafe)
                let (normalizedText, encodingName) = TextEncodingDetector.decode(data)
                let chapters = ChapterSplitter.split(normalizedText: normalizedText, preset: .standard)

                guard let utf8Data = normalizedText.data(using: .utf8) else {
                    throw NSError(domain: "InkLeafReader", code: -1, userInfo: [
                        NSLocalizedDescriptionKey: "无法将文本转换为 UTF-8 格式"
                    ])
                }

                try utf8Data.write(to: destinationURL, options: [.atomic])

                let newBook = Book(
                    id: bookID,
                    title: title,
                    author: "本地导入",
                    fileName: fileName,
                    fileSizeBytes: Int64(utf8Data.count),
                    totalCharCount: normalizedText.count,
                    coverColorIndex: abs(title.hashValue) % 6,
                    addedAt: Date(),
                    lastReadAt: Date(),
                    currentChapterIndex: 0,
                    currentPageIndex: 0,
                    currentParagraphIndex: 0,
                    splitPreset: .standard,
                    customRegex: "",
                    chapters: chapters,
                    bookmarks: []
                )
                return (newBook, encodingName)
            }.value

            books.insert(result.0, at: 0)
            saveLibrary()
            lastImportMessage = "已导入《\(result.0.title)》（\(result.0.chapters.count) 章，编码：\(result.1)）"
        } catch {
            importError = "导入失败：\(error.localizedDescription)"
        }
    }

    func createSampleBook() async {
        let sampleTitle = "山海拾遗录（示例短篇）"
        let sampleText = """
        《山海拾遗录》为墨叶阅读内置示例短篇，用于体验自动分章节、左右翻页、上下滚动、护眼主题、书签搜索以及离线语音听书功能。

        第一章 云起青溪

        暮春时节，青溪镇下了一场不大不小的雨。雨丝落在石板路上，碎成一层薄薄的雾气，沿着檐角慢慢滑进屋后的竹林。

        林澈推开书铺的木门，一股湿润的松木与旧纸气息扑面而来。柜台上那盏黄铜小灯还亮着，灯芯微微晃动，把墙上挂着的山水旧图照得半明半暗。

        “今日没人来借书吧？”他解下沾着雨珠的斗笠，随手挂在门边的竹钉上。

        柜台后趴着打盹的橘猫耳朵动了动，懒洋洋地伸了个前爪，算作回答。林澈笑了笑，走过去把案几上那本泛黄的线装册子轻轻翻开。书页之间夹着一片干透的枫叶，叶脉在灯光下显得格外清晰。

        那是去年秋末，一位过路的旅人留下的。旅人只说三个月后会回来取书，可如今春雨都落了三场，门口的小路依旧安静得只有风声。

        第二章 灯下旧卷

        夜色渐深，雨声却渐渐停了。林澈泡了一壶清茶，坐在窗边继续翻看那本没有署名的册子。

        册子里记的并不是什么惊天动地的奇闻，大多是沿途山水风物：某座无名小城傍晚的钟声，某个摆渡老人在雪夜里煮的热姜汤，还有荒原上独自开了七天的野花。

        文字极简，却仿佛带着温度。读着读着，林澈忽然觉得这间小小的书铺不再显得冷清。窗外的竹影随风摇曳，沙沙作响，像是有人隔着竹林在轻声翻书。

        他在最后一页的折角处停下，那里用极细的墨迹写着一行小字：“凡有所念，皆有回响；行至水穷，坐看云起。”

        林澈合上书卷，起身吹熄了台灯。月光从云缝里透出来，刚好铺满半张木桌，像一页刚刚展开的新纸。

        第三章 归舟听雨

        次日清晨，阳光穿透竹林，在石板上洒下斑驳的光点。青溪水面泛着细碎的金光，一条乌篷小船顺流而下，船头轻轻撞在木桩上，发出沉闷而悦耳的声响。

        一位背着青布行囊的旅人踏上岸来，抬头看见书铺门口悬着的旧木牌，嘴角微扬。

        “掌柜的，我来取书了。”

        林澈迎出门去，把那本小心保存的册子递到对方手中。旅人翻开第一页，看见那片枫叶安然无恙，眼中闪过一丝欣喜。

        “多谢代为保管。”旅人从行囊里又取出一本薄薄的新册子，“这本算作谢礼。里面记的是今年春天，沿途听来的新故事。”

        林澈双手接过，微风拂过门前的竹梢，新的日子仿佛也在这一刻轻轻翻开了扉页。
        """

        let tempURL = fileManager.temporaryDirectory.appendingPathComponent("\(sampleTitle).txt")
        if let data = sampleText.data(using: .utf8) {
            try? data.write(to: tempURL, options: [.atomic])
            await importBook(from: tempURL)
            try? fileManager.removeItem(at: tempURL)
        }
    }

    func loadChapterText(book: Book, chapterIndex: Int) -> String {
        guard book.chapters.indices.contains(chapterIndex) else { return "" }
        let chapter = book.chapters[chapterIndex]
        let fileURL = bookFileURL(for: book)
        guard chapter.byteLength > 0,
              let handle = try? FileHandle(forReadingFrom: fileURL) else {
            return ""
        }
        defer { try? handle.close() }

        do {
            try handle.seek(toOffset: chapter.byteOffset)
            guard let data = try handle.read(upToCount: chapter.byteLength) else {
                return ""
            }
            return String(data: data, encoding: .utf8) ?? String(decoding: data, as: UTF8.self)
        } catch {
            return ""
        }
    }

    func splitChapterHeadingAndBody(rawChapterText: String, fallbackTitle: String) -> (heading: String, body: String) {
        let lines = rawChapterText.components(separatedBy: "\n")
        if let firstNonEmptyIndex = lines.firstIndex(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
            let firstLine = lines[firstNonEmptyIndex].trimmingCharacters(in: .whitespacesAndNewlines)
            if firstLine == fallbackTitle.trimmingCharacters(in: .whitespacesAndNewlines) {
                let remaining = lines[(firstNonEmptyIndex + 1)...].joined(separator: "\n")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                return (fallbackTitle, remaining)
            }
        }
        return (fallbackTitle, rawChapterText.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    func previewSplit(bookID: UUID, preset: SplitRulePreset, customRegex: String) async -> [Chapter] {
        guard let book = book(with: bookID) else { return [] }
        let fileURL = bookFileURL(for: book)
        return await Task.detached(priority: .userInitiated) {
            guard let data = try? Data(contentsOf: fileURL, options: .mappedIfSafe),
                  let text = String(data: data, encoding: .utf8) else {
                return []
            }
            return ChapterSplitter.split(normalizedText: text, preset: preset, customRegex: customRegex)
        }.value
    }

    func resplitBook(bookID: UUID, preset: SplitRulePreset, customRegex: String) async {
        guard let index = books.firstIndex(where: { $0.id == bookID }) else { return }
        let fileURL = bookFileURL(for: books[index])

        let chapters = await Task.detached(priority: .userInitiated) {
            guard let data = try? Data(contentsOf: fileURL, options: .mappedIfSafe),
                  let text = String(data: data, encoding: .utf8) else {
                return [Chapter]()
            }
            return ChapterSplitter.split(normalizedText: text, preset: preset, customRegex: customRegex)
        }.value

        guard !chapters.isEmpty else { return }
        books[index].splitPreset = preset
        books[index].customRegex = customRegex
        books[index].chapters = chapters
        books[index].currentChapterIndex = min(books[index].currentChapterIndex, chapters.count - 1)
        books[index].currentPageIndex = 0
        books[index].currentParagraphIndex = 0
        saveLibrary()
    }

    func updateProgress(bookID: UUID, chapterIndex: Int, pageIndex: Int, paragraphIndex: Int = 0) {
        guard let index = books.firstIndex(where: { $0.id == bookID }) else { return }
        let maxChapter = max(0, books[index].chapters.count - 1)
        books[index].currentChapterIndex = min(max(0, chapterIndex), maxChapter)
        books[index].currentPageIndex = max(0, pageIndex)
        books[index].currentParagraphIndex = max(0, paragraphIndex)
        books[index].lastReadAt = Date()
        saveLibrary()
    }

    func isBookmarked(bookID: UUID, chapterIndex: Int, pageIndex: Int) -> Bool {
        guard let book = book(with: bookID) else { return false }
        return book.bookmarks.contains { $0.chapterIndex == chapterIndex && $0.pageIndex == pageIndex }
    }

    func toggleBookmark(bookID: UUID, chapterIndex: Int, pageIndex: Int, excerpt: String) {
        guard let index = books.firstIndex(where: { $0.id == bookID }) else { return }
        if let existing = books[index].bookmarks.firstIndex(where: {
            $0.chapterIndex == chapterIndex && $0.pageIndex == pageIndex
        }) {
            books[index].bookmarks.remove(at: existing)
        } else {
            let chapterTitle = books[index].chapters.indices.contains(chapterIndex)
                ? books[index].chapters[chapterIndex].title
                : "未知章节"
            let cleanedExcerpt = excerpt
                .replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let preview = String(cleanedExcerpt.prefix(70))
            let bookmark = Bookmark(
                chapterIndex: chapterIndex,
                chapterTitle: chapterTitle,
                pageIndex: pageIndex,
                excerpt: preview.isEmpty ? chapterTitle : preview
            )
            books[index].bookmarks.insert(bookmark, at: 0)
        }
        saveLibrary()
    }

    func deleteBookmark(bookID: UUID, bookmarkID: UUID) {
        guard let index = books.firstIndex(where: { $0.id == bookID }) else { return }
        books[index].bookmarks.removeAll { $0.id == bookmarkID }
        saveLibrary()
    }

    func renameBook(bookID: UUID, newTitle: String) {
        let trimmed = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let index = books.firstIndex(where: { $0.id == bookID }) else { return }
        books[index].title = trimmed
        saveLibrary()
    }

    func deleteBook(bookID: UUID) {
        guard let index = books.firstIndex(where: { $0.id == bookID }) else { return }
        let fileURL = bookFileURL(for: books[index])
        try? fileManager.removeItem(at: fileURL)
        books.remove(at: index)
        saveLibrary()
    }

    func searchInBook(book: Book, query: String, maxResults: Int = 200) async -> [SearchMatch] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        let fileURL = bookFileURL(for: book)
        let chapters = book.chapters

        return await Task.detached(priority: .userInitiated) {
            guard let handle = try? FileHandle(forReadingFrom: fileURL) else {
                return [SearchMatch]()
            }
            defer { try? handle.close() }

            var results: [SearchMatch] = []
            for chapter in chapters {
                if Task.isCancelled || results.count >= maxResults { break }
                guard chapter.byteLength > 0 else { continue }
                do {
                    try handle.seek(toOffset: chapter.byteOffset)
                    guard let data = try handle.read(upToCount: chapter.byteLength),
                          let text = String(data: data, encoding: .utf8) else {
                        continue
                    }

                    var searchStart = text.startIndex
                    while searchStart < text.endIndex, results.count < maxResults {
                        guard let range = text.range(
                            of: trimmed,
                            options: [.caseInsensitive],
                            range: searchStart..<text.endIndex
                        ) else { break }

                        let prefixStart = text.index(range.lowerBound, offsetBy: -18, limitedBy: text.startIndex) ?? text.startIndex
                        let suffixEnd = text.index(range.upperBound, offsetBy: 26, limitedBy: text.endIndex) ?? text.endIndex

                        let prefix = String(text[prefixStart..<range.lowerBound])
                            .replacingOccurrences(of: "\n", with: " ")
                        let matched = String(text[range])
                            .replacingOccurrences(of: "\n", with: " ")
                        let suffix = String(text[range.upperBound..<suffixEnd])
                            .replacingOccurrences(of: "\n", with: " ")

                        results.append(SearchMatch(
                            chapterIndex: chapter.id,
                            chapterTitle: chapter.title,
                            prefix: (prefixStart > text.startIndex ? "…" : "") + prefix,
                            matched: matched,
                            suffix: suffix + (suffixEnd < text.endIndex ? "…" : "")
                        ))

                        searchStart = range.upperBound
                    }
                } catch {
                    continue
                }
            }
            return results
        }.value
    }
}

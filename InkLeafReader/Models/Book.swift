import Foundation

struct Chapter: Identifiable, Codable, Hashable {
    var id: Int
    var title: String
    var byteOffset: UInt64
    var byteLength: Int
    var charCount: Int
}

struct Bookmark: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var chapterIndex: Int
    var chapterTitle: String
    var pageIndex: Int
    var excerpt: String
    var createdAt: Date = Date()
}

enum SplitRulePreset: String, Codable, CaseIterable, Identifiable {
    case standard
    case relaxed
    case english
    case fixedLength
    case custom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .standard:
            return "标准中文小说"
        case .relaxed:
            return "宽松章节匹配"
        case .english:
            return "中英文通用"
        case .fixedLength:
            return "按字数自动切分"
        case .custom:
            return "自定义正则"
        }
    }

    var descriptionText: String {
        switch self {
        case .standard:
            return "识别“第X章/回/卷/节/话”、序章、楔子、番外、尾声等"
        case .relaxed:
            return "额外识别数字编号行（如“1. 标题”、“001 标题”）"
        case .english:
            return "同时识别中文与 Chapter / Part / Prologue 等英文标题"
        case .fixedLength:
            return "每约 4000 字按段落边界切为一节，适合无章节标题的文档"
        case .custom:
            return "使用自定义正则表达式匹配章节标题行"
        }
    }
}

struct Book: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var author: String
    var fileName: String
    var fileSizeBytes: Int64
    var totalCharCount: Int
    var coverColorIndex: Int
    var addedAt: Date = Date()
    var lastReadAt: Date = Date()
    var currentChapterIndex: Int = 0
    var currentPageIndex: Int = 0
    var currentParagraphIndex: Int = 0
    var splitPreset: SplitRulePreset = .standard
    var customRegex: String = ""
    var chapters: [Chapter]
    var bookmarks: [Bookmark] = []

    var progressPercent: Double {
        guard !chapters.isEmpty else { return 0 }
        if chapters.count == 1 {
            return 100
        }
        let clamped = min(max(currentChapterIndex, 0), chapters.count - 1)
        return Double(clamped) / Double(chapters.count - 1) * 100.0
    }

    var currentChapterTitle: String {
        guard chapters.indices.contains(currentChapterIndex) else {
            return chapters.first?.title ?? "全文"
        }
        return chapters[currentChapterIndex].title
    }

    var formattedCharCount: String {
        if totalCharCount >= 10_000 {
            let wan = Double(totalCharCount) / 10_000.0
            return String(format: "%.1f 万字", wan)
        }
        return "\(totalCharCount) 字"
    }

    var formattedFileSize: String {
        ByteCountFormatter.string(fromByteCount: fileSizeBytes, countStyle: .file)
    }
}

struct SearchMatch: Identifiable, Hashable {
    var id: UUID = UUID()
    var chapterIndex: Int
    var chapterTitle: String
    var prefix: String
    var matched: String
    var suffix: String
}

struct ActiveBookSelection: Identifiable, Hashable {
    let id: UUID
}

import Foundation

enum ChapterSplitter {
    private static let standardPattern = #"^\s*(第[零一二两三四五六七八九十百千万亿0-9０-９]+[章节回卷集部篇话节](?:[\s：:·\-—].*)?|(?:序章|序言|楔子|前言|引子|尾声|终章|后记|番外|正文)(?:[\s：:·\-—].*)?)$"#
    private static let relaxedPattern = #"^\s*(第[零一二两三四五六七八九十百千万亿0-9０-９]+[章节回卷集部篇话节](?:[\s：:·\-—].*)?|(?:序章|序言|楔子|前言|引子|尾声|终章|后记|番外|正文)(?:[\s：:·\-—].*)?|卷[零一二两三四五六七八九十百千万0-9]+.*|[0-9]{1,4}[\.、\s]+[^\s].{0,25}|Chapter\s+[0-9IVXLC]+.*)$"#
    private static let englishPattern = #"^\s*(第[零一二两三四五六七八九十百千万亿0-9０-９]+[章节回卷集部篇话节](?:[\s：:·\-—].*)?|(?:序章|序言|楔子|前言|引子|尾声|终章|后记|番外|正文)(?:[\s：:·\-—].*)?|(?:Chapter|Part|Section|Prologue|Epilogue)\s*[0-9IVXLC]*.*)$"#

    static func split(
        normalizedText: String,
        preset: SplitRulePreset,
        customRegex: String = "",
        chunkSize: Int = 4000
    ) -> [Chapter] {
        let totalBytes = normalizedText.utf8.count
        guard totalBytes > 0 else {
            return [Chapter(id: 0, title: "正文", byteOffset: 0, byteLength: 0, charCount: 0)]
        }

        let lines = normalizedText.components(separatedBy: "\n")
        var lineByteStarts = [UInt64]()
        lineByteStarts.reserveCapacity(lines.count)
        var runningOffset: UInt64 = 0
        for (index, line) in lines.enumerated() {
            lineByteStarts.append(runningOffset)
            runningOffset += UInt64(line.utf8.count)
            if index < lines.count - 1 {
                runningOffset += 1 // '\n'
            }
        }

        if preset == .fixedLength {
            return splitByFixedLength(
                lines: lines,
                lineByteStarts: lineByteStarts,
                totalBytes: UInt64(totalBytes),
                chunkSize: max(chunkSize, 500)
            )
        }

        let pattern: String
        var options: NSRegularExpression.Options = []
        switch preset {
        case .standard:
            pattern = standardPattern
        case .relaxed:
            pattern = relaxedPattern
            options = [.caseInsensitive]
        case .english:
            pattern = englishPattern
            options = [.caseInsensitive]
        case .custom:
            pattern = customRegex.trimmingCharacters(in: .whitespacesAndNewlines)
        case .fixedLength:
            pattern = standardPattern
        }

        guard !pattern.isEmpty,
              let regex = try? NSRegularExpression(pattern: pattern, options: options) else {
            return [Chapter(
                id: 0,
                title: "全文",
                byteOffset: 0,
                byteLength: totalBytes,
                charCount: normalizedText.count
            )]
        }

        var headingLines: [(lineIndex: Int, title: String)] = []
        for (index, rawLine) in lines.enumerated() {
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.count >= 1 && trimmed.count <= 45 else { continue }
            let nsRange = NSRange(location: 0, length: (trimmed as NSString).length)
            if regex.firstMatch(in: trimmed, options: [], range: nsRange) != nil {
                headingLines.append((index, trimmed))
            }
        }

        // If regex found very little on a long novel, automatically fall back to fixed-length chunking
        if headingLines.count <= 1 && normalizedText.count > 8000 && preset != .custom {
            return splitByFixedLength(
                lines: lines,
                lineByteStarts: lineByteStarts,
                totalBytes: UInt64(totalBytes),
                chunkSize: max(chunkSize, 500)
            )
        }

        guard !headingLines.isEmpty else {
            return [Chapter(
                id: 0,
                title: "全文",
                byteOffset: 0,
                byteLength: totalBytes,
                charCount: normalizedText.count
            )]
        }

        var chapters: [Chapter] = []

        // Check front matter / prologue before the first heading
        let firstHeadingOffset = lineByteStarts[headingLines[0].lineIndex]
        if firstHeadingOffset > 0 {
            let frontLines = lines[0..<headingLines[0].lineIndex]
            let frontText = frontLines.joined(separator: "\n")
            let meaningfulChars = frontText.filter { !$0.isWhitespace && !$0.isNewline }.count
            if meaningfulChars > 10 {
                chapters.append(Chapter(
                    id: chapters.count,
                    title: "序言 / 简介",
                    byteOffset: 0,
                    byteLength: Int(firstHeadingOffset),
                    charCount: frontText.count
                ))
            }
        }

        for i in 0..<headingLines.count {
            let startLine = headingLines[i].lineIndex
            let title = headingLines[i].title
            let startOffset = lineByteStarts[startLine]
            let endOffset: UInt64 = (i + 1 < headingLines.count)
                ? lineByteStarts[headingLines[i + 1].lineIndex]
                : UInt64(totalBytes)
            let byteLength = Int(max(0, endOffset - startOffset))

            let endLine = (i + 1 < headingLines.count) ? headingLines[i + 1].lineIndex : lines.count
            let charCount = lines[startLine..<endLine].reduce(0) { $0 + $1.count + 1 }

            chapters.append(Chapter(
                id: chapters.count,
                title: title,
                byteOffset: startOffset,
                byteLength: byteLength,
                charCount: charCount
            ))
        }

        return chapters.isEmpty
            ? [Chapter(id: 0, title: "全文", byteOffset: 0, byteLength: totalBytes, charCount: normalizedText.count)]
            : chapters
    }

    private static func splitByFixedLength(
        lines: [String],
        lineByteStarts: [UInt64],
        totalBytes: UInt64,
        chunkSize: Int
    ) -> [Chapter] {
        var chapters: [Chapter] = []
        var sectionStartOffset: UInt64 = 0
        var accumulatedChars = 0

        for i in 0..<lines.count {
            accumulatedChars += lines[i].count + 1
            let isLastLine = (i == lines.count - 1)
            if accumulatedChars >= chunkSize || isLastLine {
                let endOffset = isLastLine ? totalBytes : lineByteStarts[i + 1]
                let byteLength = Int(max(0, endOffset - sectionStartOffset))
                if byteLength > 0 {
                    chapters.append(Chapter(
                        id: chapters.count,
                        title: "第 \(chapters.count + 1) 节",
                        byteOffset: sectionStartOffset,
                        byteLength: byteLength,
                        charCount: accumulatedChars
                    ))
                }
                sectionStartOffset = endOffset
                accumulatedChars = 0
            }
        }

        if chapters.isEmpty {
            return [Chapter(id: 0, title: "全文", byteOffset: 0, byteLength: Int(totalBytes), charCount: 0)]
        }
        return chapters
    }
}

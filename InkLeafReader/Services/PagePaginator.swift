import UIKit

enum PagePaginator {
    static func formatParagraphs(from body: String) -> [String] {
        body.components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    static func paginate(
        body: String,
        viewportSize: CGSize,
        font: UIFont,
        lineSpacing: CGFloat,
        paragraphSpacing: CGFloat = 12
    ) -> [String] {
        let paragraphs = formatParagraphs(from: body)
        guard !paragraphs.isEmpty else { return ["（本章无正文内容）"] }

        let formattedText = paragraphs
            .map { paragraph -> String in
                if paragraph.hasPrefix("　") {
                    return paragraph
                }
                return "　　" + paragraph
            }
            .joined(separator: "\n")

        guard viewportSize.width >= 50, viewportSize.height >= 50 else {
            return [formattedText]
        }

        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineSpacing = lineSpacing
        paragraphStyle.paragraphSpacing = paragraphSpacing
        paragraphStyle.lineBreakMode = .byWordWrapping

        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .paragraphStyle: paragraphStyle
        ]

        let attributed = NSAttributedString(string: formattedText, attributes: attributes)
        let textStorage = NSTextStorage(attributedString: attributed)
        let layoutManager = NSLayoutManager()
        layoutManager.allowsNonContiguousLayout = false
        textStorage.addLayoutManager(layoutManager)

        let nsText = formattedText as NSString
        var pages: [String] = []
        var currentGlyphLocation = 0

        // First force layout of glyph count by adding a placeholder container lazily
        var pageSafetyCounter = 0
        while pageSafetyCounter < 5000 {
            pageSafetyCounter += 1
            let container = NSTextContainer(size: CGSize(width: viewportSize.width, height: viewportSize.height))
            container.lineFragmentPadding = 0
            layoutManager.addTextContainer(container)

            let glyphRange = layoutManager.glyphRange(for: container)
            if glyphRange.length == 0 {
                break
            }

            let charRange = layoutManager.characterRange(forGlyphRange: glyphRange, actualGlyphRange: nil)
            if charRange.length == 0 || charRange.location == NSNotFound {
                break
            }

            let pageText = nsText.substring(with: charRange)
                .trimmingCharacters(in: .newlines)
            if !pageText.isEmpty {
                pages.append(pageText)
            }

            currentGlyphLocation = NSMaxRange(glyphRange)
            if currentGlyphLocation >= layoutManager.numberOfGlyphs {
                break
            }
        }

        return pages.isEmpty ? [formattedText] : pages
    }
}

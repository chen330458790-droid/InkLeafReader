import SwiftUI

struct VerticalReaderView: View {
    @EnvironmentObject private var settings: ReaderSettings

    let chapterTitle: String
    let chapterBody: String
    let highlightedParagraphIndex: Int?
    let hasPreviousChapter: Bool
    let hasNextChapter: Bool
    let onToggleHUD: () -> Void
    let onPreviousChapter: () -> Void
    let onNextChapter: () -> Void

    private var paragraphs: [String] {
        PagePaginator.formatParagraphs(from: chapterBody)
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    Text(chapterTitle)
                        .font(settings.fontChoice.swiftUIFont(size: CGFloat(settings.fontSize + 5), weight: .bold))
                        .foregroundColor(settings.theme.textColor)
                        .padding(.top, 16)
                        .padding(.bottom, 8)
                        .id("chapter_top")

                    ForEach(Array(paragraphs.enumerated()), id: \.offset) { index, paragraph in
                        let displayLine = paragraph.hasPrefix("　") ? paragraph : "　　" + paragraph
                        let isHighlighted = (highlightedParagraphIndex == index + 1)

                        Text(displayLine)
                            .font(settings.fontChoice.swiftUIFont(size: CGFloat(settings.fontSize)))
                            .foregroundColor(settings.theme.textColor)
                            .lineSpacing(CGFloat(settings.lineSpacing))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, isHighlighted ? 4 : 0)
                            .padding(.horizontal, isHighlighted ? 6 : 0)
                            .background(
                                isHighlighted
                                ? Color.accentColor.opacity(0.18)
                                : Color.clear,
                                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                            )
                            .id("para_\(index)")
                    }

                    // Chapter switching footer buttons
                    HStack(spacing: 14) {
                        Button {
                            onPreviousChapter()
                        } label: {
                            Text("上一章")
                                .font(.subheadline.weight(.medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                        }
                        .buttonStyle(.bordered)
                        .disabled(!hasPreviousChapter)

                        Button {
                            onNextChapter()
                        } label: {
                            Text("下一章")
                                .font(.subheadline.weight(.medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(!hasNextChapter)
                    }
                    .padding(.top, 24)
                    .padding(.bottom, 48)
                }
                .padding(.horizontal, CGFloat(settings.horizontalPadding))
                .contentShape(Rectangle())
                .onTapGesture {
                    onToggleHUD()
                }
            }
            .onChange(of: chapterTitle) { _ in
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo("chapter_top", anchor: .top)
                }
            }
        }
    }
}

import SwiftUI

struct PagedReaderView: View {
    @EnvironmentObject private var settings: ReaderSettings

    let chapterIndex: Int
    let chapterTitle: String
    let chapterBody: String
    @Binding var pageIndex: Int
    @Binding var goToLastPageTrigger: Bool
    let onToggleHUD: () -> Void
    let onRequestPreviousChapter: () -> Void
    let onRequestNextChapter: () -> Void

    @State private var pages: [String] = []
    @State private var lastViewportSize: CGSize = .zero
    @State private var dragOffset: CGFloat = 0
    @State private var currentTimeText: String = PagedReaderView.formattedCurrentTime()

    private let timer = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    private var currentPageText: String {
        guard pages.indices.contains(pageIndex) else {
            return pages.first ?? ""
        }
        return pages[pageIndex]
    }

    var body: some View {
        GeometryReader { geo in
            let horizontalInset = CGFloat(settings.horizontalPadding)
            let headerHeight: CGFloat = 34
            let footerHeight: CGFloat = 34
            let topSafePadding = max(geo.safeAreaInsets.top, 8)
            let bottomSafePadding = max(geo.safeAreaInsets.bottom, 14)

            let textAreaSize = CGSize(
                width: max(80, geo.size.width - horizontalInset * 2),
                height: max(120, geo.size.height - topSafePadding - bottomSafePadding - headerHeight - footerHeight - 16)
            )

            VStack(spacing: 0) {
                // Header: chapter title
                HStack {
                    Text(chapterTitle)
                        .font(.caption)
                        .foregroundColor(settings.theme.secondaryTextColor)
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, horizontalInset)
                .frame(height: headerHeight)
                .padding(.top, topSafePadding)

                // Body text page
                Text(currentPageText)
                    .font(settings.fontChoice.swiftUIFont(size: CGFloat(settings.fontSize)))
                    .foregroundColor(settings.theme.textColor)
                    .lineSpacing(CGFloat(settings.lineSpacing))
                    .frame(width: textAreaSize.width, height: textAreaSize.height, alignment: .topLeading)
                    .offset(x: dragOffset)
                    .clipped()
                    .padding(.horizontal, horizontalInset)
                    .padding(.vertical, 8)

                // Footer: time & page progress
                HStack {
                    Text(currentTimeText)
                        .font(.caption2.monospacedDigit())
                        .foregroundColor(settings.theme.secondaryTextColor)

                    Spacer()

                    Text("\(min(pageIndex + 1, max(1, pages.count))) / \(max(1, pages.count))")
                        .font(.caption2.monospacedDigit())
                        .foregroundColor(settings.theme.secondaryTextColor)
                }
                .padding(.horizontal, horizontalInset)
                .frame(height: footerHeight)
                .padding(.bottom, bottomSafePadding)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .gesture(
                SpatialTapGesture()
                    .onEnded { value in
                        let ratio = value.location.x / max(geo.size.width, 1)
                        if ratio < 0.28 {
                            flipBackward()
                        } else if ratio > 0.72 {
                            flipForward()
                        } else {
                            onToggleHUD()
                        }
                    }
            )
            .simultaneousGesture(
                DragGesture(minimumDistance: 24, coordinateSpace: .local)
                    .onChanged { value in
                        guard abs(value.translation.width) > abs(value.translation.height) else { return }
                        dragOffset = value.translation.width * 0.35
                    }
                    .onEnded { value in
                        let dx = value.translation.width
                        let dy = value.translation.height
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.88)) {
                            dragOffset = 0
                        }
                        guard abs(dx) > abs(dy), abs(dx) > 48 else { return }
                        if dx < 0 {
                            flipForward()
                        } else {
                            flipBackward()
                        }
                    }
            )
            .onAppear {
                lastViewportSize = textAreaSize
                repaginate(viewportSize: textAreaSize)
            }
            .onChange(of: chapterIndex) { _ in
                repaginate(viewportSize: lastViewportSize)
            }
            .onChange(of: chapterBody) { _ in
                repaginate(viewportSize: lastViewportSize)
            }
            .onChange(of: settings.fontSize) { _ in
                repaginate(viewportSize: lastViewportSize)
            }
            .onChange(of: settings.lineSpacing) { _ in
                repaginate(viewportSize: lastViewportSize)
            }
            .onChange(of: settings.fontChoice) { _ in
                repaginate(viewportSize: lastViewportSize)
            }
            .onChange(of: settings.horizontalPadding) { _ in
                lastViewportSize = textAreaSize
                repaginate(viewportSize: textAreaSize)
            }
            .onChange(of: textAreaSize) { newSize in
                if abs(newSize.width - lastViewportSize.width) > 4 || abs(newSize.height - lastViewportSize.height) > 4 {
                    lastViewportSize = newSize
                    repaginate(viewportSize: newSize)
                }
            }
            .onReceive(timer) { _ in
                currentTimeText = Self.formattedCurrentTime()
            }
        }
    }

    private func flipForward() {
        if pageIndex + 1 < pages.count {
            withAnimation(.easeOut(duration: 0.16)) {
                pageIndex += 1
            }
        } else {
            onRequestNextChapter()
        }
    }

    private func flipBackward() {
        if pageIndex > 0 {
            withAnimation(.easeOut(duration: 0.16)) {
                pageIndex -= 1
            }
        } else {
            onRequestPreviousChapter()
        }
    }

    private func repaginate(viewportSize: CGSize) {
        let uiFont = settings.fontChoice.uiFont(size: CGFloat(settings.fontSize))
        let newPages = PagePaginator.paginate(
            body: chapterBody,
            viewportSize: viewportSize,
            font: uiFont,
            lineSpacing: CGFloat(settings.lineSpacing),
            paragraphSpacing: 12
        )
        pages = newPages
        if goToLastPageTrigger {
            pageIndex = max(0, newPages.count - 1)
            goToLastPageTrigger = false
        } else if pageIndex >= newPages.count {
            pageIndex = max(0, newPages.count - 1)
        }
    }

    private static func formattedCurrentTime() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: Date())
    }
}

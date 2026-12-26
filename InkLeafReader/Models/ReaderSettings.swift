import SwiftUI
import UIKit
import AVFoundation

enum ReaderTheme: String, CaseIterable, Identifiable, Codable {
    case paper
    case eyeCare
    case parchment
    case oledBlack

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .paper: return "纸白"
        case .eyeCare: return "护眼"
        case .parchment: return "羊皮纸"
        case .oledBlack: return "纯黑夜间"
        }
    }

    var backgroundColor: Color {
        switch self {
        case .paper: return Color(hex: 0xFAFAFA)
        case .eyeCare: return Color(hex: 0xCCE8CF)
        case .parchment: return Color(hex: 0xF5ECD7)
        case .oledBlack: return Color(hex: 0x000000)
        }
    }

    var textColor: Color {
        switch self {
        case .paper: return Color(hex: 0x1C1C1E)
        case .eyeCare: return Color(hex: 0x1F2E22)
        case .parchment: return Color(hex: 0x3B2F23)
        case .oledBlack: return Color(hex: 0xB8B8BC)
        }
    }

    var secondaryTextColor: Color {
        switch self {
        case .paper: return Color(hex: 0x6E6E73)
        case .eyeCare: return Color(hex: 0x4B6350)
        case .parchment: return Color(hex: 0x7A6855)
        case .oledBlack: return Color(hex: 0x6C6C70)
        }
    }

    var panelBackgroundColor: Color {
        switch self {
        case .paper: return Color(hex: 0xF2F2F7)
        case .eyeCare: return Color(hex: 0xBCE0C0)
        case .parchment: return Color(hex: 0xEBE0C6)
        case .oledBlack: return Color(hex: 0x141416)
        }
    }

    var dividerColor: Color {
        switch self {
        case .paper: return Color.black.opacity(0.08)
        case .eyeCare: return Color.black.opacity(0.09)
        case .parchment: return Color(hex: 0x3B2F23).opacity(0.12)
        case .oledBlack: return Color.white.opacity(0.10)
        }
    }

    var isDark: Bool {
        self == .oledBlack
    }

    var colorScheme: ColorScheme {
        isDark ? .dark : .light
    }
}

enum ReadingMode: String, CaseIterable, Identifiable, Codable {
    case horizontalPage
    case verticalScroll

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .horizontalPage: return "左右翻页"
        case .verticalScroll: return "上下滚动"
        }
    }
}

enum ReaderFontChoice: String, CaseIterable, Identifiable, Codable {
    case system
    case songti
    case kaiti
    case pingfang

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: return "系统默认"
        case .songti: return "宋体"
        case .kaiti: return "楷体"
        case .pingfang: return "苹方黑体"
        }
    }

    var fontName: String? {
        switch self {
        case .system: return nil
        case .songti: return "Songti SC"
        case .kaiti: return "Kaiti SC"
        case .pingfang: return "PingFang SC"
        }
    }

    func uiFont(size: CGFloat, weight: UIFont.Weight = .regular) -> UIFont {
        if let name = fontName, let custom = UIFont(name: name, size: size) {
            return custom
        }
        return UIFont.systemFont(ofSize: size, weight: weight)
    }

    func swiftUIFont(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        if let name = fontName {
            return .custom(name, size: size).weight(weight)
        }
        return .system(size: size, weight: weight)
    }
}

@MainActor
final class ReaderSettings: ObservableObject {
    private enum Keys {
        static let theme = "reader.theme"
        static let readingMode = "reader.mode"
        static let fontChoice = "reader.fontChoice"
        static let fontSize = "reader.fontSize"
        static let lineSpacing = "reader.lineSpacing"
        static let horizontalPadding = "reader.horizontalPadding"
        static let keepScreenAwake = "reader.keepScreenAwake"
        static let ttsRate = "reader.ttsRate"
        static let ttsVoiceIdentifier = "reader.ttsVoiceIdentifier"
    }

    private let defaults = UserDefaults.standard
    private var lastLightTheme: ReaderTheme = .parchment

    @Published var theme: ReaderTheme {
        didSet {
            defaults.set(theme.rawValue, forKey: Keys.theme)
            if !theme.isDark {
                lastLightTheme = theme
            }
        }
    }

    @Published var readingMode: ReadingMode {
        didSet { defaults.set(readingMode.rawValue, forKey: Keys.readingMode) }
    }

    @Published var fontChoice: ReaderFontChoice {
        didSet { defaults.set(fontChoice.rawValue, forKey: Keys.fontChoice) }
    }

    @Published var fontSize: Double {
        didSet {
            let clamped = min(max(fontSize, 14), 32)
            if clamped != fontSize { fontSize = clamped }
            defaults.set(clamped, forKey: Keys.fontSize)
        }
    }

    @Published var lineSpacing: Double {
        didSet {
            let clamped = min(max(lineSpacing, 4), 22)
            if clamped != lineSpacing { lineSpacing = clamped }
            defaults.set(clamped, forKey: Keys.lineSpacing)
        }
    }

    @Published var horizontalPadding: Double {
        didSet {
            let clamped = min(max(horizontalPadding, 12), 36)
            if clamped != horizontalPadding { horizontalPadding = clamped }
            defaults.set(clamped, forKey: Keys.horizontalPadding)
        }
    }

    @Published var keepScreenAwake: Bool {
        didSet { defaults.set(keepScreenAwake, forKey: Keys.keepScreenAwake) }
    }

    @Published var ttsRate: Float {
        didSet {
            let clamped = min(max(ttsRate, 0.35), 0.72)
            if clamped != ttsRate { ttsRate = clamped }
            defaults.set(clamped, forKey: Keys.ttsRate)
        }
    }

    @Published var ttsVoiceIdentifier: String {
        didSet { defaults.set(ttsVoiceIdentifier, forKey: Keys.ttsVoiceIdentifier) }
    }

    init() {
        let savedTheme = defaults.string(forKey: Keys.theme).flatMap(ReaderTheme.init(rawValue:)) ?? .parchment
        self.theme = savedTheme
        if !savedTheme.isDark {
            self.lastLightTheme = savedTheme
        }

        self.readingMode = defaults.string(forKey: Keys.readingMode).flatMap(ReadingMode.init(rawValue:)) ?? .horizontalPage
        self.fontChoice = defaults.string(forKey: Keys.fontChoice).flatMap(ReaderFontChoice.init(rawValue:)) ?? .system

        let savedFontSize = defaults.object(forKey: Keys.fontSize) as? Double ?? 19.0
        self.fontSize = min(max(savedFontSize, 14), 32)

        let savedLineSpacing = defaults.object(forKey: Keys.lineSpacing) as? Double ?? 10.0
        self.lineSpacing = min(max(savedLineSpacing, 4), 22)

        let savedPadding = defaults.object(forKey: Keys.horizontalPadding) as? Double ?? 20.0
        self.horizontalPadding = min(max(savedPadding, 12), 36)

        self.keepScreenAwake = defaults.object(forKey: Keys.keepScreenAwake) as? Bool ?? true

        let savedRate = defaults.object(forKey: Keys.ttsRate) as? Float ?? AVSpeechUtteranceDefaultSpeechRate
        self.ttsRate = min(max(savedRate, 0.35), 0.72)

        self.ttsVoiceIdentifier = defaults.string(forKey: Keys.ttsVoiceIdentifier) ?? ""
    }

    func toggleNightMode() {
        if theme.isDark {
            theme = lastLightTheme
        } else {
            lastLightTheme = theme
            theme = .oledBlack
        }
    }

    /// 0.5x ~ 2.0x display multiplier mapped to AVSpeechUtterance rate
    var ttsDisplayMultiplier: Double {
        let minRate = 0.35
        let maxRate = 0.72
        let normalized = (Double(ttsRate) - minRate) / (maxRate - minRate)
        return 0.5 + normalized * 1.5
    }

    func setTTSDisplayMultiplier(_ multiplier: Double) {
        let clamped = min(max(multiplier, 0.5), 2.0)
        let normalized = (clamped - 0.5) / 1.5
        ttsRate = Float(0.35 + normalized * (0.72 - 0.35))
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

import CoreText
import SwiftUI
import UIKit

/// 端末が英語でも、漢字を日本語の字形で出す。
/// 英語端末では漢字が中国語の字形になるので、日本語として組む。
enum JapaneseGlyphFont {
    static let typesettingLanguage = Locale.Language(identifier: "ja")
    static let languageIdentifier = "ja"
    static let localeIdentifier = "ja_JP"
    static let sampleKanji = ["令", "直", "骨", "週", "道", "差", "海", "草", "冷", "領"]
#if DEBUG
    static let sampleArgument = "-glyphSample"
    static var showsSample: Bool {
        ProcessInfo.processInfo.arguments.contains(sampleArgument)
    }
#endif
    static func uiFont(
        size: CGFloat,
        weight: UIFont.Weight = .regular,
        design: UIFontDescriptor.SystemDesign = .default
    ) -> UIFont {
        let base = systemFont(size: size, weight: weight, design: design)
        guard let hiragino = hiraginoFont(size: size, weight: weight) else { return base }
        let descriptor = base.fontDescriptor.addingAttributes([
            .cascadeList: [hiragino.fontDescriptor]
        ])
        return UIFont(descriptor: descriptor, size: size)
    }

    /// 文字サイズ設定に合わせて、日本語の字形を保ったまま拡大する。
    static func scaledUIFont(
        textStyle: UIFont.TextStyle,
        weight: UIFont.Weight = .regular,
        design: UIFontDescriptor.SystemDesign = .default,
        contentSizeCategory: UIContentSizeCategory? = nil
    ) -> UIFont {
        let baseSize = UIFont.preferredFont(
            forTextStyle: textStyle,
            compatibleWith: UITraitCollection(preferredContentSizeCategory: .large)
        ).pointSize
        let base = uiFont(size: baseSize, weight: weight, design: design)
        let metrics = UIFontMetrics(forTextStyle: textStyle)
        if let contentSizeCategory {
            return metrics.scaledFont(
                for: base,
                compatibleWith: UITraitCollection(preferredContentSizeCategory: contentSizeCategory)
            )
        }
        return metrics.scaledFont(for: base)
    }

    /// その文字を実際に描くフォント名。漢字ならヒラギノになる。
    static func postScriptName(drawing text: String, font: UIFont) -> String {
        let drawn = CTFontCreateForString(font as CTFont, text as CFString, CFRange(location: 0, length: text.utf16.count))
        return CTFontCopyPostScriptName(drawn) as String
    }

    static func applyChrome() {
        let tab = uiFont(size: 10, weight: .medium)
        let title = scaledUIFont(textStyle: .headline, weight: .semibold)
        let large = scaledUIFont(textStyle: .largeTitle, weight: .bold)
        let tabAttributes = chromeAttributes(font: tab)
        let navTitleAttributes = chromeAttributes(font: title)
        let largeAttributes = chromeAttributes(font: large)

        let tabAppearance = UITabBarAppearance()
        tabAppearance.configureWithDefaultBackground()
        tabAppearance.stackedLayoutAppearance.normal.titleTextAttributes = tabAttributes
        tabAppearance.stackedLayoutAppearance.selected.titleTextAttributes = tabAttributes
        tabAppearance.inlineLayoutAppearance.normal.titleTextAttributes = tabAttributes
        tabAppearance.inlineLayoutAppearance.selected.titleTextAttributes = tabAttributes
        tabAppearance.compactInlineLayoutAppearance.normal.titleTextAttributes = tabAttributes
        tabAppearance.compactInlineLayoutAppearance.selected.titleTextAttributes = tabAttributes
        UITabBar.appearance().standardAppearance = tabAppearance
        UITabBar.appearance().scrollEdgeAppearance = tabAppearance

        let nav = UINavigationBarAppearance()
        nav.configureWithDefaultBackground()
        nav.titleTextAttributes = navTitleAttributes
        nav.largeTitleTextAttributes = largeAttributes
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav
    }

    private static func chromeAttributes(font: UIFont) -> [NSAttributedString.Key: Any] {
        [
            .font: font,
            NSAttributedString.Key(kCTLanguageAttributeName as String): languageIdentifier
        ]
    }

    private static func systemFont(
        size: CGFloat,
        weight: UIFont.Weight,
        design: UIFontDescriptor.SystemDesign
    ) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        guard design != .default,
              let descriptor = base.fontDescriptor.withDesign(design) else {
            return base
        }
        return UIFont(descriptor: descriptor, size: size)
    }

    private static func hiraginoFont(size: CGFloat, weight: UIFont.Weight) -> UIFont? {
        for name in hiraginoNames(for: weight) {
            if let font = UIFont(name: name, size: size) {
                return font
            }
        }
        return nil
    }

    private static func hiraginoNames(for weight: UIFont.Weight) -> [String] {
        switch weight {
        case .ultraLight, .thin, .light, .regular:
            return ["HiraginoSans-W3", "HiraginoSans-W4"]
        case .medium:
            return ["HiraginoSans-W5", "HiraginoSans-W6", "HiraginoSans-W3"]
        default:
            return ["HiraginoSans-W6", "HiraginoSans-W7", "HiraginoSans-W5"]
        }
    }
}

extension Font {
    static func japanese(
        size: CGFloat,
        weight: Font.Weight = .regular,
        design: Font.Design = .default
    ) -> Font {
        Font(JapaneseGlyphFont.uiFont(
            size: size,
            weight: uiWeight(weight),
            design: uiDesign(design)
        ))
    }

    private static func uiWeight(_ weight: Font.Weight) -> UIFont.Weight {
        switch weight {
        case .ultraLight: return .ultraLight
        case .thin: return .thin
        case .light: return .light
        case .medium: return .medium
        case .semibold: return .semibold
        case .bold: return .bold
        case .heavy: return .heavy
        case .black: return .black
        default: return .regular
        }
    }

    private static func uiDesign(_ design: Font.Design) -> UIFontDescriptor.SystemDesign {
        switch design {
        case .rounded: return .rounded
        case .serif: return .serif
        case .monospaced: return .monospaced
        default: return .default
        }
    }
}

extension AttributedString {
    /// 漢字を日本語として組む。
    mutating func applyJapaneseLanguage() {
        self.languageIdentifier = JapaneseGlyphFont.languageIdentifier
    }
}

/// 字形確認用。Debug ビルドで起動引数 `-glyphSample` のときだけ出す。
struct JapaneseGlyphSampleStrip: View {
    var body: some View {
        #if DEBUG
        if JapaneseGlyphFont.showsSample {
            Text(JapaneseGlyphFont.sampleKanji.joined(separator: " "))
                .font(DS.FontToken.body)
                .foregroundStyle(DS.ColorToken.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("label_glyph_sample")
        }
        #endif
    }
}

extension View {
    /// ナビの見出しも、英語端末で漢字を日本語の字形にする。
    func japaneseNavigationTitle(_ title: String) -> some View {
        navigationTitle(Text(verbatim: title))
            .typesettingLanguage(JapaneseGlyphFont.typesettingLanguage)
    }
}

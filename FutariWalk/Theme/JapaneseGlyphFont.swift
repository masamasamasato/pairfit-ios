import CoreText
import SwiftUI
import UIKit

/// 端末が英語でも、漢字を日本語の字形で出す。
/// システムの漢字は英語端末だと中国語字形になるので、本文はヒラギノを使う。
enum JapaneseGlyphFont {
    static func uiFont(
        size: CGFloat,
        weight: UIFont.Weight = .regular,
        design: UIFontDescriptor.SystemDesign = .default
    ) -> UIFont {
        if design == .default, let hiragino = hiraginoFont(size: size, weight: weight) {
            return hiragino
        }
        let base = systemFont(size: size, weight: weight, design: design)
        guard let hiragino = hiraginoFont(size: size, weight: weight) else { return base }
        let descriptor = base.fontDescriptor.addingAttributes([
            .cascadeList: [hiragino.fontDescriptor]
        ])
        return UIFont(descriptor: descriptor, size: size)
    }

    /// その文字を実際に描くフォント名。漢字ならヒラギノになる。
    static func postScriptName(drawing text: String, font: UIFont) -> String {
        let drawn = CTFontCreateForString(font as CTFont, text as CFString, CFRange(location: 0, length: text.utf16.count))
        return CTFontCopyPostScriptName(drawn) as String
    }

    static func applyChrome() {
        let tab = uiFont(size: 10, weight: .medium)
        let title = uiFont(size: 17, weight: .semibold)
        let large = uiFont(size: 34, weight: .bold)

        let tabAppearance = UITabBarAppearance()
        tabAppearance.configureWithDefaultBackground()
        tabAppearance.stackedLayoutAppearance.normal.titleTextAttributes = [.font: tab]
        tabAppearance.stackedLayoutAppearance.selected.titleTextAttributes = [.font: tab]
        tabAppearance.inlineLayoutAppearance.normal.titleTextAttributes = [.font: tab]
        tabAppearance.inlineLayoutAppearance.selected.titleTextAttributes = [.font: tab]
        tabAppearance.compactInlineLayoutAppearance.normal.titleTextAttributes = [.font: tab]
        tabAppearance.compactInlineLayoutAppearance.selected.titleTextAttributes = [.font: tab]
        UITabBar.appearance().standardAppearance = tabAppearance
        UITabBar.appearance().scrollEdgeAppearance = tabAppearance

        let nav = UINavigationBarAppearance()
        nav.configureWithDefaultBackground()
        nav.titleTextAttributes = [.font: title]
        nav.largeTitleTextAttributes = [.font: large]
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav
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

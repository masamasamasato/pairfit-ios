import SwiftUI
import UIKit

/// 端末が英語でも、漢字を日本語の字形で出す。
/// 欧文はシステムフォントのまま、足りない漢字だけヒラギノへ回す。
enum JapaneseGlyphFont {
    static func uiFont(
        size: CGFloat,
        weight: UIFont.Weight = .regular,
        design: UIFontDescriptor.SystemDesign = .default
    ) -> UIFont {
        let base = systemFont(size: size, weight: weight, design: design)
        guard let hiragino = UIFont(name: hiraginoName(for: weight), size: size) else {
            return base
        }
        let descriptor = base.fontDescriptor.addingAttributes([
            .cascadeList: [hiragino.fontDescriptor]
        ])
        return UIFont(descriptor: descriptor, size: size)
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

    private static func hiraginoName(for weight: UIFont.Weight) -> String {
        switch weight {
        case .ultraLight, .thin, .light, .regular:
            return "HiraginoSans-W3"
        case .medium:
            return "HiraginoSans-W5"
        default:
            return "HiraginoSans-W6"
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

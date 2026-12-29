import SwiftUI
import UIKit

/// 既存呼び出し互換。実体は DesignSystem のトークン。
enum AppTheme {
    static let background = DS.ColorToken.surface
    static let backgroundSecondary = DS.ColorToken.canvas
    static let charcoal = DS.ColorToken.textPrimary
    static let charcoalMuted = DS.ColorToken.textSecondary
    static let sage = DS.ColorToken.sage
    static let sageDark = DS.ColorToken.sage
    static let sageSoft = DS.ColorToken.sageTint
    static let terracotta = DS.ColorToken.accent
    static let terracottaDark = DS.ColorToken.accentPressed
    static let terracottaSoft = DS.ColorToken.accentTint
    static let journeyReached = DS.ColorToken.accent
    static let journeyRemaining = DS.ColorToken.journeyRemaining
    static let cardStroke = DS.ColorToken.border
    static let hair = DS.ColorToken.textPrimary
    static let skin = Color(hex: 0xF3D2BE)

    static let sageUI = UIColor(red: 0.184, green: 0.522, blue: 0.353, alpha: 1)
    static let terracottaUI = UIColor(red: 0.851, green: 0.365, blue: 0.224, alpha: 1)
    static let charcoalUI = UIColor(red: 0.078, green: 0.078, blue: 0.086, alpha: 1)
    static let skinUI = UIColor(red: 0.953, green: 0.824, blue: 0.745, alpha: 1)
    static let shirtUI = UIColor.white
    static let hairUI = UIColor(red: 0.227, green: 0.227, blue: 0.235, alpha: 1)
    static let eyeUI = UIColor(red: 0.18, green: 0.18, blue: 0.20, alpha: 1)
    static let blushUI = UIColor(red: 0.93, green: 0.62, blue: 0.58, alpha: 1)
    static let soleUI = UIColor(red: 0.96, green: 0.93, blue: 0.90, alpha: 1)
}

struct CardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content.dsCard()
    }
}

extension View {
    func futariCard() -> some View {
        modifier(CardBackground())
    }
}

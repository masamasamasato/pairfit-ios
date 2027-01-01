import SwiftUI
import UIKit

/// Apple HIG に沿った PairFit の公式デザイントークン。
enum DS {
    enum ColorToken {
        static let canvas = Color(hex: 0xFFFFFF)
        static let surface = Color(hex: 0xFFFFFF)
        static let avatarSurface = Color(hex: 0xFFFFFF)
        /// 純白の上で行・入力欄・ピルが沈まないようにする無彩色グレー。
        static let groupedFill = Color(hex: 0xF2F2F7)
        /// 案Bの極細枠線。
        static let hairlineBorder = Color(hex: 0xE5E5EA)
        /// カード内の区切り線。
        static let separator = Color(hex: 0xEBEBF0)
        static let textPrimary = Color(hex: 0x141416)
        static let textSecondary = Color(hex: 0x5C5C66)
        static let textTertiary = Color(hex: 0x8E8E98)
        static let accent = Color(hex: 0xD95D39)
        static let accentPressed = Color(hex: 0xC04D2B)
        static let accentTint = Color(hex: 0xD95D39).opacity(0.10)
        static let sage = Color(hex: 0x2F855A)
        static let sageTint = Color(hex: 0x2F855A).opacity(0.10)
        /// ホームの自分側。テラコッタ。
        static let terracotta = Color(hex: 0xB5532A)
        static let terracottaTint = Color(hex: 0xB5532A).opacity(0.10)
        /// ホームのパートナー側。セージ。
        static let pairSage = Color(hex: 0x3A6B5C)
        static let pairSageTint = Color(hex: 0x3A6B5C).opacity(0.10)
        /// 今週の距離対決カード。
        static let battleInk = Color(hex: 0x262420)
        /// ホーム対決フォーカスカード。白地。
        static let homeSand = Color(hex: 0xFFFFFF)
        static let homeSegmentTrack = Color(hex: 0xF2F2F7)
        static let homeInk = Color(hex: 0x1E1C1A)
        static let homeMuted = Color(hex: 0x78736C)
        static let homeTerracotta = Color(hex: 0xC25934)
        static let homeSage = Color(hex: 0x3D6E5E)
        /// イメージカラーパレット。
        static let imageTerracotta = Color(hex: 0xC25934)
        static let imageSlateBlue = Color(hex: 0x3A668C)
        static let imageSage = Color(hex: 0x3D6E5E)
        static let imageRose = Color(hex: 0xB85673)
        static let imageAmber = Color(hex: 0xC4882E)
        static let imageLavender = Color(hex: 0x6B5B8E)
        static let homeGuide = Color(hex: 0x1E1C1A).opacity(0.10)
        static let border = Color(hex: 0x141416).opacity(0.06)
        static let hairline = Color(hex: 0x141416).opacity(0.08)
        static let journeyRemaining = Color(hex: 0x8E8E98)
        static let chartGrid = Color(hex: 0x141416).opacity(0.06)
        static let ink = Color(hex: 0x1C1C1E)
        static let inkMuted = Color.white.opacity(0.62)
        static let inkHairline = Color.white.opacity(0.12)
        static let slate = Color(hex: 0x6B7280)
    }

    enum Space {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let sm: CGFloat = 12
        static let md: CGFloat = 16
        static let lg: CGFloat = 24
        static let xl: CGFloat = 32
        static let screen: CGFloat = 20
    }

    enum Radius {
        static let sm: CGFloat = 10
        static let md: CGFloat = 14
        static let lg: CGFloat = 20
        static let pill: CGFloat = 999
    }

    enum FontToken {
        static let displayHero = Font.japanese(size: 36, weight: .bold)
        static let displayKPI = Font.japanese(size: 28, weight: .bold)
        static let sectionTitle = Font.japanese(size: 17, weight: .semibold)
        static let cardTitle = Font.japanese(size: 15, weight: .medium)
        static let body = Font.japanese(size: 15, weight: .regular)
        static let caption = Font.japanese(size: 12, weight: .medium)
        static let unit = Font.japanese(size: 14, weight: .regular)
    }

    enum Motion {
        static let spring = Animation.spring(response: 0.35, dampingFraction: 0.85)
    }

    enum Stroke {
        static let hairline: CGFloat = 0.5
        static let card: CGFloat = 1
        static let mapRoute: CGFloat = 4
        static let mapRouteStrong: CGFloat = 6
        static let chartLine: CGFloat = 2.5
    }

    enum Shadow {
        static let cardOpacity: Double = 0.04
        static let cardRadius: CGFloat = 12
        static let cardY: CGFloat = 4
    }

    static func continuousRect(_ radius: CGFloat) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

struct DSCardModifier: ViewModifier {
    var padding: CGFloat = DS.Space.md

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(DS.ColorToken.surface)
            .clipShape(DS.continuousRect(DS.Radius.lg))
            .overlay(
                DS.continuousRect(DS.Radius.lg)
                    .stroke(DS.ColorToken.hairlineBorder, lineWidth: DS.Stroke.card)
            )
    }
}

struct DSGlassModifier: ViewModifier {
    var material: Material = .ultraThinMaterial
    var radius: CGFloat = DS.Radius.lg

    func body(content: Content) -> some View {
        content
            .background(material)
            .clipShape(DS.continuousRect(radius))
            .overlay(
                DS.continuousRect(radius)
                    .stroke(DS.ColorToken.hairlineBorder, lineWidth: DS.Stroke.card)
            )
    }
}

extension View {
    func dsCard(padding: CGFloat = DS.Space.md) -> some View {
        modifier(DSCardModifier(padding: padding))
    }

    func dsGlass(material: Material = .ultraThinMaterial, radius: CGFloat = DS.Radius.lg) -> some View {
        modifier(DSGlassModifier(material: material, radius: radius))
    }

    func dsScreenCanvas() -> some View {
        background(DS.ColorToken.canvas.ignoresSafeArea())
            .toolbarBackground(DS.ColorToken.canvas, for: .navigationBar)
    }

    func dsHairlineCard(radius: CGFloat = DS.Radius.lg) -> some View {
        background(DS.ColorToken.surface)
            .clipShape(DS.continuousRect(radius))
            .overlay(
                DS.continuousRect(radius)
                    .stroke(DS.ColorToken.hairlineBorder, lineWidth: DS.Stroke.card)
            )
    }
}

struct DSSectionTitle: View {
    var text: String

    var body: some View {
        Text(text)
            .font(DS.FontToken.sectionTitle)
            .foregroundStyle(DS.ColorToken.textPrimary)
    }
}

struct DSKPIValue: View {
    var value: String
    var unit: String? = nil
    var font: Font = DS.FontToken.displayKPI
    var tint: Color = DS.ColorToken.textPrimary

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Space.xxs) {
            Text(value)
                .font(font)
                .monospacedDigit()
                .foregroundStyle(tint)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
            if let unit {
                Text(unit)
                    .font(DS.FontToken.unit)
                    .foregroundStyle(DS.ColorToken.textSecondary)
            }
        }
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var color: Color = DS.ColorToken.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(DS.FontToken.cardTitle)
            .foregroundStyle(.white)
            .padding(.horizontal, DS.Space.md)
            .padding(.vertical, DS.Space.sm)
            .frame(maxWidth: .infinity)
            .background(configuration.isPressed ? DS.ColorToken.accentPressed : color)
            .clipShape(DS.continuousRect(DS.Radius.md))
            .animation(DS.Motion.spring, value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(DS.FontToken.cardTitle)
            .foregroundStyle(DS.ColorToken.textPrimary)
            .padding(.horizontal, DS.Space.md)
            .padding(.vertical, DS.Space.sm)
            .frame(maxWidth: .infinity)
            .background(DS.ColorToken.accentTint.opacity(configuration.isPressed ? 0.7 : 1))
            .clipShape(DS.continuousRect(DS.Radius.md))
            .animation(DS.Motion.spring, value: configuration.isPressed)
    }
}

struct DSProgressBar: View {
    var progress: Double
    var tint: Color = DS.ColorToken.accent
    var track: Color = DS.ColorToken.hairline

    var body: some View {
        GeometryReader { proxy in
            let clamped = min(max(progress, 0), 1)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(track)
                Capsule()
                    .fill(tint)
                    .frame(width: max(DS.Space.xs, proxy.size.width * clamped))
            }
        }
        .frame(height: DS.Space.xs)
        .animation(DS.Motion.spring, value: progress)
    }
}

struct DSTrendPill: View {
    var text: String
    var tint: Color
    var fill: Color

    var body: some View {
        Text(text)
            .font(DS.FontToken.caption)
            .monospacedDigit()
            .foregroundStyle(tint)
            .padding(.horizontal, DS.Space.xs)
            .padding(.vertical, DS.Space.xxs)
            .background(fill)
            .clipShape(Capsule())
    }
}

struct DSFloatingPillButton: View {
    var title: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: DS.Space.xs) {
                Image(systemName: "plus")
                    .font(.japanese(size: 14, weight: .semibold))
                Text(title)
                    .font(DS.FontToken.cardTitle)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, DS.Space.md)
            .padding(.vertical, DS.Space.sm)
            .background(DS.ColorToken.accent)
            .clipShape(Capsule())
            .shadow(
                color: Color(hex: 0x141416).opacity(0.12),
                radius: 12,
                y: 4
            )
        }
        .buttonStyle(.plain)
    }
}

struct DSStageTrack: View {
    var current: Int
    var total: Int = 10

    var body: some View {
        HStack(spacing: DS.Space.xxs) {
            ForEach(1...total, id: \.self) { index in
                Capsule()
                    .fill(fill(for: index))
                    .frame(height: index == current ? 10 : 6)
                    .overlay {
                        if index == current {
                            Capsule()
                                .stroke(DS.ColorToken.accent.opacity(0.28), lineWidth: 3)
                                .blur(radius: 0.4)
                        }
                    }
            }
        }
        .animation(DS.Motion.spring, value: current)
        .accessibilityIdentifier("home_stage_track")
    }

    private func fill(for index: Int) -> Color {
        if index == current { return DS.ColorToken.accent }
        if index < current { return DS.ColorToken.accent.opacity(0.38) }
        return DS.ColorToken.hairline
    }
}

/// 名前だけを末尾省略し、距離・差・リードなどの続きは必ず全部見せる。
struct NamePreservingPhrase: View {
    var name: String?
    var suffix: String
    var font: Font
    var tint: Color
    var identifier: String? = nil

    var body: some View {
        HStack(spacing: 0) {
            if let name, !name.isEmpty {
                Text(name)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Text(suffix)
                .layoutPriority(1)
                .fixedSize(horizontal: true, vertical: false)
        }
        .font(font)
        .monospacedDigit()
        .foregroundStyle(tint)
        .frame(minWidth: 0)
        .accessibilityElement(children: .combine)
        .accessibilityLabel((name ?? "") + suffix)
        .modifier(NamePreservingIdentifier(identifier: identifier))
    }
}

private struct NamePreservingIdentifier: ViewModifier {
    var identifier: String?

    func body(content: Content) -> some View {
        if let identifier {
            content.accessibilityIdentifier(identifier)
        } else {
            content
        }
    }
}

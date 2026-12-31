import SwiftUI
import UIKit

struct LeadTagPerson: Equatable {
    var name: String
    var gender: Gender
    var stage: AvatarStage
    var colorHex: UInt32
}

/// 体重・距離タブ共通のリード表示。白カプセルに顔、名前、差、単位、リードを並べる。
struct HomeLeadTag: View {
    var presentation: LeadTagPresentation
    var me: LeadTagPerson
    var partner: LeadTagPerson
    var identifier: String

    var body: some View {
        Group {
            if presentation.side == .unavailable {
                Text(LeadTagConst.unavailableLabel)
                    .font(.system(size: LeadTagConst.suffixSize))
                    .foregroundStyle(Color(hex: LeadTagConst.suffixHex))
                    .padding(.horizontal, LeadTagConst.trailingPadding)
                    .frame(height: LeadTagConst.height)
                    .background(Capsule().fill(Color(hex: LeadTagConst.fillHex)))
                    .overlay(
                        Capsule().stroke(Color(hex: LeadTagConst.tieBorderHex), lineWidth: LeadTagConst.borderWidth)
                    )
            } else {
                tagBody
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(presentation.accessibilityLabel)
        .accessibilityIdentifier(identifier)
    }

    private var tagBody: some View {
        HStack(spacing: LeadTagConst.itemSpacing) {
            faces
            if presentation.side == .tie {
                Text(LeadTagConst.tieLabel)
                    .font(.system(size: LeadTagConst.tieSize))
                    .foregroundStyle(Color(hex: LeadTagConst.suffixHex))
                    .fixedSize(horizontal: true, vertical: false)
            } else {
                Text(presentation.name ?? "")
                    .font(.system(size: LeadTagConst.nameSize, weight: .bold))
                    .foregroundStyle(Color(hex: LeadTagConst.nameHex))
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text(presentation.deltaText)
                    .font(.system(size: LeadTagConst.valueSize, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(Color(hex: valueHex))
                    .layoutPriority(1)
                    .fixedSize(horizontal: true, vertical: false)
                Text(presentation.unit)
                    .font(.system(size: LeadTagConst.unitSize, weight: .bold))
                    .foregroundStyle(Color(hex: valueHex))
                    .layoutPriority(1)
                    .fixedSize(horizontal: true, vertical: false)
                Text(LeadTagConst.leadSuffix)
                    .font(.system(size: LeadTagConst.suffixSize))
                    .foregroundStyle(Color(hex: LeadTagConst.suffixHex))
                    .layoutPriority(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
        .padding(.leading, LeadTagConst.leadingPadding)
        .padding(.trailing, LeadTagConst.trailingPadding)
        .frame(height: LeadTagConst.height)
        .background(Capsule().fill(Color(hex: LeadTagConst.fillHex)))
        .overlay(
            Capsule().stroke(borderColor, lineWidth: LeadTagConst.borderWidth)
        )
    }

    @ViewBuilder
    private var faces: some View {
        switch presentation.side {
        case .me:
            face(me)
        case .partner:
            face(partner)
        case .tie:
            HStack(spacing: -LeadTagConst.tieOverlap) {
                face(me)
                face(partner)
            }
        case .unavailable:
            EmptyView()
        }
    }

    private func face(_ person: LeadTagPerson) -> some View {
        ZStack {
            Circle().fill(Color(hex: LeadTagConst.fillHex))
            if let image = AvatarFaceCrop.faceImage(for: person.gender, stage: person.stage) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Circle().fill(Color(hex: person.colorHex))
                Text(DashboardMetrics.initial(from: person.name))
                    .font(.system(size: LeadTagConst.initialSize, weight: .bold))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: LeadTagConst.faceSide, height: LeadTagConst.faceSide)
        .clipShape(Circle())
    }

    private var leader: LeadTagPerson? {
        switch presentation.side {
        case .me: return me
        case .partner: return partner
        case .tie, .unavailable: return nil
        }
    }

    private var borderColor: Color {
        if presentation.side == .tie {
            return Color(hex: LeadTagConst.tieBorderHex)
        }
        return Color(hex: leader?.colorHex ?? LeadTagConst.tieBorderHex)
    }

    private var valueHex: UInt32 {
        LeadTagConst.valueHex(forBorder: leader?.colorHex ?? LeadTagConst.nanaBorderHex)
    }
}

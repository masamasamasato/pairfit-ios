import SwiftUI
import UIKit

struct LeadTagPerson: Equatable {
    var name: String
    var gender: Gender
    var stage: AvatarStage
    var colorHex: UInt32
}

/// 体重・距離タブ共通のリード表示。白カプセルに顔、名前、差、単位、リードを並べる。
/// 幅が足りないときは名前、さらに狭いときは「リード」も省く。読み上げは常に全文。
struct HomeLeadTag: View {
    var presentation: LeadTagPresentation
    var me: LeadTagPerson
    var partner: LeadTagPerson
    var identifier: String

    var body: some View {
        Group {
            if presentation.side == .unavailable {
                Text(LeadTagConst.unavailableLabel)
                    .font(.japanese(size: LeadTagConst.suffixSize))
                    .foregroundStyle(Color(hex: LeadTagConst.suffixHex))
                    .padding(.horizontal, LeadTagConst.trailingPadding)
                    .frame(height: LeadTagConst.height)
                    .background(Capsule().fill(Color(hex: LeadTagConst.fillHex)))
                    .overlay(
                        Capsule().stroke(Color(hex: LeadTagConst.tieBorderHex), lineWidth: LeadTagConst.borderWidth)
                    )
            } else if presentation.side == .tie {
                tagBody(showsName: false, showsSuffix: false)
            } else {
                ViewThatFits(in: .horizontal) {
                    tagBody(showsName: true, showsSuffix: true)
                    tagBody(showsName: false, showsSuffix: true)
                    tagBody(showsName: false, showsSuffix: false)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(presentation.accessibilityLabel)
        .accessibilityIdentifier(identifier)
    }

    private func tagBody(showsName: Bool, showsSuffix: Bool) -> some View {
        HStack(spacing: LeadTagConst.itemSpacing) {
            faces
            if presentation.side == .tie {
                Text(LeadTagConst.tieLabel)
                    .font(.japanese(size: LeadTagConst.tieSize))
                    .foregroundStyle(Color(hex: LeadTagConst.suffixHex))
                    .fixedSize(horizontal: true, vertical: false)
            } else {
                if showsName {
                    Text(presentation.name ?? "")
                        .font(.japanese(size: LeadTagConst.nameSize, weight: .bold))
                        .foregroundStyle(Color(hex: LeadTagConst.nameHex))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                Text(presentation.deltaText)
                    .font(.japanese(size: LeadTagConst.valueSize, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(Color(hex: valueHex))
                    .fixedSize(horizontal: true, vertical: false)
                Text(presentation.unit)
                    .font(.japanese(size: LeadTagConst.unitSize, weight: .bold))
                    .foregroundStyle(Color(hex: valueHex))
                    .fixedSize(horizontal: true, vertical: false)
                if showsSuffix {
                    Text(LeadTagConst.leadSuffix)
                        .font(.japanese(size: LeadTagConst.suffixSize))
                        .foregroundStyle(Color(hex: LeadTagConst.suffixHex))
                        .fixedSize(horizontal: true, vertical: false)
                }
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
        LeadTagFace(person: person)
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

/// 顔の切り抜きは描画の外で行い、画像が無いときだけ頭文字の円を出す。
private struct LeadTagFace: View {
    var person: LeadTagPerson
    @State private var image: UIImage?
    @State private var didLoad = false

    var body: some View {
        ZStack {
            Circle().fill(Color(hex: LeadTagConst.fillHex))
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else if didLoad {
                Circle().fill(Color(hex: LeadTagConst.valueHex(forBorder: person.colorHex)))
                Text(DashboardMetrics.initial(from: person.name))
                    .font(.japanese(size: LeadTagConst.initialSize, weight: .bold))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: LeadTagConst.faceSide, height: LeadTagConst.faceSide)
        .clipShape(Circle())
        .task(id: faceTaskID) {
            didLoad = false
            image = nil
            let gender = person.gender
            let stage = person.stage
            let loaded = await Task.detached(priority: .userInitiated) {
                AvatarFaceCrop.faceImage(for: gender, stage: stage)
            }.value
            guard !Task.isCancelled else { return }
            image = loaded
            didLoad = true
        }
    }

    private var faceTaskID: String {
        "\(person.gender.rawValue)-\(person.stage.rawValue)"
    }
}

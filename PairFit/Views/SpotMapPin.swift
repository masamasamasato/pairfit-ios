import SwiftUI

struct SpotMapPin: View {
    let spot: FavoriteSpot
    var photoStore: SpotPhotoStore = .shared

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottomTrailing) {
                pinHead
                if spot.hasPhotos || spot.hasMemo {
                    badge
                }
            }
            Triangle()
                .fill(DS.ColorToken.accent)
                .frame(width: 10, height: 7)
                .offset(y: -1)
        }
        .shadow(color: Color(hex: 0x141416).opacity(0.18), radius: 4, y: 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spot.name)
        .accessibilityHint("スポットの詳細を開く")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("pin_spot")
    }

    @ViewBuilder
    private var pinHead: some View {
        if let fileName = spot.photoFileNames.first, photoStore.image(named: fileName) != nil || SpotPhotoStore.isRemote(fileName) {
            SpotPhotoView(fileName: fileName, photoStore: photoStore)
                .frame(width: 46, height: 46)
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .stroke(Color.white, lineWidth: 2.5)
                )
                .overlay(
                    Circle()
                        .stroke(DS.ColorToken.accent, lineWidth: 1.5)
                        .padding(-1.5)
                )
        } else {
            ZStack {
                Circle()
                    .fill(DS.ColorToken.accent)
                    .frame(width: 34, height: 34)
                    .overlay(
                        Circle()
                            .stroke(Color.white, lineWidth: 2.5)
                    )
                Image(systemName: "mappin")
                    .font(.japanese(size: 13, weight: .bold))
                    .foregroundStyle(.white)
            }
        }
    }

    private var badge: some View {
        Image(systemName: spot.hasPhotos ? "photo.fill" : "text.alignleft")
            .font(.japanese(size: 8, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 16, height: 16)
            .background(DS.ColorToken.accent)
            .clipShape(Circle())
            .overlay(
                Circle()
                    .stroke(Color.white, lineWidth: 1.5)
            )
            .offset(x: 3, y: 3)
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

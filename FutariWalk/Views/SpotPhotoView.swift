import SwiftUI
import UIKit

struct SpotPhotoView: View {
    let fileName: String
    var photoStore: SpotPhotoStore = .shared

    var body: some View {
        if SpotPhotoStore.isRemote(fileName), let url = URL(string: fileName) {
            AsyncImage(url: url) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFill()
                } else {
                    DS.ColorToken.groupedFill
                }
            }
        } else if let image = photoStore.image(named: fileName) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            DS.ColorToken.groupedFill
        }
    }
}

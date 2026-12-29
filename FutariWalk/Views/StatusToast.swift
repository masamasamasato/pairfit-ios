import SwiftUI

struct StatusToastModifier: ViewModifier {
    @EnvironmentObject private var model: AppModel
    var enabled: Bool = true

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if enabled, let message = model.statusMessage {
                Text(message)
                    .font(DS.FontToken.cardTitle)
                    .padding(.horizontal, DS.Space.md)
                    .padding(.vertical, DS.Space.sm)
                    .background(DS.ColorToken.textPrimary.opacity(0.88))
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
                    .padding(.bottom, DS.Space.xl + DS.Space.md)
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                            model.statusMessage = nil
                        }
                    }
            }
        }
    }
}

extension View {
    func statusToast(enabled: Bool = true) -> some View {
        modifier(StatusToastModifier(enabled: enabled))
    }
}

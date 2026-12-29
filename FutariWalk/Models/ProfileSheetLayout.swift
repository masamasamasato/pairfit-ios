import CoreGraphics

enum ProfileSheetDetent: Equatable {
    case peek
    case expanded
}

enum ProfileSheetLayout {
    static let peekHeight: CGFloat = 112
    static let identityPeekHeight: CGFloat = 140

    static func peekHeight(showingIdentity: Bool) -> CGFloat {
        showingIdentity ? identityPeekHeight : peekHeight
    }
    static let handleTapSlop: CGFloat = 8
    static let snapDistance: CGFloat = 48
    static let snapPrediction: CGFloat = 96

    static func expandedHeight(availableHeight: CGFloat) -> CGFloat {
        let proposed = availableHeight * 0.52
        let minimum: CGFloat = 340
        let maximum = max(availableHeight - 24, peekHeight)
        return min(max(proposed, minimum), maximum)
    }

    static func avatarSide(
        screenHeight: CGFloat,
        stageWidth: CGFloat,
        stageHeight: CGFloat,
        peekHeight: CGFloat = peekHeight
    ) -> CGFloat {
        let target = screenHeight * 0.60
        let heightLimit = max(stageHeight - peekHeight - 8, 240)
        return min(max(target, 280), heightLimit)
    }

    static func liveHeight(
        detent: ProfileSheetDetent,
        dragTranslation: CGFloat,
        peekHeight: CGFloat = peekHeight,
        expandedHeight: CGFloat
    ) -> CGFloat {
        let base = detent == .expanded ? expandedHeight : peekHeight
        return min(max(base - dragTranslation, peekHeight), expandedHeight)
    }

    static func progress(height: CGFloat, peekHeight: CGFloat = peekHeight, expandedHeight: CGFloat) -> CGFloat {
        let span = expandedHeight - peekHeight
        guard span > 0 else { return 0 }
        return min(max((height - peekHeight) / span, 0), 1)
    }

    static func snap(
        from detent: ProfileSheetDetent,
        translation: CGFloat,
        predictedTranslation: CGFloat
    ) -> ProfileSheetDetent {
        switch detent {
        case .peek:
            if translation <= -snapDistance || predictedTranslation <= -snapPrediction {
                return .expanded
            }
            return .peek
        case .expanded:
            if translation >= snapDistance || predictedTranslation >= snapPrediction {
                return .peek
            }
            return .expanded
        }
    }

    static func toggled(_ detent: ProfileSheetDetent) -> ProfileSheetDetent {
        detent == .peek ? .expanded : .peek
    }
}

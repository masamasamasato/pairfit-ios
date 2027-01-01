import Foundation

enum ApiFault: Swift.Error, Equatable {
    case emptyURL
    case badURL
    case badStatus(Int)
    case badBody
    case deletionInProgress
    case appleAuthorizationCodeRequired
    case deletionStillPending
    case accountDeleted
}

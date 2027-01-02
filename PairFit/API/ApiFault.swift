import Foundation

enum ApiFault: Swift.Error, Equatable {
    case emptyURL
    case badURL
    case badStatus(Int)
    case badBody
    case deletionInProgress
    case weeklyResultClosed
    case appleAuthorizationCodeRequired
    case appleAuthorizationCodeInvalid
    case appleSubjectMismatch
    case deletionStillPending
    case accountDeleted
}

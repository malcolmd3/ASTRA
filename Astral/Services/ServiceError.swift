import Foundation

enum ServiceError: LocalizedError {
    /// No network, timeout, dropped connection: the entry stays pending and is retried later.
    case offline
    case missingKey(String)
    case http(service: String, status: Int, message: String)
    case refused
    case badResponse(String)

    var isTransient: Bool {
        switch self {
        case .offline: true
        case .http(_, let status, _): status == 408 || status == 429 || status >= 500
        default: false
        }
    }

    var errorDescription: String? {
        switch self {
        case .offline: "No connection."
        case .missingKey(let name): "Add your \(name) key in Settings."
        case .http(let service, let status, let message): "\(service) error \(status): \(message)"
        case .refused: "Claude declined to write this page."
        case .badResponse(let detail): "Unexpected response: \(detail)"
        }
    }

    /// Maps URLSession errors to `.offline` when they are network problems.
    static func wrap(_ error: Error) -> Error {
        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost, .timedOut,
                 .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed,
                 .internationalRoamingOff, .dataNotAllowed:
                return ServiceError.offline
            default:
                return error
            }
        }
        return error
    }
}

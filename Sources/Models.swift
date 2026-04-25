import Foundation

struct CredentialCard: Identifiable, Codable {
    var id: String { file.name }
    let file: AuthFile
    let plan: String?
    let windows: [QuotaWindow]
    let fetchedAt: Date

    var primaryWindow: QuotaWindow? {
        windows.first(where: { $0.label == "Weekly quota" })
        ?? windows.first(where: { $0.label == "5-hour quota" })
        ?? windows.first
    }
}

struct AuthFile: Codable {
    struct TokenInfo: Codable {
        let chatgptAccountId: String?
        let planType: String?

        private enum CodingKeys: String, CodingKey {
            case chatgptAccountId = "chatgpt_account_id"
            case planType = "plan_type"
        }
    }

    let authIndex: String?
    let email: String?
    let label: String?
    let name: String
    let provider: String?
    let updatedAt: Date?
    let idToken: TokenInfo?

    private enum CodingKeys: String, CodingKey {
        case authIndex = "auth_index"
        case email
        case label
        case name
        case provider
        case updatedAt = "updated_at"
        case idToken = "id_token"
    }
}

struct QuotaWindow: Codable, Hashable {
    let label: String
    let leftPercent: Int?
    let resetAt: Date?
}

struct AuthFilesResponse: Codable {
    let files: [AuthFile]
}

struct ApiCallEnvelope: Codable {
    let statusCode: Int
    let body: String

    private enum CodingKeys: String, CodingKey {
        case statusCode = "status_code"
        case body
    }
}

struct UsagePayload: Codable {
    struct RateLimitInfo: Codable {
        struct Window: Codable {
            let usedPercent: Int?
            let limitWindowSeconds: Int?
            let resetAt: Int?

            private enum CodingKeys: String, CodingKey {
                case usedPercent = "used_percent"
                case limitWindowSeconds = "limit_window_seconds"
                case resetAt = "reset_at"
            }
        }

        let primaryWindow: Window?
        let secondaryWindow: Window?

        private enum CodingKeys: String, CodingKey {
            case primaryWindow = "primary_window"
            case secondaryWindow = "secondary_window"
        }
    }

    let planType: String?
    let rateLimit: RateLimitInfo?

    private enum CodingKeys: String, CodingKey {
        case planType = "plan_type"
        case rateLimit = "rate_limit"
    }
}

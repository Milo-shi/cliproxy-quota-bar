import Foundation

struct APIClient {
    private let config: AppConfig
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    init(config: AppConfig) {
        self.config = config
        self.decoder = JSONDecoder()
        self.decoder.dateDecodingStrategy = .iso8601
        self.encoder = JSONEncoder()
    }

    func fetchCards() async throws -> [CredentialCard] {
        let files = try await fetchAuthFiles().filter { ($0.provider ?? "").lowercased() == "codex" }
        return try await withThrowingTaskGroup(of: CredentialCard.self) { group in
            for file in files {
                group.addTask {
                    try await fetchCard(file: file)
                }
            }

            var cards: [CredentialCard] = []
            for try await card in group {
                cards.append(card)
            }
            return cards.sorted { ($0.file.email ?? $0.file.name) < ($1.file.email ?? $1.file.name) }
        }
    }

    private func fetchAuthFiles() async throws -> [AuthFile] {
        var request = URLRequest(url: config.apiBase.appending(path: "auth-files"))
        request.setValue("Bearer \(config.managementKey)", forHTTPHeaderField: "Authorization")
        let (data, _) = try await URLSession.shared.data(for: request)
        return try decoder.decode(AuthFilesResponse.self, from: data).files
    }

    private func fetchCard(file: AuthFile) async throws -> CredentialCard {
        guard let authIndex = file.authIndex, let accountId = file.idToken?.chatgptAccountId else {
            throw AppConfigError.message("Missing auth_index or account id for \(file.name)")
        }

        var request = URLRequest(url: config.apiBase.appending(path: "api-call"))
        request.httpMethod = "POST"
        request.setValue("Bearer \(config.managementKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let payload: [String: Any] = [
            "authIndex": authIndex,
            "method": "GET",
            "url": "https://chatgpt.com/backend-api/wham/usage",
            "header": [
                "Authorization": "Bearer $TOKEN$",
                "Content-Type": "application/json",
                "User-Agent": "codex_cli_rs/0.76.0 (Debian 13.0.0; x86_64) WindowsTerminal",
                "Chatgpt-Account-Id": accountId
            ]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, _) = try await URLSession.shared.data(for: request)
        let envelope = try decoder.decode(ApiCallEnvelope.self, from: data)
        guard envelope.statusCode == 200 else {
            throw AppConfigError.message("Quota request failed for \(file.name)")
        }

        let usageData = Data(envelope.body.utf8)
        let usage = try decoder.decode(UsagePayload.self, from: usageData)
        let windows = buildWindows(from: usage)

        return CredentialCard(
            file: file,
            plan: usage.planType ?? file.idToken?.planType,
            windows: windows,
            fetchedAt: Date()
        )
    }

    private func buildWindows(from usage: UsagePayload) -> [QuotaWindow] {
        var result: [QuotaWindow] = []
        if let primary = usage.rateLimit?.primaryWindow {
            result.append(makeWindow(primary, fallbackLabel: "Weekly quota"))
        }
        if let secondary = usage.rateLimit?.secondaryWindow {
            result.append(makeWindow(secondary, fallbackLabel: "5-hour quota"))
        }
        return result
    }

    private func makeWindow(_ window: UsagePayload.RateLimitInfo.Window, fallbackLabel: String) -> QuotaWindow {
        let used = window.usedPercent ?? 0
        let left = max(0, min(100, 100 - used))
        let label: String
        switch window.limitWindowSeconds {
        case 18_000:
            label = "5-hour quota"
        case 604_800:
            label = "Weekly quota"
        default:
            label = fallbackLabel
        }

        let resetAt = window.resetAt.map { Date(timeIntervalSince1970: TimeInterval($0)) }
        return QuotaWindow(label: label, leftPercent: left, resetAt: resetAt)
    }
}

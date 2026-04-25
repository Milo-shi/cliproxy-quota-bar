import Foundation

struct AppConfig {
    let apiBase: URL
    let managementURL: URL
    let managementKey: String
    let fileURL: URL

    static func load() throws -> AppConfig {
        let envURL = fileURL()

        guard let text = try? String(contentsOf: envURL) else {
            throw AppConfigError.message("Missing config file: \(envURL.path)")
        }

        let values = parseEnv(text)
        guard let apiBaseRaw = values["CLIPROXY_API_BASE"], let apiBase = URL(string: apiBaseRaw) else {
            throw AppConfigError.message("Missing CLIPROXY_API_BASE")
        }
        guard let managementURLRaw = values["CLIPROXY_MANAGEMENT_URL"], let managementURL = URL(string: managementURLRaw) else {
            throw AppConfigError.message("Missing CLIPROXY_MANAGEMENT_URL")
        }
        guard let key = values["CLIPROXY_MANAGEMENT_KEY"], !key.isEmpty else {
            throw AppConfigError.message("Missing CLIPROXY_MANAGEMENT_KEY")
        }

        return AppConfig(apiBase: apiBase, managementURL: managementURL, managementKey: key, fileURL: envURL)
    }

    static func fileURL() -> URL {
        configDirectoryURL()
            .appending(path: ".cliproxy-swiftbar.env")
            .standardizedFileURL
    }

    static func configDirectoryURL() -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        let baseURL = appSupport ?? URL(fileURLWithPath: NSHomeDirectory()).appending(path: "Library/Application Support")
        return baseURL
            .appending(path: "QuotaBarApp")
            .standardizedFileURL
    }

    static func save(form: AppConfigForm) throws {
        try FileManager.default.createDirectory(
            at: configDirectoryURL(),
            withIntermediateDirectories: true
        )

        let lines = [
            "CLIPROXY_MANAGEMENT_KEY=\(form.managementKey)",
            "CLIPROXY_API_BASE=\(form.apiBase)",
            "CLIPROXY_MANAGEMENT_URL=\(form.managementURL)",
            "CLIPROXY_QUOTA_PROVIDER=\(form.provider)",
            "CLIPROXY_INCLUDE_DISABLED=\(form.includeDisabled ? "true" : "false")",
            "CLIPROXY_TIMEOUT_MS=\(form.timeoutMilliseconds)"
        ]
        try lines.joined(separator: "\n").appending("\n").write(to: fileURL(), atomically: true, encoding: .utf8)
    }

    private static func parseEnv(_ text: String) -> [String: String] {
        var result: [String: String] = [:]
        for rawLine in text.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            guard let index = line.firstIndex(of: "=") else { continue }
            let key = String(line[..<index]).trimmingCharacters(in: .whitespaces)
            var value = String(line[line.index(after: index)...]).trimmingCharacters(in: .whitespaces)
            if (value.hasPrefix("\"") && value.hasSuffix("\"")) || (value.hasPrefix("'") && value.hasSuffix("'")) {
                value = String(value.dropFirst().dropLast())
            }
            result[key] = value
        }
        return result
    }
}

struct AppConfigForm {
    var managementKey: String = ""
    var apiBase: String = "http://localhost:8317/v0/management"
    var managementURL: String = "http://localhost:8317/management.html#/"
    var provider: String = "codex"
    var includeDisabled: Bool = false
    var timeoutMilliseconds: String = "12000"
}

enum AppConfigError: LocalizedError {
    case message(String)

    var errorDescription: String? {
        switch self {
        case .message(let value):
            return value
        }
    }
}

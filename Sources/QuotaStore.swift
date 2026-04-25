import Foundation
import SwiftUI

enum SortField: String {
    case quota
    case refreshDate
}

@MainActor
final class QuotaStore: ObservableObject {
    @Published private(set) var cards: [CredentialCard] = []
    @Published private(set) var isLoading = false
    @Published private(set) var secondsUntilRefresh: Int = 0
    @Published var errorMessage: String?
    @Published var configForm = AppConfigForm()
    @Published var configSaveMessage: String?
    @AppStorage("refreshIntervalSeconds") var refreshIntervalSeconds: Double = 600
    @AppStorage("sortField") private var sortFieldRawValue: String = SortField.quota.rawValue
    @AppStorage("sortDescending") var sortDescending: Bool = false

    private var config: AppConfig?
    private var timerTask: Task<Void, Never>?
    private var nextRefreshDate = Date()

    init() {
        reloadConfig()
        resetRefreshSchedule()
        startTimer()
        Task { await refresh(force: true) }
    }

    deinit {
        timerTask?.cancel()
    }

    private var averagePercent: Int? {
        let percents = cards.compactMap(\.primaryWindow?.leftPercent)
        guard !percents.isEmpty else { return nil }
        return Int(round(Double(percents.reduce(0, +)) / Double(percents.count)))
    }

    var menuBarTitle: String {
        if let average = averagePercent {
            return "\(average)%"
        }
        return "Quota"
    }

    var menuBarSymbol: String {
        "chart.pie.fill"
    }

    var hasValidConfig: Bool {
        config != nil
    }

    var configFilePath: String {
        AppConfig.fileURL().path
    }

    var sortField: SortField {
        get { SortField(rawValue: sortFieldRawValue) ?? .quota }
        set { sortFieldRawValue = newValue.rawValue }
    }

    var dangerCount: Int {
        cards.filter { ($0.primaryWindow?.leftPercent ?? 101) < 30 }.count
    }

    var warningCount: Int {
        cards.filter {
            let percent = $0.primaryWindow?.leftPercent ?? 101
            return percent >= 30 && percent < 70
        }.count
    }

    var healthyCount: Int {
        cards.filter { ($0.primaryWindow?.leftPercent ?? -1) >= 70 }.count
    }

    var totalCount: Int {
        cards.count
    }

    func ratioText(for count: Int) -> String {
        guard totalCount > 0 else { return "0%" }
        let ratio = Int(round((Double(count) / Double(totalCount)) * 100))
        return "\(ratio)%"
    }

    var countdownText: String {
        let total = max(0, secondsUntilRefresh)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 {
            return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%02d:%02d", minutes, seconds)
    }

    func refresh(force: Bool = false, resetSchedule: Bool = true) async {
        guard !isLoading else { return }
        guard let config else { return }
        if resetSchedule {
            resetRefreshSchedule()
        }
        isLoading = true
        defer { isLoading = false }

        do {
            let client = APIClient(config: config)
            cards = try await client.fetchCards()
            applySort()
            errorMessage = nil
        } catch {
            if force || cards.isEmpty {
                errorMessage = error.localizedDescription
            }
        }
    }

    func updateRefreshInterval(to value: Double) {
        refreshIntervalSeconds = value
        resetRefreshSchedule()
        startTimer()
        Task { await refresh(force: true, resetSchedule: true) }
    }

    func updateSort(field: SortField) {
        if sortField == field {
            sortDescending.toggle()
        } else {
            sortField = field
            sortDescending = false
        }
        applySort()
    }

    func reloadConfig() {
        do {
            self.config = try AppConfig.load()
            self.errorMessage = nil
            self.configSaveMessage = nil
            resetRefreshSchedule()
            loadFormFromDisk()
        } catch {
            self.config = nil
            self.errorMessage = error.localizedDescription
            if FileManager.default.fileExists(atPath: AppConfig.fileURL().path) {
                loadFormFromDisk()
            }
        }
    }

    func saveConfig() {
        do {
            try AppConfig.save(form: configForm)
            reloadConfig()
            configSaveMessage = "Configuration saved to \(configFilePath)"
            Task { await refresh(force: true) }
        } catch {
            configSaveMessage = error.localizedDescription
        }
    }

    private func loadFormFromDisk() {
        let fileURL = AppConfig.fileURL()
        guard let text = try? String(contentsOf: fileURL) else { return }
        var form = AppConfigForm()
        for rawLine in text.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix("#"), let index = line.firstIndex(of: "=") else { continue }
            let key = String(line[..<index])
            let value = String(line[line.index(after: index)...])
            switch key {
            case "CLIPROXY_MANAGEMENT_KEY": form.managementKey = value
            case "CLIPROXY_API_BASE": form.apiBase = value
            case "CLIPROXY_MANAGEMENT_URL": form.managementURL = value
            case "CLIPROXY_QUOTA_PROVIDER": form.provider = value
            case "CLIPROXY_INCLUDE_DISABLED": form.includeDisabled = value.lowercased() == "true"
            case "CLIPROXY_TIMEOUT_MS": form.timeoutMilliseconds = value
            default: break
            }
        }
        configForm = form
    }

    private func applySort() {
        cards.sort { lhs, rhs in
            let orderedAscending: Bool
            switch sortField {
            case .quota:
                let left = lhs.primaryWindow?.leftPercent ?? 101
                let right = rhs.primaryWindow?.leftPercent ?? 101
                if left == right {
                    orderedAscending = (lhs.file.email ?? lhs.file.name) < (rhs.file.email ?? rhs.file.name)
                } else {
                    orderedAscending = left < right
                }
            case .refreshDate:
                let left = lhs.file.updatedAt ?? .distantPast
                let right = rhs.file.updatedAt ?? .distantPast
                if left == right {
                    orderedAscending = (lhs.file.email ?? lhs.file.name) < (rhs.file.email ?? rhs.file.name)
                } else {
                    orderedAscending = left < right
                }
            }
            return sortDescending ? !orderedAscending : orderedAscending
        }
    }

    private func startTimer() {
        timerTask?.cancel()
        timerTask = Task {
            while !Task.isCancelled {
                updateCountdown()
                if Date() >= nextRefreshDate {
                    await refresh(resetSchedule: true)
                }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }

    private func resetRefreshSchedule() {
        nextRefreshDate = Date().addingTimeInterval(max(30, refreshIntervalSeconds))
        updateCountdown()
    }

    private func updateCountdown() {
        secondsUntilRefresh = max(0, Int(ceil(nextRefreshDate.timeIntervalSinceNow)))
    }
}

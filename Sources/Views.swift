import AppKit
import SwiftUI

struct DashboardView: View {
    @ObservedObject var store: QuotaStore
    @State private var showingSettings = false

    var body: some View {
        VStack(spacing: 0) {
            header
            content
        }
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.14, green: 0.13, blue: 0.12),
                    Color(red: 0.09, green: 0.09, blue: 0.10)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    private var header: some View {
        HStack {
            if showingSettings {
                Button {
                    showingSettings = false
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white.opacity(0.94))
                        .frame(width: 30, height: 30)
                        .background(Color.white.opacity(0.08), in: Circle())
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Connection Settings")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.white)
                    Text("Edit local dashboard config")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.54))
                }

                Spacer()
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Codex Quota")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.white)
                    Text(currentSortLabel)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.54))
                }
                Spacer()
                HStack(spacing: 8) {
                    sortIconButton(
                        systemName: "line.3.horizontal.decrease.circle",
                        active: store.sortField == .quota,
                        descending: store.sortField == .quota ? store.sortDescending : false
                    ) {
                        store.updateSort(field: .quota)
                    }
                    sortIconButton(
                        systemName: "clock.arrow.circlepath",
                        active: store.sortField == .refreshDate,
                        descending: store.sortField == .refreshDate ? store.sortDescending : false
                    ) {
                        store.updateSort(field: .refreshDate)
                    }
                }
                Button {
                    showingSettings = true
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(Color.white.opacity(0.08), in: Circle())
                }
                .buttonStyle(.plain)
                Button {
                    Task { await store.refresh(force: true) }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(Color.white.opacity(0.12), in: Circle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 18)
        .padding(.bottom, 12)
    }

    @ViewBuilder
    private var content: some View {
        if showingSettings {
            SettingsView(store: store)
        } else if !store.hasValidConfig {
            ScrollView {
                ConfigSetupView(store: store, inline: true)
                    .padding(12)
            }
        } else if let errorMessage = store.errorMessage, store.cards.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Unable to load data")
                    .font(.headline)
                    .foregroundStyle(.white)
                Text(errorMessage)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                Button {
                    showingSettings = true
                } label: {
                    Text("Open Settings")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(20)
        } else {
            ScrollView {
                LazyVStack(spacing: 8) {
                    refreshControls
                    overviewBar
                    ForEach(store.cards) { card in
                        CredentialCardView(card: card, isLoading: store.isLoading)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 12)
            }
        }
    }

    private var refreshControls: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Refresh interval")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))
                Text("Next refresh in \(store.countdownText)")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.54))
            }
            .frame(width: 110, alignment: .leading)

            Picker("", selection: Binding(
                get: { store.refreshIntervalSeconds },
                set: { store.updateRefreshInterval(to: $0) }
            )) {
                Text("5m").tag(300.0)
                Text("10m").tag(600.0)
                Text("15m").tag(900.0)
                Text("30m").tag(1800.0)
                Text("60m").tag(3600.0)
            }
            .pickerStyle(.segmented)
            .colorScheme(.dark)
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(0.055))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.white.opacity(0.07), lineWidth: 1)
                )
        )
    }

    private var currentSortLabel: String {
        let name = switch store.sortField {
        case .quota: "Sort: quota"
        case .refreshDate: "Sort: refresh"
        }
        let direction = store.sortDescending ? "desc" : "asc"
        return "\(name) · \(direction)"
    }

    private var overviewBar: some View {
        HStack(spacing: 8) {
            overviewPill(title: "Low", count: store.dangerCount, color: Color(red: 0.96, green: 0.42, blue: 0.28))
            overviewPill(title: "Mid", count: store.warningCount, color: Color(red: 0.94, green: 0.66, blue: 0.18))
            overviewPill(title: "High", count: store.healthyCount, color: Color(red: 0.12, green: 0.78, blue: 0.50))
        }
    }

    private func overviewPill(title: String, count: Int, color: Color) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white.opacity(0.72))
            Spacer(minLength: 4)
            HStack(spacing: 8) {
                Text("\(count)")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.96))
                Text(store.ratioText(for: count))
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.62))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.82)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(color.opacity(0.16))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(color.opacity(0.32), lineWidth: 1)
                )
        )
    }

    private func sortIconButton(systemName: String, active: Bool, descending: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack(alignment: .topTrailing) {
                Image(systemName: systemName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(active ? .white : Color.white.opacity(0.68))
                if active {
                    Image(systemName: descending ? "arrow.down" : "arrow.up")
                        .font(.system(size: 7, weight: .bold))
                        .foregroundStyle(.white.opacity(0.95))
                        .offset(x: 6, y: -4)
                }
            }
            .frame(width: 30, height: 30)
            .background(
                Circle()
                    .fill(active ? Color.white.opacity(0.17) : Color.white.opacity(0.05))
                    .overlay(
                        Circle()
                            .stroke(Color.white.opacity(active ? 0.26 : 0.08), lineWidth: active ? 1.2 : 1)
                    )
            )
            .shadow(color: active ? Color.white.opacity(0.06) : .clear, radius: 5, x: 0, y: 1)
        }
        .buttonStyle(.plain)
    }
}

struct CredentialCardView: View {
    let card: CredentialCard
    let isLoading: Bool
    @State private var loadingOffset: CGFloat = -0.9

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                miniBadge
                VStack(alignment: .leading, spacing: 3) {
                    Text(compactTitle)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.98))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(summaryLine)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.62))
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(primaryPercentText)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(statusColor)
                    if let resetAt = card.primaryWindow?.resetAt {
                        Text(compactReset(resetAt))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.50))
                    }
                }
            }

            compactQuotaBar
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            surfaceTone.opacity(0.22),
                            Color.white.opacity(0.035)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(borderTone, lineWidth: 1)
                )
        )
        .shadow(color: .black.opacity(0.18), radius: 10, x: 0, y: 4)
    }

    private var compactTitle: String {
        card.file.email ?? card.file.label ?? card.file.name
    }

    private var displayPlan: String {
        (card.plan ?? "Unknown").capitalized
    }

    private var primaryPercentValue: Int {
        card.primaryWindow?.leftPercent ?? 0
    }

    private var primaryPercentText: String {
        "\(primaryPercentValue)%"
    }

    private var summaryLine: String {
        var parts: [String] = [displayPlan]
        if let window = card.primaryWindow?.label {
            parts.append(window)
        }
        if let extraWindow = card.windows.dropFirst().first?.label {
            parts.append("+ \(extraWindow)")
        }
        return parts.joined(separator: "  ·  ")
    }

    private var statusColor: Color {
        switch primaryPercentValue {
        case ..<30: return Color(red: 0.99, green: 0.55, blue: 0.35)
        case ..<70: return Color(red: 0.97, green: 0.77, blue: 0.32)
        default: return Color(red: 0.14, green: 0.86, blue: 0.55)
        }
    }

    private var surfaceTone: Color {
        switch primaryPercentValue {
        case ..<30: return Color(red: 0.76, green: 0.24, blue: 0.14)
        case ..<70: return Color(red: 0.65, green: 0.43, blue: 0.10)
        default: return Color(red: 0.08, green: 0.42, blue: 0.26)
        }
    }

    private var borderTone: Color {
        switch primaryPercentValue {
        case ..<30: return Color(red: 0.94, green: 0.43, blue: 0.28).opacity(0.50)
        case ..<70: return Color(red: 0.94, green: 0.72, blue: 0.20).opacity(0.38)
        default: return Color(red: 0.18, green: 0.90, blue: 0.58).opacity(0.26)
        }
    }

    private var miniBadge: some View {
        Text("Codex")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.white.opacity(0.96))
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(
                LinearGradient(
                    colors: [
                        Color(red: 0.31, green: 0.24, blue: 0.87),
                        Color(red: 0.23, green: 0.20, blue: 0.73)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                in: Capsule()
            )
    }

    private func compactReset(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MM/dd HH:mm"
        return formatter.string(from: date)
    }

    private var compactQuotaBar: some View {
        VStack(alignment: .leading, spacing: 0) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.06))
                    if isLoading {
                        Capsule()
                            .fill(Color.white.opacity(0.08))
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.06),
                                        Color.white.opacity(0.42),
                                        Color.white.opacity(0.08)
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(36, geo.size.width * 0.34))
                            .offset(x: geo.size.width * loadingOffset)
                    } else {
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: progressColors(for: primaryPercentValue),
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: geo.size.width * CGFloat(primaryPercentValue) / 100)
                    }
                }
            }
            .frame(height: 7)
            .clipped()
            .onAppear {
                if isLoading {
                    startLoadingAnimation()
                }
            }
            .onChange(of: isLoading) { _, newValue in
                if newValue {
                    startLoadingAnimation()
                } else {
                    loadingOffset = -0.9
                }
            }
        }
    }

    private func progressColors(for percent: Int) -> [Color] {
        switch percent {
        case ..<30:
            return [Color(red: 0.98, green: 0.47, blue: 0.34), Color(red: 0.90, green: 0.29, blue: 0.25)]
        case ..<70:
            return [Color(red: 0.95, green: 0.72, blue: 0.24), Color(red: 0.86, green: 0.56, blue: 0.12)]
        default:
            return [Color(red: 0.11, green: 0.86, blue: 0.64), Color(red: 0.04, green: 0.72, blue: 0.49)]
        }
    }

    private func startLoadingAnimation() {
        loadingOffset = -0.9
        withAnimation(.linear(duration: 1.05).repeatForever(autoreverses: false)) {
            loadingOffset = 1.15
        }
    }
}

struct SettingsView: View {
    @ObservedObject var store: QuotaStore

    var body: some View {
        ScrollView {
            ConfigSetupView(store: store, inline: false)
                .padding(.horizontal, 20)
                .padding(.top, 26)
                .padding(.bottom, 30)
        }
        .scrollIndicators(.hidden)
    }
}

struct ConfigSetupView: View {
    @ObservedObject var store: QuotaStore
    let inline: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if inline {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Set up dashboard")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white)
                    Text("Create the local config file to connect QuotaBarApp to your CLIProxyAPI instance.")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.white.opacity(0.62))
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Config file")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.72))
                HStack(spacing: 10) {
                    Text(store.configFilePath)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(Color.white.opacity(0.90))
                        .lineLimit(1)
                        .truncationMode(.head)
                        .textSelection(.enabled)

                    Button {
                        NSWorkspace.shared.activateFileViewerSelecting([AppConfig.configDirectoryURL()])
                    } label: {
                        Image(systemName: "folder")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help("Open config folder")
                }
                Text("This path is the same when running from source and after packaging as an app.")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.white.opacity(0.56))
            }

            Group {
                labeledField(
                    "Management key",
                    text: $store.configForm.managementKey,
                    secure: true,
                    description: "CLIProxyAPI 管理接口鉴权密钥。必须与服务端的 CLIPROXY_MANAGEMENT_KEY 保持一致。",
                    placeholder: "例如：your-secret-key",
                    defaultValue: "无默认值，必填"
                )
                labeledField(
                    "API base",
                    text: $store.configForm.apiBase,
                    description: "管理 API 基地址。通常指向本地 CLIProxyAPI 的 management 接口。",
                    placeholder: "http://localhost:8317/v0/management",
                    defaultValue: "http://localhost:8317/v0/management"
                )
                labeledField(
                    "Management URL",
                    text: $store.configForm.managementURL,
                    description: "网页管理面板地址，用于后续扩展跳转或辅助展示。",
                    placeholder: "http://localhost:8317/management.html#/",
                    defaultValue: "http://localhost:8317/management.html#/"
                )
                HStack(spacing: 12) {
                    labeledField(
                        "Provider",
                        text: $store.configForm.provider,
                        description: "配额提供方标识。当前你的场景通常使用 codex。",
                        placeholder: "codex",
                        defaultValue: "codex"
                    )
                    labeledField(
                        "Timeout ms",
                        text: $store.configForm.timeoutMilliseconds,
                        description: "请求超时时间，单位毫秒。",
                        placeholder: "12000",
                        defaultValue: "12000"
                    )
                }
                VStack(alignment: .leading, spacing: 7) {
                    Toggle(isOn: $store.configForm.includeDisabled) {
                        Text("Include disabled credentials")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white.opacity(0.90))
                    }
                    .toggleStyle(.switch)

                    Text("是否把已禁用凭证也加入配额列表。默认值：false")
                        .font(.system(size: 11))
                        .foregroundStyle(Color.white.opacity(0.56))
                }
            }

            HStack(spacing: 10) {
                Spacer()

                if !inline {
                    Button("Save") {
                        store.saveConfig()
                    }
                    .buttonStyle(.borderedProminent)
                }
            }

            if let message = store.configSaveMessage ?? store.errorMessage {
                Text(message)
                    .font(.system(size: 11))
                    .foregroundStyle(Color.white.opacity(0.6))
                    .textSelection(.enabled)
            }
        }
        .padding(inline ? 16 : 0)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(inline ? Color.white.opacity(0.05) : .clear)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(inline ? Color.white.opacity(0.08) : .clear, lineWidth: 1)
                )
        )
    }

    @ViewBuilder
    private func labeledField(
        _ title: String,
        text: Binding<String>,
        secure: Bool = false,
        description: String,
        placeholder: String,
        defaultValue: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.70))
            if secure {
                SecureField(placeholder, text: text)
                    .configTextFieldStyle()
            } else {
                TextField(placeholder, text: text)
                    .configTextFieldStyle()
            }
            Text(description)
                .font(.system(size: 11))
                .foregroundStyle(Color.white.opacity(0.60))
            Text("Default: \(defaultValue)")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.48))
        }
    }
}

private extension View {
    func configTextFieldStyle() -> some View {
        self
            .textFieldStyle(.plain)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.white)
            .tint(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.black.opacity(0.28))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Color.white.opacity(0.08), lineWidth: 0.8)
                    )
            )
    }
}

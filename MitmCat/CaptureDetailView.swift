import SwiftUI

struct CaptureDetailView: View {
    enum Tab: String, CaseIterable, Identifiable {
        case overview = "Overview"
        case request = "Request"
        case response = "Response"

        var id: String { rawValue }
    }

    let capture: Capture
    @ObservedObject var store: CaptureStore

    @State private var selectedTab: Tab = .response
    @StateObject private var toast = ToastController()

    private var isFavorite: Bool {
        store.isFavorite(capture)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                summaryCard

                Picker("Section", selection: $selectedTab) {
                    ForEach(Tab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)

                switch selectedTab {
                case .overview:
                    overviewContent
                case .request:
                    requestContent
                case .response:
                    responseContent
                }
            }
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(capture.host)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                Button {
                    let added = store.toggleFavorite(capture)
                    toast.message = added ? "Added to Favorites" : "Removed from Favorites"
                    scheduleFavoriteToastDismiss()
                } label: {
                    Image(systemName: isFavorite ? "star.fill" : "star")
                        .foregroundStyle(isFavorite ? Color.orange : Color.primary)
                }
                .accessibilityLabel(isFavorite ? "Remove from Favorites" : "Add to Favorites")

                ShareLink(item: capture.detailText) {
                    Image(systemName: "square.and.arrow.up")
                }

                Menu {
                    Button(isFavorite ? "Remove from Favorites" : "Add to Favorites") {
                        let added = store.toggleFavorite(capture)
                        toast.message = added ? "Added to Favorites" : "Removed from Favorites"
                        scheduleFavoriteToastDismiss()
                    }

                    Divider()

                    Button("Copy URL") {
                        toast.copy(capture.fullURL, label: "Copied URL")
                    }

                    Button("Copy as cURL") {
                        toast.copy(capture.cURLCommand, label: "Copied cURL")
                    }

                    if !capture.respPreview.isEmpty {
                        Button("Copy Response Body") {
                            toast.copy(capture.respPreview, label: "Copied Response Body")
                        }
                    }

                    if !capture.reqPreview.isEmpty {
                        Button("Copy Request Body") {
                            toast.copy(capture.reqPreview, label: "Copied Request Body")
                        }
                    }

                    Divider()

                    Button("Copy Full Report") {
                        toast.copy(capture.detailText, label: "Copied Full Report")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .copyToast(message: $toast.message)
    }

    private func scheduleFavoriteToastDismiss() {
        let current = toast.message
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_400_000_000)
            if toast.message == current {
                toast.message = nil
            }
        }
    }

    // MARK: - Summary Card

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                MethodBadge(method: capture.method)
                StatusBadge(status: capture.status, hasError: capture.hasError)

                Text(capture.scheme.uppercased())
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(capture.isHTTPS ? Color.secondary : Color.orange)

                Spacer()

                Text(capture.compactDateTime)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            Button {
                toast.copy(capture.fullURL, label: "Copied URL")
            } label: {
                Text(capture.fullURL)
                    .font(.system(size: 12.5, design: .monospaced))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)

            HStack(spacing: 8) {
                metricCell(label: "Duration", value: capture.formattedDuration)
                metricCell(label: "Request", value: capture.formattedReqSize)
                metricCell(label: "Response", value: capture.formattedRespSize)
            }

            if let error = capture.error, !error.isEmpty {
                Text(error)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.red)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.horizontal, 16)
    }

    private func metricCell(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    // MARK: - Overview Tab

    private var overviewContent: some View {
        VStack(spacing: 14) {
            DetailCard(title: "General") {
                VStack(spacing: 0) {
                    keyValueRow("Method", capture.method)
                    Divider().padding(.leading, 14)
                    keyValueRow("Status", capture.statusLabel)
                    Divider().padding(.leading, 14)
                    keyValueRow("Scheme", capture.scheme.uppercased())
                    Divider().padding(.leading, 14)
                    keyValueRow("Host", capture.host)
                    Divider().padding(.leading, 14)
                    keyValueRow("Path", capture.path.isEmpty ? "/" : capture.path)
                    Divider().padding(.leading, 14)
                    keyValueRow("Timestamp", capture.detailedTime)
                    Divider().padding(.leading, 14)
                    keyValueRow("Duration", capture.formattedDuration)
                    Divider().padding(.leading, 14)
                    keyValueRow("Request Size", "\(capture.formattedReqSize) (\(capture.reqSize) B)")
                    Divider().padding(.leading, 14)
                    keyValueRow("Response Size", "\(capture.formattedRespSize) (\(capture.respSize) B)")
                    if let ct = capture.responseContentType {
                        Divider().padding(.leading, 14)
                        keyValueRow("Content-Type", ct)
                    }
                }
            }

            DetailCard(title: "Actions") {
                VStack(spacing: 0) {
                    actionRow(isFavorite ? "Remove from Favorites" : "Add to Favorites") {
                        let added = store.toggleFavorite(capture)
                        toast.message = added ? "Added to Favorites" : "Removed from Favorites"
                        scheduleFavoriteToastDismiss()
                    }
                    Divider().padding(.leading, 14)
                    actionRow("Copy URL") {
                        toast.copy(capture.fullURL, label: "Copied URL")
                    }
                    Divider().padding(.leading, 14)
                    actionRow("Copy as cURL") {
                        toast.copy(capture.cURLCommand, label: "Copied cURL")
                    }
                    Divider().padding(.leading, 14)
                    actionRow("Copy Full Report") {
                        toast.copy(capture.detailText, label: "Copied Full Report")
                    }
                }
            }
        }
        .padding(.horizontal, 16)
    }

    private func keyValueRow(_ key: String, _ value: String) -> some View {
        Button {
            toast.copy(value, label: "Copied \(key)")
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Text(key)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 96, alignment: .leading)
                Text(value)
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func actionRow(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.tint)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Request & Response Tabs

    private var requestContent: some View {
        VStack(spacing: 14) {
            HeadersCard(
                title: "Headers",
                headers: capture.sortedReqHeaders,
                onCopy: { text, label in toast.copy(text, label: label) }
            )

            BodyPreviewCard(
                title: "Body",
                rawBody: capture.reqPreview,
                byteCount: capture.reqSize,
                onCopy: { text, label in toast.copy(text, label: label) }
            )
        }
        .padding(.horizontal, 16)
    }

    private var responseContent: some View {
        VStack(spacing: 14) {
            BodyPreviewCard(
                title: "Body",
                rawBody: capture.respPreview,
                byteCount: capture.respSize,
                onCopy: { text, label in toast.copy(text, label: label) }
            )

            HeadersCard(
                title: "Headers",
                headers: capture.sortedRespHeaders,
                onCopy: { text, label in toast.copy(text, label: label) }
            )
        }
        .padding(.horizontal, 16)
    }
}

// MARK: - Reusable Detail Cards

private struct DetailCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

            Divider()

            content()
        }
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct HeadersCard: View {
    let title: String
    let headers: [(key: String, value: String)]
    let onCopy: (String, String) -> Void

    @State private var isExpanded = true

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 10)
                        Text(title)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .textCase(.uppercase)
                        Text("\(headers.count)")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)

                Spacer()

                if !headers.isEmpty {
                    Button("Copy") {
                        let all = headers.map { "\($0.key): \($0.value)" }.joined(separator: "\n")
                        onCopy(all, "Copied Headers")
                    }
                    .font(.caption.weight(.medium))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            if isExpanded {
                Divider()

                if headers.isEmpty {
                    Text("No headers captured")
                        .font(.subheadline)
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 18)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(headers.enumerated()), id: \.offset) { index, item in
                            Button {
                                onCopy("\(item.key): \(item.value)", "Copied \(item.key)")
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.key)
                                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(CapturePalette.adaptiveIndigo)
                                    Text(item.value)
                                        .font(.system(size: 12, design: .monospaced))
                                        .foregroundStyle(.primary)
                                        .multilineTextAlignment(.leading)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if index < headers.count - 1 {
                                Divider().padding(.leading, 14)
                            }
                        }
                    }
                }
            }
        }
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct BodyPreviewCard: View {
    let title: String
    let rawBody: String
    let byteCount: Int64
    let onCopy: (String, String) -> Void

    @State private var prettyMode = true
    @State private var wrapLines = true

    private var prettyJSONText: String? {
        Capture.prettyJSON(from: rawBody)
    }

    private var isBinary: Bool {
        Capture.isBinaryPreview(rawBody)
    }

    private var displayedText: String {
        if prettyMode, let pretty = prettyJSONText {
            return pretty
        }
        return rawBody
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Text(title)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                        .lineLimit(1)

                    Text(Capture.formatBytes(byteCount))
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if !rawBody.isEmpty {
                    if prettyJSONText != nil {
                        Button(prettyMode ? "Pretty" : "Raw") {
                            prettyMode.toggle()
                            Haptics.selection()
                        }
                        .font(.caption.weight(.medium))
                    }

                    Button(wrapLines ? "Wrap" : "No Wrap") {
                        wrapLines.toggle()
                        Haptics.selection()
                    }
                    .font(.caption.weight(.medium))

                    Button("Copy") {
                        onCopy(displayedText, "Copied Body")
                    }
                    .font(.caption.weight(.medium))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Divider()

            if rawBody.isEmpty {
                Text(byteCount > 0 ? "Body not captured" : "Empty body")
                    .font(.subheadline)
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 22)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    if isBinary {
                        Text("Binary payload (Base64 preview)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    codeBlock
                }
                .padding(12)
            }
        }
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    @ViewBuilder
    private var codeBlock: some View {
        let codeText: Text = {
            if prettyMode, let pretty = prettyJSONText {
                return Text(JSONSyntaxHighlighter.highlight(pretty))
            }
            return Text(displayedText)
        }()

        let styled = codeText
            .font(.system(size: 12, design: .monospaced))
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)

        Group {
            if wrapLines {
                styled
            } else {
                ScrollView(.horizontal, showsIndicators: true) {
                    styled
                        .fixedSize(horizontal: true, vertical: false)
                }
            }
        }
        .padding(12)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

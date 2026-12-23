import NetworkExtension
import SwiftUI

struct MainView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var store = CaptureStore()
    @StateObject private var toast = ToastController()

    private var vpnBinding: Binding<Bool> {
        Binding(
            get: { store.isEffectivelyConnected || store.tunnel.isConnectedOrConnecting },
            set: { store.setVPNEnabled($0) }
        )
    }

    var body: some View {
        NavigationStack {
            listContent
                .navigationTitle("MitmCat")
                .navigationBarTitleDisplayMode(.large)
                .searchable(
                    text: $store.searchText,
                    placement: .navigationBarDrawer(displayMode: .automatic),
                    prompt: "Filter by host, path, method, or status"
                )
                .refreshable {
                    await store.refreshCaptures()
                }
                .navigationDestination(for: Capture.self) { capture in
                    CaptureDetailView(capture: capture, store: store)
                }
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        NavigationLink {
                            HistoryView(store: store)
                        } label: {
                            Image(systemName: "clock.arrow.circlepath")
                        }
                        .accessibilityLabel("History and Favorites")
                    }
                }
                .copyToast(message: $toast.message)
                .onChange(of: scenePhase) { phase in
                    if phase == .active {
                        Task { await store.refreshCaptures() }
                    }
                }
        }
    }

    @ViewBuilder
    private var listContent: some View {
        let baseList = List {
            Section {
                proxyToggleRow

                if let error = store.tunnel.lastError, !error.isEmpty {
                    HStack(alignment: .top, spacing: 10) {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Button("Dismiss") {
                            store.tunnel.clearError()
                        }
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.red)
                        .buttonStyle(.plain)
                    }
                }
            } footer: {
                if !store.isEffectivelyConnected && store.captures.isEmpty {
                    Text("Intercepts HTTP/HTTPS traffic from apps using the system proxy.")
                }
            }

            if !store.captures.isEmpty {
                Section {
                    filterStrip
                        .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 2, trailing: 0))
                        .listRowBackground(Color.clear)
                }
            }

            Section {
                if store.filteredCaptures.isEmpty {
                    emptyStateCard
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                } else {
                    ForEach(store.filteredCaptures) { capture in
                        NavigationLink(value: capture) {
                            CaptureRowView(
                                capture: capture,
                                isFavorite: store.isFavorite(capture)
                            )
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button {
                                let added = store.toggleFavorite(capture)
                                showQuickToast(added ? "Added to Favorites" : "Removed from Favorites")
                            } label: {
                                Label(
                                    store.isFavorite(capture) ? "Unfavorite" : "Favorite",
                                    systemImage: store.isFavorite(capture) ? "star.slash" : "star.fill"
                                )
                            }
                            .tint(.orange)
                        }
                        .contextMenu {
                            Button(store.isFavorite(capture) ? "Remove from Favorites" : "Add to Favorites") {
                                let added = store.toggleFavorite(capture)
                                showQuickToast(added ? "Added to Favorites" : "Removed from Favorites")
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

                            Divider()

                            ShareLink(item: capture.detailText) {
                                Text("Share Capture")
                            }
                        }
                    }
                }
            } header: {
                if !store.captures.isEmpty || store.isEffectivelyConnected {
                    trafficSectionHeader
                }
            }
        }
        .listStyle(.insetGrouped)

        if #available(iOS 17.0, *) {
            baseList.listSectionSpacing(.compact)
        } else {
            baseList
        }
    }

    private func showQuickToast(_ text: String) {
        toast.message = text
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_400_000_000)
            if toast.message == text {
                toast.message = nil
            }
        }
    }

    // MARK: - Proxy Toggle Row

    private var proxyToggleRow: some View {
        Toggle(isOn: vpnBinding) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Capture")
                    .font(.body)
                    .foregroundStyle(.primary)

                HStack(spacing: 6) {
                    if store.isStartingVPN || store.tunnel.isTransitioning {
                        ProgressView()
                            .controlSize(.mini)
                    }
                    Text(proxySubtitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .tint(.green)
        .disabled(store.tunnel.status == .disconnecting || store.isStartingVPN)
    }

    private var proxySubtitle: String {
        if store.isEffectivelyConnected {
            return "127.0.0.1:11451"
        }
        switch store.tunnel.status {
        case .connecting, .reasserting:
            return "Connecting…"
        case .disconnecting:
            return "Disconnecting…"
        default:
            return "Stopped"
        }
    }

    // MARK: - Filter Chips

    private var filterStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(CaptureFilter.allCases) { filter in
                    let isSelected = store.selectedFilter == filter
                    let count = store.count(for: filter)

                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            store.selectedFilter = filter
                        }
                        Haptics.selection()
                    } label: {
                        HStack(spacing: 5) {
                            Text(filter.rawValue)
                                .font(.caption.weight(.semibold))
                            if count > 0 || filter == .all {
                                Text("\(count)")
                                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                    .foregroundStyle(isSelected ? Color.white.opacity(0.85) : Color.secondary)
                            }
                        }
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(
                            isSelected ? Color.accentColor : Color(.secondarySystemGroupedBackground),
                            in: Capsule()
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 2)
        }
    }

    // MARK: - Traffic Section Header

    private var trafficSectionHeader: some View {
        HStack {
            Text("Traffic")
            Spacer()
            if store.isFiltered {
                Text("\(store.filteredCaptures.count) of \(store.captures.count)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
            } else if !store.captures.isEmpty {
                Text("\(store.captures.count) · \(Capture.formatBytes(store.totalBytes))")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Empty States

    private var emptyStateCard: some View {
        VStack(spacing: 8) {
            if store.isFiltered {
                Text("No Matching Requests")
                    .font(.headline)
                Text("Try a different search query or clear your filters.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("Reset Filters") {
                    store.resetFilters()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .padding(.top, 4)
            } else if store.isEffectivelyConnected {
                Text("Listening for Traffic")
                    .font(.headline)
                Text("Open Safari or another app to inspect HTTP and HTTPS requests.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            } else {
                Text("No Captures Yet")
                    .font(.headline)
                Text("Enable Capture above to start inspecting requests.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
        .padding(.vertical, 52)
    }
}

#if DEBUG
struct MainView_Previews: PreviewProvider {
    static var previews: some View {
        MainView()
    }
}
#endif

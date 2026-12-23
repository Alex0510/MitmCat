import SwiftUI

struct HistoryView: View {
    enum Segment: String, CaseIterable, Identifiable {
        case sessions = "Sessions"
        case favorites = "Favorites"

        var id: String { rawValue }
    }

    @ObservedObject var store: CaptureStore
    @State private var selectedSegment: Segment = .sessions
    @State private var showingLogs = false
    @State private var showingClearSessionsConfirm = false
    @State private var showingClearFavoritesConfirm = false
    @StateObject private var toast = ToastController()

    var body: some View {
        listContent
            .navigationTitle("History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button("Proxy Logs") {
                            showingLogs = true
                        }

                        Divider()

                        if selectedSegment == .sessions {
                            Button("Clear All Sessions", role: .destructive) {
                                showingClearSessionsConfirm = true
                            }
                            .disabled(store.sessions.isEmpty)
                        } else {
                            Button("Clear All Favorites", role: .destructive) {
                                showingClearFavoritesConfirm = true
                            }
                            .disabled(store.favorites.isEmpty)
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .confirmationDialog(
                "Clear all capture sessions?",
                isPresented: $showingClearSessionsConfirm,
                titleVisibility: .visible
            ) {
                Button("Clear \(store.sessions.count) Sessions", role: .destructive) {
                    Task { await store.clearAllSessions() }
                }
                Button("Cancel", role: .cancel) {}
            }
            .confirmationDialog(
                "Clear all favorite requests?",
                isPresented: $showingClearFavoritesConfirm,
                titleVisibility: .visible
            ) {
                Button("Clear \(store.favorites.count) Favorites", role: .destructive) {
                    store.clearAllFavorites()
                }
                Button("Cancel", role: .cancel) {}
            }
            .sheet(isPresented: $showingLogs) {
                ProxyLogView(store: store)
            }
            .copyToast(message: $toast.message)
    }

    @ViewBuilder
    private var listContent: some View {
        let baseList = List {
            Section {
                Picker("View", selection: $selectedSegment) {
                    Text("Sessions (\(store.sessions.count))").tag(Segment.sessions)
                    Text("Favorites (\(store.favorites.count))").tag(Segment.favorites)
                }
                .pickerStyle(.segmented)
                .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                .listRowBackground(Color.clear)
            }

            switch selectedSegment {
            case .sessions:
                sessionsSection
            case .favorites:
                favoritesSection
            }
        }
        .listStyle(.insetGrouped)

        if #available(iOS 17.0, *) {
            baseList.listSectionSpacing(.compact)
        } else {
            baseList
        }
    }

    @ViewBuilder
    private var sessionsSection: some View {
        if store.sessions.isEmpty {
            Section {
                VStack(spacing: 8) {
                    Text("No Sessions Yet")
                        .font(.headline)
                    Text("Each capture session is automatically saved with its exact date and time.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 24)
                .padding(.vertical, 48)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
        } else {
            Section {
                ForEach(store.sessions) { session in
                    NavigationLink {
                        SessionDetailView(sessionID: session.id, store: store)
                    } label: {
                        SessionRowView(
                            session: session,
                            isActive: session.id == store.activeSessionID
                        )
                    }
                }
                .onDelete { offsets in
                    store.deleteSessions(at: offsets)
                }
            } footer: {
                Text("Swipe left on a session to delete it.")
            }
        }
    }

    @ViewBuilder
    private var favoritesSection: some View {
        if store.favorites.isEmpty {
            Section {
                VStack(spacing: 8) {
                    Text("No Favorites Yet")
                        .font(.headline)
                    Text("Star any request from the list or detail screen to save it here.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 24)
                .padding(.vertical, 48)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
        } else {
            Section {
                ForEach(store.favorites) { item in
                    NavigationLink {
                        CaptureDetailView(capture: item.capture, store: store)
                    } label: {
                        CaptureRowView(
                            capture: item.capture,
                            isFavorite: true,
                            showDate: true
                        )
                    }
                    .contextMenu {
                        Button("Remove from Favorites", role: .destructive) {
                            store.removeFavorite(item)
                        }

                        Divider()

                        Button("Copy URL") {
                            toast.copy(item.capture.fullURL, label: "Copied URL")
                        }

                        Button("Copy as cURL") {
                            toast.copy(item.capture.cURLCommand, label: "Copied cURL")
                        }
                    }
                }
                .onDelete { offsets in
                    store.removeFavorites(at: offsets)
                }
            } footer: {
                Text("Swipe left on a request to remove it from Favorites.")
            }
        }
    }
}

private struct SessionRowView: View {
    let session: CaptureSession
    let isActive: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                Text(session.formattedStartDateTime)
                    .font(.system(size: 14.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.primary)

                Spacer()

                if isActive {
                    Text("Active")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.green)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.green.opacity(0.12), in: Capsule())
                } else if let duration = session.formattedDuration {
                    Text(duration)
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 6) {
                Text("\(session.requestCount) \(session.requestCount == 1 ? "request" : "requests")")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.secondary)

                Text("·")
                    .font(.caption2)
                    .foregroundStyle(.quaternary)

                Text(Capture.formatBytes(session.totalBytes))
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.secondary)

                if session.errorCount > 0 {
                    Text("·")
                        .font(.caption2)
                        .foregroundStyle(.quaternary)

                    Text("\(session.errorCount) err")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(.red)
                }
            }
        }
        .padding(.vertical, 3)
    }
}

struct SessionDetailView: View {
    let sessionID: UUID
    @ObservedObject var store: CaptureStore
    @Environment(\.dismiss) private var dismiss

    @State private var searchText = ""
    @State private var selectedFilter: CaptureFilter = .all
    @State private var showingDeleteConfirm = false
    @StateObject private var toast = ToastController()

    private var session: CaptureSession? {
        store.sessions.first { $0.id == sessionID }
    }

    private var filteredCaptures: [Capture] {
        guard let session else { return [] }
        return session.captures.filter { capture in
            selectedFilter.matches(capture) && capture.matches(query: searchText)
        }
    }

    var body: some View {
        Group {
            if let session {
                List {
                    if !session.captures.isEmpty {
                        Section {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(CaptureFilter.allCases) { filter in
                                        let isSelected = selectedFilter == filter
                                        let count = filter == .all
                                            ? session.captures.count
                                            : session.captures.reduce(0) { $0 + (filter.matches($1) ? 1 : 0) }
                                        Button {
                                            withAnimation(.easeInOut(duration: 0.15)) {
                                                selectedFilter = filter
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
                            .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 2, trailing: 0))
                            .listRowBackground(Color.clear)
                        }
                    }

                    Section {
                        if filteredCaptures.isEmpty {
                            Text(session.captures.isEmpty ? "No requests recorded in this session." : "No matching requests.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.vertical, 32)
                                .listRowBackground(Color.clear)
                        } else {
                            ForEach(filteredCaptures) { capture in
                                NavigationLink {
                                    CaptureDetailView(capture: capture, store: store)
                                } label: {
                                    CaptureRowView(
                                        capture: capture,
                                        isFavorite: store.isFavorite(capture)
                                    )
                                }
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button {
                                        store.toggleFavorite(capture)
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
                                        store.toggleFavorite(capture)
                                    }

                                    Divider()

                                    Button("Copy URL") {
                                        toast.copy(capture.fullURL, label: "Copied URL")
                                    }

                                    Button("Copy as cURL") {
                                        toast.copy(capture.cURLCommand, label: "Copied cURL")
                                    }
                                }
                            }
                        }
                    } header: {
                        HStack {
                            Text("Traffic")
                            Spacer()
                            Text("\(filteredCaptures.count) · \(Capture.formatBytes(session.totalBytes))")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .searchable(text: $searchText, prompt: "Filter session requests")
                .navigationTitle(session.formattedCompactDateTime)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button(role: .destructive) {
                            showingDeleteConfirm = true
                        } label: {
                            Image(systemName: "trash")
                        }
                        .accessibilityLabel("Delete session")
                    }
                }
                .confirmationDialog(
                    "Delete this capture session?",
                    isPresented: $showingDeleteConfirm,
                    titleVisibility: .visible
                ) {
                    Button("Delete Session", role: .destructive) {
                        Task {
                            await store.deleteSession(session)
                            dismiss()
                        }
                    }
                    Button("Cancel", role: .cancel) {}
                }
            } else {
                Text("Session deleted")
                    .foregroundStyle(.secondary)
            }
        }
        .copyToast(message: $toast.message)
    }
}

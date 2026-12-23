import Combine
import Foundation
import NetworkExtension
import UIKit

enum CaptureFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case errors = "Errors"
    case json = "JSON"
    case https = "HTTPS"
    case get = "GET"
    case post = "POST"

    var id: String { rawValue }

    func matches(_ capture: Capture) -> Bool {
        switch self {
        case .all:
            return true
        case .errors:
            return capture.hasError
        case .json:
            return capture.isJSONResponse || capture.isJSONRequest
        case .https:
            return capture.isHTTPS
        case .get:
            return capture.method.uppercased() == "GET"
        case .post:
            return capture.method.uppercased() == "POST"
        }
    }
}

@MainActor
final class CaptureStore: ObservableObject {
    let tunnel = TunnelManager()

    @Published private(set) var captures: [Capture] = []
    @Published var searchText: String = ""
    @Published var selectedFilter: CaptureFilter = .all
    @Published var isPaused: Bool = false
    @Published private(set) var isStartingVPN: Bool = false
    @Published private(set) var proxyLog: String = ""
    @Published private(set) var isLoadingLog: Bool = false

    private var refreshTimer: Timer?
    private var cancellables: Set<AnyCancellable> = []

    init() {
        tunnel.objectWillChange
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)

        tunnel.$status
            .removeDuplicates()
            .sink { [weak self] status in
                guard let self else { return }
                if status == .connected {
                    Task { @MainActor in
                        await self.refreshCaptures()
                    }
                }
            }
            .store(in: &cancellables)

        startTimer()
    }

    deinit {
        refreshTimer?.invalidate()
    }

    var isEffectivelyConnected: Bool {
        tunnel.status == .connected
    }

    var filteredCaptures: [Capture] {
        captures.filter { capture in
            selectedFilter.matches(capture) && capture.matches(query: searchText)
        }
    }

    var errorCount: Int {
        captures.reduce(0) { $0 + ($1.hasError ? 1 : 0) }
    }

    var totalBytes: Int64 {
        captures.reduce(0) { $0 + $1.reqSize + $1.respSize }
    }

    var isFiltered: Bool {
        selectedFilter != .all || !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func count(for filter: CaptureFilter) -> Int {
        if filter == .all { return captures.count }
        return captures.reduce(0) { $0 + (filter.matches($1) ? 1 : 0) }
    }

    func resetFilters() {
        selectedFilter = .all
        searchText = ""
    }

    func togglePause() {
        isPaused.toggle()
        Haptics.selection()
        if !isPaused {
            Task { await refreshCaptures() }
        }
    }

    func toggleVPN() {
        setVPNEnabled(!(isEffectivelyConnected || tunnel.isConnectedOrConnecting))
    }

    func setVPNEnabled(_ enabled: Bool) {
        let currentlyActive = isEffectivelyConnected || tunnel.isConnectedOrConnecting
        guard enabled != currentlyActive else { return }
        Haptics.impact(.medium)
        if !enabled {
            tunnel.disconnect()
            return
        }
        isStartingVPN = true
        Task { @MainActor in
            await tunnel.connect()
            isStartingVPN = false
        }
    }

    func refreshCaptures() async {
        guard tunnel.status == .connected else { return }
        guard let data = await tunnel.sendMessage("__captures__") else { return }
        guard let decoded = try? JSONDecoder().decode([Capture].self, from: data) else {
            return
        }
        if decoded.count != captures.count || decoded.first?.id != captures.first?.id {
            captures = decoded
        }
    }

    func clearCaptures() async {
        Haptics.impact(.light)
        _ = await tunnel.sendMessage("__clear_captures__")
        captures = []
    }

    func fetchProxyLog() async {
        guard tunnel.status == .connected else {
            proxyLog = ""
            return
        }
        isLoadingLog = true
        defer { isLoadingLog = false }
        if let data = await tunnel.sendMessage("__log__") {
            proxyLog = String(decoding: data, as: UTF8.self)
        }
    }

    func clearProxyLog() async {
        Haptics.impact(.light)
        guard tunnel.status == .connected else { return }
        _ = await tunnel.sendMessage("__clear_log__")
        proxyLog = ""
    }

    private func startTimer() {
        refreshTimer?.invalidate()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.isPaused else { return }
                await self.refreshCaptures()
            }
        }
    }
}

enum Haptics {
    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.impactOccurred()
    }

    static func selection() {
        let generator = UISelectionFeedbackGenerator()
        generator.selectionChanged()
    }

    static func success() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
    }
}

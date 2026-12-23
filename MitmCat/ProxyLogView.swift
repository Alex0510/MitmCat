import SwiftUI

struct ProxyLogView: View {
    @ObservedObject var store: CaptureStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var toast = ToastController()

    var body: some View {
        NavigationStack {
            Group {
                if !store.isEffectivelyConnected {
                    VStack(spacing: 8) {
                        Text("Proxy Not Running")
                            .font(.headline)
                        Text("Start the VPN tunnel to view logs from the Packet Tunnel extension.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(.systemGroupedBackground))
                } else if store.isLoadingLog && store.proxyLog.isEmpty {
                    ProgressView("Loading logs…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color(.systemGroupedBackground))
                } else if store.proxyLog.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    VStack(spacing: 8) {
                        Text("No Proxy Logs")
                            .font(.headline)
                        Text("Log entries from the embedded Go proxy will appear here.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(.systemGroupedBackground))
                } else {
                    ScrollView([.vertical, .horizontal]) {
                        Text(store.proxyLog)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(.primary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                    }
                    .background(Color(.secondarySystemGroupedBackground))
                }
            }
            .navigationTitle("Proxy Logs")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") {
                        dismiss()
                    }
                }
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    if store.isEffectivelyConnected {
                        Button("Refresh") {
                            Task { await store.fetchProxyLog() }
                        }

                        if !store.proxyLog.isEmpty {
                            Button("Copy") {
                                toast.copy(store.proxyLog, label: "Copied Logs")
                            }

                            Button("Clear", role: .destructive) {
                                Task { await store.clearProxyLog() }
                            }
                        }
                    }
                }
            }
            .task {
                await store.fetchProxyLog()
            }
            .copyToast(message: $toast.message)
        }
    }
}

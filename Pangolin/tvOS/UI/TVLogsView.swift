import SwiftUI

/// Messages from the app and the tunnel. Newest first, unlike the other Pangolin clients, so the
/// latest one shows without scrolling through all of them with the remote.
struct TVLogsView: View {
    @ObservedObject private var store = LogStore.shared

    var body: some View {
        TVScreen(
            title: "Logs",
            subtitle: "Messages from the app and the tunnel, newest first. They stay on this Apple TV."
        ) {
            if store.entries.isEmpty {
                TVMessageCard(systemImage: "doc.text", text: "No log messages")
            } else {
                Button("Clear") { store.clear() }
                    .buttonStyle(TVPrimaryButtonStyle())

                LazyVStack(spacing: 12) {
                    ForEach(store.entries.reversed()) { entry in
                        TVInfoCard {
                            row(for: entry)
                        }
                    }
                }
            }
        }
        .onAppear { store.viewAppeared() }
        .onDisappear { store.viewDisappeared() }
    }

    private func row(for entry: LogEntry) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                Text(entry.stamp)
                    .tvSecondary()
                Text(entry.level)
                    .fontWeight(.semibold)
                    .foregroundColor(levelColor(entry.level))
            }
            .font(.caption2.monospaced())
            Text(entry.message)
                .font(.caption.monospaced())
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func levelColor(_ level: String) -> Color {
        switch level {
        case "ERROR": return .red
        case "WARN": return .orange
        default: return .gray
        }
    }
}

import SwiftUI

/// The private resources the user can reach in the current organization, searched and paged on
/// the server. Selecting one shows its address, to type into the app that will use it.
struct TVResourcesView: View {
    @ObservedObject var authManager: AuthManager
    @ObservedObject var tunnelManager: TunnelManager
    @StateObject private var model: PrivateResourcesModel

    init(authManager: AuthManager, tunnelManager: TunnelManager) {
        self.authManager = authManager
        self.tunnelManager = tunnelManager
        _model = StateObject(
            wrappedValue: PrivateResourcesModel(apiClient: authManager.apiClient) {
                [weak authManager] in
                authManager?.markSessionExpiredFromConnection()
            })
    }

    var body: some View {
        TVScreen(
            title: "Resources",
            subtitle: authManager.currentOrg.map { "What you can reach in \($0.name)." },
            isActive: tunnelManager.status == .connected
        ) {
            if authManager.sessionExpired {
                TVMessageCard(
                    systemImage: "lock.fill",
                    text: "Your session has expired. Go back to log in again.")
            } else if model.isUnsupported {
                TVMessageCard(
                    systemImage: "square.stack.3d.up.slash",
                    text: "This server can't list resources. Update Pangolin to use this.")
            } else {
                TextField("Search resources", text: $model.query)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)

                if model.resources.isEmpty {
                    emptyState
                } else {
                    list
                }
            }
        }
        .task {
            // Runs again when coming back from a resource: keep the pages already loaded then,
            // so the focus stays on the row that was opened.
            guard model.loadedQuery == nil else { return }
            model.load(
                orgId: authManager.currentOrg?.orgId, userId: authManager.currentUser?.userId)
        }
    }

    private var list: some View {
        LazyVStack(spacing: 16) {
            ForEach(model.resources) { resource in
                NavigationLink {
                    TVResourceDetailView(resource: resource, tunnelManager: tunnelManager)
                } label: {
                    TVRowLabel(
                        systemImage: PrivateResourceMode.symbol(for: resource.mode),
                        title: resource.name,
                        subtitle: resource.displayAddress,
                        value: tunnelManager.isActiveExitNode(resource) ? "In Use" : nil,
                        showsChevron: true)
                }
                .buttonStyle(TVCardButtonStyle())
                .onAppear { model.loadMoreIfNeeded(after: resource) }
            }
            if model.isLoadingMore {
                ProgressView()
                    .padding()
            }
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        if model.isLoading || model.loadedQuery == nil {
            ProgressView()
                .padding()
        } else if let error = model.errorMessage {
            TVMessageCard(systemImage: "exclamationmark.triangle.fill", text: error)
            Button("Try Again") { model.refresh() }
                .buttonStyle(TVPrimaryButtonStyle())
        } else if let query = model.loadedQuery, !query.isEmpty {
            TVMessageCard(systemImage: "magnifyingglass", text: "No results for \"\(query)\".")
        } else {
            TVMessageCard(
                systemImage: "square.stack.3d.up",
                text: "You don't have access to any private resources in this organization.")
        }
    }
}

/// One private resource: how to reach it and the sites that serve it.
private struct TVResourceDetailView: View {
    let resource: LauncherResource
    @ObservedObject var tunnelManager: TunnelManager
    @State private var isWorking = false

    var body: some View {
        TVScreen(
            title: resource.name,
            subtitle: PrivateResourceMode.label(for: resource.mode),
            isActive: tunnelManager.status == .connected
        ) {
            // Exit nodes can be chosen while disconnected, everything else needs the tunnel.
            if !resource.isExitNode, tunnelManager.status == .disconnected {
                TVMessageCard(
                    systemImage: "bolt.horizontal.circle",
                    text: "Connect to reach this resource.")
            }

            if let address = resource.displayAddress {
                TVInfoCard {
                    // Never truncated: this is what the user copies by hand into another app.
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Address")
                            .font(.caption)
                            .tvSecondary()
                        Text(address)
                            .font(.headline)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            if resource.isExitNode, resource.siteResourceId != nil {
                exitNodeButton
            }

            if !resource.labels.isEmpty {
                TVInfoCard {
                    TVRowLabel(
                        systemImage: "tag",
                        title: "Labels",
                        subtitle: resource.labels.map(\.name).joined(separator: ", "))
                }
            }

            TVSectionHeader(resource.sitesSummary)
            if resource.sites.isEmpty {
                TVMessageCard(
                    systemImage: "point.3.connected.trianglepath.dotted", text: "No sites")
            } else {
                LazyVStack(spacing: 16) {
                    ForEach(resource.sitesForDisplay) { site in
                        TVInfoCard {
                            TVRowLabel(
                                systemImage: "server.rack",
                                title: site.name,
                                value: site.online == true ? "Online" : "Offline")
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var exitNodeButton: some View {
        let isActive = tunnelManager.isActiveExitNode(resource)
        Button {
            guard !isWorking else { return }
            isWorking = true
            Task {
                await tunnelManager.toggleExitNode(resource)
                isWorking = false
            }
        } label: {
            TVRowLabel(
                systemImage: PrivateResourceMode.symbol(for: resource.mode),
                title: isActive ? "Stop Using as Exit Node" : "Use as Exit Node",
                isSelected: isActive)
        }
        .buttonStyle(TVCardButtonStyle())
        .disabled(isWorking || !tunnelManager.canChangeExitNode)

        if tunnelManager.isExitNodeLocked {
            TVFootnote("Your administrator chose the exit node for this organization.")
        }
    }
}

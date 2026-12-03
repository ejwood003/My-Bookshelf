import SwiftUI

/// Find people, answer friend requests, and read your friends' shelves. On an iPad (and a big
/// phone held sideways) the list and the selected person's shelves sit side by side; on an
/// iPhone the list comes first and the shelves slide in on top.
struct FriendsView: View {
    @Bindable var social: SocialViewModel
    @State private var selectedID: Reader.ID?

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationTitle("Friends")
                .searchable(text: $social.query, prompt: "Find a reader by username")
                #if os(iOS)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                #endif
        } detail: {
            NavigationStack {
                if let selectedID, let reader = social.reader(withID: selectedID) {
                    ReaderShelvesView(reader: reader, social: social)
                        // A new person starts from a clean slate, not the last person's shelves.
                        .id(reader.id)
                } else {
                    ContentUnavailableView(
                        "Pick a reader",
                        systemImage: "person.2",
                        description: Text("Choose a friend to read their shelves, or search for someone new.")
                    )
                }
            }
        }
        .toast($social.toast)
        // Wait a moment after the last keystroke, so typing "maria" is one search, not five.
        .task(id: social.trimmedQuery) {
            guard social.isSearching else {
                await social.search()
                return
            }
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            await social.search()
        }
        .task { await social.refresh() }
    }

    // MARK: Sidebar

    private var sidebar: some View {
        List(selection: $selectedID) {
            if social.isSearching {
                searchResults
            } else {
                if !social.trimmedQuery.isEmpty {
                    Section {
                        Text("Type at least \(SocialViewModel.minimumSearchLength) letters to search.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.inkFaint)
                    }
                }
                if !social.incomingRequests.isEmpty {
                    Section("Friend requests") {
                        ForEach(social.incomingRequests) { reader in
                            ReaderRow(reader: reader, social: social)
                                .tag(reader.id)
                        }
                    }
                }
                if !social.outgoingRequests.isEmpty {
                    Section("Sent requests") {
                        ForEach(social.outgoingRequests) { reader in
                            ReaderRow(reader: reader, social: social)
                                .tag(reader.id)
                        }
                    }
                }
                Section {
                    if social.friends.isEmpty {
                        Text(social.connectionsError == nil
                             ? "No friends yet. Search for a username to send a request."
                             : "Couldn't load your friends. Pull down to try again.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.inkFaint)
                    }
                    ForEach(social.friends) { reader in
                        ReaderRow(reader: reader, social: social)
                            .tag(reader.id)
                    }
                } header: {
                    HStack(spacing: 8) {
                        Text("Friends")
                        if social.isRefreshing { ProgressView().controlSize(.small) }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.pageBackground)
        .refreshable { await social.refresh() }
    }

    @ViewBuilder
    private var searchResults: some View {
        Section {
            if let error = social.searchError {
                Label(error, systemImage: "wifi.slash")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkFaint)
            } else if social.isSearchLoading && social.results.isEmpty {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Searching…")
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkFaint)
                }
            } else if social.hasSearchAnswer && social.results.isEmpty {
                Text("No readers start with \"\(social.trimmedQuery)\".")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkFaint)
            }
            ForEach(social.results) { reader in
                ReaderRow(reader: reader, social: social)
                    .tag(reader.id)
            }
        } header: {
            Text("Results")
        } footer: {
            if social.results.count == SocialViewModel.maximumResults {
                Text("Showing the first \(SocialViewModel.maximumResults). Type more to narrow it down.")
            }
        }
    }
}

/// One person in a list: avatar, username, whether they're public, and the button that fits
/// how the two of you are connected.
struct ReaderRow: View {
    let reader: Reader
    let social: SocialViewModel

    var body: some View {
        HStack(spacing: 12) {
            Avatar(reader: reader)

            VStack(alignment: .leading, spacing: 3) {
                Text("@\(reader.username)")
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
                Label(reader.accessLabel, systemImage: reader.isPublic ? "globe" : "lock.fill")
                    .font(.caption)
                    .foregroundStyle(Theme.inkFaint)
            }

            Spacer(minLength: 8)
            actions
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var actions: some View {
        switch social.relationship(with: reader) {
        case .none:
            Button("Add friend", systemImage: "person.badge.plus") { social.sendRequest(to: reader) }
                .buttonStyle(.glass)
                .controlSize(.small)
        case .friend:
            Image(systemName: "person.2.fill")
                .foregroundStyle(Theme.olive)
                .accessibilityLabel("Friends")
        case .incomingRequest:
            HStack(spacing: 8) {
                Button("Decline", systemImage: "xmark") { social.decline(reader) }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                Button("Accept", systemImage: "checkmark") { social.accept(reader) }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glassProminent)
            }
            .controlSize(.small)
        case .outgoingRequest:
            Button("Requested") { social.cancelRequest(to: reader) }
                .buttonStyle(.glass)
                .controlSize(.small)
                .accessibilityHint("Cancels the request.")
        }
    }
}

/// A circle with the first letter of the username.
struct Avatar: View {
    let reader: Reader
    var size: CGFloat = 40

    var body: some View {
        Text(reader.initial)
            .font(.system(size: size * 0.45, weight: .semibold, design: .serif))
            .foregroundStyle(Theme.inkInverse)
            .frame(width: size, height: size)
            .background(Circle().fill(Theme.accent.opacity(0.85)))
            .accessibilityHidden(true)
    }
}

#Preview {
    FriendsView(social: SocialViewModel())
}

import SwiftUI

/// The reader's own account: who they are, who can see their shelves, and sign out.
struct ProfileView: View {
    let session: SessionViewModel
    let shelf: BookshelfViewModel
    let social: SocialViewModel

    @State private var isConfirmingSignOut = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) {
                        Text(initial)
                            .font(.system(size: 26, weight: .semibold, design: .serif))
                            .foregroundStyle(Theme.inkInverse)
                            .frame(width: 56, height: 56)
                            .background(Circle().fill(Theme.accent.opacity(0.85)))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("@\(session.username ?? "")")
                                .font(.display(.title3))
                                .foregroundStyle(Theme.ink)
                            Text("Your username is public and can't be changed.")
                                .font(.caption)
                                .foregroundStyle(Theme.inkFaint)
                        }
                    }
                    .padding(.vertical, 4)

                    if let email = session.email {
                        LabeledContent("Email", value: email)
                    }
                } footer: {
                    Text("Your email is private. Nobody else can see it.")
                }

                Section {
                    Toggle("Public account", isOn: Binding(
                        get: { session.isPublic },
                        set: { newValue in Task { await session.setPublic(newValue) } }
                    ))
                } header: {
                    Text("Privacy")
                } footer: {
                    if let problem = session.settingsError {
                        Text(problem).foregroundStyle(.red)
                    } else {
                        Text(session.isPublic
                             ? "Anyone signed in can read your shelves, ratings and reviews. They can't change anything."
                             : "Only your friends can read your shelves, ratings and reviews.")
                    }
                }

                Section("Your shelf") {
                    LabeledContent("Books", value: "\(shelf.books.count)")
                    LabeledContent("Collection shelves", value: "\(shelf.collections.count)")
                    LabeledContent("Friends", value: "\(social.friends.count)")
                    if !social.incomingRequests.isEmpty {
                        LabeledContent("Friend requests", value: "\(social.incomingRequests.count)")
                    }
                }

                Section {
                    Button("Sign out", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                        isConfirmingSignOut = true
                    }
                } footer: {
                    Text("Signing out clears the shelves stored on this device. Your account keeps them, and they'll be here when you sign back in.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.pageBackground.ignoresSafeArea())
            .navigationTitle("Profile")
            .confirmationDialog("Sign out?", isPresented: $isConfirmingSignOut, titleVisibility: .visible) {
                Button("Sign out", role: .destructive) {
                    Task { await session.signOut() }
                }
            }
        }
    }

    private var initial: String {
        session.username?.first.map { String($0).uppercased() } ?? "?"
    }
}

#Preview {
    let shelf = BookshelfViewModel.preview()
    let social = SocialViewModel()
    ProfileView(
        session: SessionViewModel(service: PreviewAuthService(), shelf: shelf, social: social),
        shelf: shelf,
        social: social
    )
}

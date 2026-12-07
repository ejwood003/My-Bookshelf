import SwiftUI

/// The reader's own account: who they are, who can see their shelves, and sign out.
struct ProfileView: View {
    let session: SessionViewModel
    let shelf: BookshelfViewModel
    let social: SocialViewModel

    @State private var isConfirmingSignOut = false
    @State private var isDeletingAccount = false
    @State private var isChangingPassword = false
    @State private var passwordWasChanged = false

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
                    Button("Change password…", systemImage: "key") {
                        passwordWasChanged = false
                        isChangingPassword = true
                    }
                } header: {
                    Text("Security")
                } footer: {
                    if passwordWasChanged {
                        Label("Your password was changed.", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }
                }

                Section {
                    Button("Sign out", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                        isConfirmingSignOut = true
                    }
                } footer: {
                    Text("Signing out clears the shelves stored on this device. Your account keeps them, and they'll be here when you sign back in.")
                }

                Section {
                    Button("Delete account…", systemImage: "trash", role: .destructive) {
                        isDeletingAccount = true
                    }
                } footer: {
                    Text("Permanently erases your account, books, shelves, reviews and friendships. This can't be undone.")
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
            .sheet(isPresented: $isChangingPassword) {
                ChangePasswordSheet(session: session) { passwordWasChanged = true }
            }
            .sheet(isPresented: $isDeletingAccount, onDismiss: { session.finishAccountDeletion() }) {
                DeleteAccountSheet(session: session)
            }
        }
    }

    private var initial: String {
        session.username?.first.map { String($0).uppercased() } ?? "?"
    }
}

/// Asks for the current password and the new one twice, then changes it.
private struct ChangePasswordSheet: View {
    let session: SessionViewModel
    let onChanged: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var current = ""
    @State private var new = ""
    @State private var confirm = ""
    @State private var problem: String?
    @FocusState private var focus: Field?

    private enum Field { case current, new, confirm }

    private var canSave: Bool {
        !current.isEmpty && !new.isEmpty && !confirm.isEmpty && !session.isWorking
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Current password") {
                    SecureField("Current password", text: $current)
                        .textContentType(.password)
                        .focused($focus, equals: .current)
                        .submitLabel(.next)
                        .onSubmit { focus = .new }
                }

                Section {
                    SecureField("New password", text: $new)
                        .textContentType(.newPassword)
                        .focused($focus, equals: .new)
                        .submitLabel(.next)
                        .onSubmit { focus = .confirm }
                    SecureField("Confirm new password", text: $confirm)
                        .textContentType(.newPassword)
                        .focused($focus, equals: .confirm)
                        .submitLabel(.done)
                        .onSubmit(save)
                } header: {
                    Text("New password")
                } footer: {
                    if let problem {
                        Text(problem).foregroundStyle(.red)
                    } else {
                        Text("At least \(SignUpRules.minimumPasswordLength) characters.")
                    }
                }

                Section {
                    Button(action: save) {
                        HStack {
                            Text("Change password")
                            if session.isWorking {
                                Spacer()
                                ProgressView()
                            }
                        }
                    }
                    .disabled(!canSave)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.pageBackground.ignoresSafeArea())
            .navigationTitle("Change password")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .disabled(session.isWorking)
                }
            }
            .interactiveDismissDisabled(session.isWorking)
            .onAppear { focus = .current }
        }
        .presentationDetents([.large])
    }

    private func save() {
        guard canSave else { return }
        problem = nil
        Task {
            problem = await session.changePassword(current: current, new: new, confirm: confirm)
            if problem == nil {
                onChanged()
                dismiss()
            }
        }
    }
}

/// The last step before an account is erased: say what goes, and ask for the password.
private struct DeleteAccountSheet: View {
    let session: SessionViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var password = ""
    @State private var problem: String?
    @FocusState private var passwordFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Label("This permanently deletes your account.", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .font(.headline)
                    Text("Everything is erased from our servers right away, not hidden: your books, ratings and reviews, shelves, reading goal, friendships and friend requests, and your login. Nobody, including you, can get it back, and the username @\(session.username ?? "") becomes free for someone else.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkSoft)
                }

                Section {
                    SecureField("Password", text: $password)
                        .textContentType(.password)
                        .focused($passwordFocused)
                        .submitLabel(.done)
                        .onSubmit(delete)
                } header: {
                    Text("Enter your password to confirm")
                } footer: {
                    if let problem {
                        Text(problem).foregroundStyle(.red)
                    }
                }

                Section {
                    Button(role: .destructive, action: delete) {
                        HStack {
                            Text("Delete my account forever")
                            if session.isWorking {
                                Spacer()
                                ProgressView()
                            }
                        }
                    }
                    .disabled(password.isEmpty || session.isWorking)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.pageBackground.ignoresSafeArea())
            .navigationTitle("Delete account")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .disabled(session.isWorking)
                }
            }
            .interactiveDismissDisabled(session.isWorking)
            .onAppear { passwordFocused = true }
        }
        .presentationDetents([.large])
    }

    private func delete() {
        guard !password.isEmpty, !session.isWorking else { return }
        problem = nil
        Task {
            problem = await session.deleteAccount(password: password)
            guard problem == nil else { return }
            // The account is gone. Close this sheet first, then send the reader to the sign-in
            // screen. (The sheet's onDismiss does the same; finishing twice is harmless.)
            dismiss()
            try? await Task.sleep(for: .milliseconds(450))
            session.finishAccountDeletion()
        }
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

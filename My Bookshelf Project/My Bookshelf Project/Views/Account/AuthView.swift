import SwiftUI

/// Sign in, or create an account with a username, email and password. The username is public
/// and permanent; the email is never shown to anyone else.
struct AuthView: View {
    private enum Mode: String, CaseIterable, Identifiable {
        case signIn = "Sign in"
        case register = "Create account"

        var id: Self { self }
    }

    private enum Field {
        case username, email, password
    }

    let session: SessionViewModel

    @State private var mode: Mode = .signIn
    @State private var username = ""
    @State private var email = ""
    @State private var password = ""
    @State private var errorMessage: String?
    @State private var usernameStatus: UsernameStatus = .idle
    @FocusState private var focus: Field?

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                header

                VStack(spacing: 18) {
                    Picker("Account", selection: $mode) {
                        ForEach(Mode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    fields

                    if let errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(Theme.accent)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    Button(action: submit) {
                        Group {
                            if session.isWorking {
                                ProgressView()
                            } else {
                                Text(mode == .signIn ? "Sign in" : "Create account")
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
                    .disabled(session.isWorking)

                    Text(mode == .signIn
                         ? "New here? Choose Create account."
                         : "Your username is public and can't be changed later. Your shelves start private, and your email is never shown to anyone.")
                        .font(.footnote)
                        .foregroundStyle(Theme.inkFaint)
                        .multilineTextAlignment(.center)
                }
                .card(padding: 22)
                .frame(maxWidth: 440)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 40)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.pageBackground.ignoresSafeArea())
        .onChange(of: mode) {
            errorMessage = nil
            usernameStatus = .idle
        }
        // Checks the username a moment after the reader stops typing.
        .task(id: "\(mode.rawValue)|\(username)") {
            await checkUsername()
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            Image(systemName: "books.vertical.fill")
                .font(.system(size: 54))
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)
            Text("My Bookshelf")
                .font(.display(.largeTitle))
                .foregroundStyle(Theme.ink)
            Text("Keep track of what you own, what you're reading, and what to read next.")
                .font(.subheadline)
                .foregroundStyle(Theme.inkSoft)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 360)
        }
    }

    private var fields: some View {
        VStack(spacing: 12) {
            if mode == .register {
                VStack(alignment: .leading, spacing: 6) {
                    TextField("Username", text: $username)
                        .textContentType(.username)
                        .focused($focus, equals: .username)
                        .submitLabel(.next)
                        .onSubmit { focus = .email }
                        .modifier(FieldStyle())
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        #endif
                    usernameFeedback
                }
            }

            TextField("Email", text: $email)
                .textContentType(.emailAddress)
                .focused($focus, equals: .email)
                .submitLabel(.next)
                .onSubmit { focus = .password }
                .modifier(FieldStyle())
                #if os(iOS)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                #endif

            VStack(alignment: .leading, spacing: 6) {
                SecureField(mode == .register ? "Password (8 or more characters)" : "Password", text: $password)
                    .textContentType(mode == .signIn ? .password : .newPassword)
                    .focused($focus, equals: .password)
                    .submitLabel(.go)
                    .onSubmit(submit)
                    .modifier(FieldStyle())
                if mode == .register, !password.isEmpty, password.count < SignUpRules.minimumPasswordLength {
                    Text("\(SignUpRules.minimumPasswordLength - password.count) more characters needed.")
                        .font(.caption)
                        .foregroundStyle(Theme.inkFaint)
                }
            }
        }
        .onChange(of: email) { errorMessage = nil }
        .onChange(of: password) { errorMessage = nil }
        .onChange(of: username) { errorMessage = nil }
    }

    @ViewBuilder
    private var usernameFeedback: some View {
        switch usernameStatus {
        case .idle, .unchecked:
            EmptyView()
        case .checking:
            Label("Checking…", systemImage: "ellipsis")
                .font(.caption)
                .foregroundStyle(Theme.inkFaint)
        case .available:
            Label("@\(SignUpRules.normalizedUsername(username)) is available", systemImage: "checkmark.circle.fill")
                .font(.caption)
                .foregroundStyle(Theme.olive)
        case .taken:
            Label("That username is already taken", systemImage: "xmark.circle.fill")
                .font(.caption.weight(.medium))
                .foregroundStyle(Theme.accent)
        case .invalid(let problem):
            Label(problem, systemImage: "exclamationmark.circle")
                .font(.caption)
                .foregroundStyle(Theme.inkFaint)
        }
    }

    // MARK: Actions

    private func submit() {
        guard !session.isWorking else { return }
        Task {
            switch mode {
            case .signIn:
                errorMessage = await session.signIn(email: email, password: password)
            case .register:
                errorMessage = await session.register(username: username, email: email, password: password)
            }
        }
    }

    private func checkUsername() async {
        guard mode == .register, !username.isEmpty else {
            usernameStatus = .idle
            return
        }
        if let problem = SignUpRules.usernameProblem(username) {
            usernameStatus = .invalid(problem)
            return
        }
        usernameStatus = .checking
        try? await Task.sleep(for: .milliseconds(450))
        guard !Task.isCancelled else { return }
        let status = await session.usernameStatus(for: username)
        guard !Task.isCancelled else { return }
        usernameStatus = status
    }
}

/// The shared look of the text boxes on the sign-in form.
private struct FieldStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surfaceSunk))
    }
}

/// What a brand-new account sees once: start with the sample shelf, or with nothing.
struct FirstRunView: View {
    let session: SessionViewModel

    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                VStack(spacing: 10) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 48))
                        .foregroundStyle(Theme.gold)
                        .accessibilityHidden(true)
                    Text("Welcome, @\(session.username ?? "reader")")
                        .font(.display(.title))
                        .foregroundStyle(Theme.ink)
                    Text("How would you like to start your shelf?")
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkSoft)
                }

                VStack(spacing: 14) {
                    choice(
                        title: "Start with a sample shelf (21 books)",
                        detail: "A ready-made collection to explore. You can delete any of it later.",
                        systemImage: "books.vertical.fill",
                        prominent: true
                    ) {
                        errorMessage = await session.chooseSampleShelf()
                    }
                    choice(
                        title: "Start empty",
                        detail: "A blank shelf. Add your own books one at a time.",
                        systemImage: "tray",
                        prominent: false
                    ) {
                        errorMessage = await session.chooseEmptyShelf()
                    }
                }
                .frame(maxWidth: 440)
                .disabled(session.isWorking)

                if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Theme.accent)
                }

                Text("You'll only be asked this once.")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkFaint)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 48)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.pageBackground.ignoresSafeArea())
    }

    @ViewBuilder
    private func choice(
        title: String,
        detail: String,
        systemImage: String,
        prominent: Bool,
        action: @escaping () async -> Void
    ) -> some View {
        let label = Button {
            Task { await action() }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: systemImage)
                    .font(.title2)
                    .frame(width: 32)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.headline)
                        .multilineTextAlignment(.leading)
                    Text(detail)
                        .font(.caption)
                        .opacity(0.85)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
        }
        .controlSize(.large)

        if prominent {
            label.buttonStyle(.glassProminent)
        } else {
            label.buttonStyle(.glass)
        }
    }
}

/// Shown instead of the app when `Secrets.plist` is missing or still has placeholders.
struct BackendNotConfiguredView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Image(systemName: "externaldrive.badge.exclamationmark")
                    .font(.system(size: 44))
                    .foregroundStyle(Theme.accent)
                Text("Backend not configured")
                    .font(.display(.title))
                    .foregroundStyle(Theme.ink)
                Text("This app stores its data on Supabase, but it doesn't have the project's address and key yet.")
                    .foregroundStyle(Theme.inkSoft)

                VStack(alignment: .leading, spacing: 8) {
                    Text("To fix it:")
                        .font(.headline)
                    Text("1. In the Xcode project folder, open Config.")
                    Text("2. Copy Secrets.example.plist to a new file named Secrets.plist.")
                    Text("3. Fill in SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY.")
                    Text("4. Build and run again.")
                }
                .foregroundStyle(Theme.ink)
                .card()

                Text("Use only the publishable key (it starts with sb_publishable_). Never put the secret key in the app.")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkFaint)
            }
            .padding(24)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.pageBackground.ignoresSafeArea())
    }
}

#Preview("Sign in") {
    let shelf = BookshelfViewModel.preview()
    let social = SocialViewModel()
    AuthView(session: SessionViewModel(service: PreviewAuthService(), shelf: shelf, social: social))
}

#Preview("Not configured") {
    BackendNotConfiguredView()
}

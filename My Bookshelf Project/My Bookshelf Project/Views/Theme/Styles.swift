import SwiftUI

// MARK: - Cards

/// A borderless rounded card, the way grouped content sits on an iOS screen.
struct CardModifier: ViewModifier {
    var padding: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .fill(Theme.surface)
                    .shadow(color: Theme.ink.opacity(0.06), radius: 10, y: 4)
            )
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View {
        modifier(CardModifier(padding: padding))
    }

    /// The paper background and readable column every screen shares.
    func screenLayout() -> some View {
        frame(maxWidth: Theme.readableWidth)
            .frame(maxWidth: .infinity)
    }
}

// MARK: - Section headers

/// A section title in the style of the system apps: bold, left-aligned, with an optional
/// count and a trailing control.
struct SectionHeader<Trailing: View>: View {
    let title: String
    var status: ReadingStatus?
    var subtitle: String?
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            if let status {
                StatusDot(status: status)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Theme.ink)
                if let subtitle {
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(Theme.inkFaint)
                }
            }
            Spacer(minLength: 0)
            trailing()
        }
        .padding(.horizontal, 4)
    }
}

extension SectionHeader where Trailing == EmptyView {
    init(title: String, status: ReadingStatus? = nil, subtitle: String? = nil) {
        self.init(title: title, status: status, subtitle: subtitle) { EmptyView() }
    }
}

import SwiftUI

/// A short confirmation shown at the bottom of the screen.
struct ToastMessage: Identifiable, Equatable {
    let id = UUID()
    let text: String
    var systemImage: String = "checkmark.circle.fill"
}

extension View {
    /// Slides `message` up from the bottom whenever it's set, and clears it after `duration`.
    func toast(_ message: Binding<ToastMessage?>, duration: Duration = .seconds(2.5)) -> some View {
        overlay(alignment: .bottom) {
            ZStack {
                if let current = message.wrappedValue {
                    ToastView(message: current) { message.wrappedValue = nil }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .task(id: current.id) {
                            AccessibilityNotification.Announcement(current.text).post()
                            try? await Task.sleep(for: duration)
                            if message.wrappedValue?.id == current.id {
                                message.wrappedValue = nil
                            }
                        }
                }
            }
            .animation(.spring(duration: 0.4), value: message.wrappedValue)
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
    }
}

private struct ToastView: View {
    let message: ToastMessage
    let onDismiss: () -> Void

    var body: some View {
        Label {
            Text(message.text)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.inkInverse)
                .lineLimit(2)
        } icon: {
            Image(systemName: message.systemImage)
                .foregroundStyle(Theme.gold)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(Theme.ink.opacity(0.94), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: Theme.ink.opacity(0.25), radius: 12, y: 6)
        .frame(maxWidth: 500)
        .onTapGesture(perform: onDismiss)
        .accessibilityAddTraits(.isStaticText)
    }
}

import SwiftUI

/// The yearly goal: a ring of finished books, whether the reader is keeping pace, and a way
/// to change the target.
struct GoalCard: View {
    @Bindable var viewModel: ReadingProgressViewModel

    private var goal: GoalProgress { viewModel.goal }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 18) {
                GoalRing(progress: goal, lineWidth: 10)
                    .frame(width: 96, height: 96)

                VStack(alignment: .leading, spacing: 4) {
                    Text("\(goal.year.formatted(.number.grouping(.never))) Reading Goal")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.inkFaint)
                        .textCase(.uppercase)
                    Text(goal.isMet ? "Goal met!" : "\(ReadingFormat.pluralize(goal.booksRemaining, "book")) to go")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(Theme.ink)
                    Text(goal.paceDescription)
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            if viewModel.isEditingGoal {
                VStack(spacing: 10) {
                    Stepper(value: $viewModel.goalDraft, in: ReadingGoal.allowedTargets) {
                        Text("Books this year: **\(viewModel.goalDraft)**")
                            .foregroundStyle(Theme.ink)
                    }
                    HStack {
                        Button("Cancel") { viewModel.isEditingGoal = false }
                            .buttonStyle(.borderless)
                        Spacer()
                        Button("Save Goal") { viewModel.saveGoal() }
                            .buttonStyle(.glassProminent)
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            } else {
                Button("Change Goal", systemImage: "target") { viewModel.beginEditingGoal() }
                    .buttonStyle(.glass)
                    .controlSize(.small)
            }
        }
        .card()
        .animation(.spring(duration: 0.35), value: viewModel.isEditingGoal)
    }
}

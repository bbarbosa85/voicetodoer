import SwiftUI

/// Inline view for archived tasks, accessible from the gear menu.
struct ArchivedContentView: View {
    @Bindable var store: TaskStore

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            let archived = store.archivedTasks
            if archived.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "archivebox")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                    Text("No archived tasks.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 200)
            } else {
                HStack {
                    Text("\(archived.count) archived")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Clear All") {
                        store.clearArchived()
                    }
                    .buttonStyle(.borderless)
                    .font(.caption)
                    .foregroundStyle(.red)
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(archived) { task in
                            HStack(spacing: 8) {
                                Text(task.title)
                                    .font(.system(size: 13))
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer()
                                ActionIconButton(
                                    systemName: "arrow.uturn.backward",
                                    tint: .accentColor,
                                    tooltip: "Restore"
                                ) {
                                    store.unarchiveTask(task.id)
                                }
                                ActionIconButton(
                                    systemName: "trash",
                                    tint: .secondary,
                                    tooltip: "Delete"
                                ) {
                                    store.delete(task)
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(Color.primary.opacity(0.04))
                            )
                        }
                    }
                }
                .frame(minHeight: 180, maxHeight: 260)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

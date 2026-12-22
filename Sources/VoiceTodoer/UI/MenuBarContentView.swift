import AppKit
import SwiftUI

/// Conteúdo do popover exibido ao clicar no ícone da Menu Bar.
struct MenuBarContentView: View {
    @Bindable var store: TaskStore
    let onVoiceCapture: () -> Void
    let onTextCapture: () -> Void

    @State private var showCompleted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("VoiceTodoer")
                    .font(.headline)
                Spacer()
                Button(action: onVoiceCapture) {
                    Label("Ditar (⌥Z)", systemImage: "mic.fill")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Button(action: onTextCapture) {
                    Image(systemName: "plus")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("Adicionar por texto (⌥X)")
            }

            Divider()

            let displayed = showCompleted ? store.completedTasks : store.pendingTasks
            if displayed.isEmpty {
                Text(showCompleted ? "Nenhuma tarefa concluída." : "Tudo limpo por aqui! Aperte ⌥Z para ditar.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 20)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(displayed) { task in
                            HStack(alignment: .top, spacing: 8) {
                                Button {
                                    store.toggle(task)
                                } label: {
                                    Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(task.isCompleted ? .green : .secondary)
                                }
                                .buttonStyle(.plain)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(task.title)
                                        .strikethrough(task.isCompleted)
                                        .foregroundStyle(task.isCompleted ? .secondary : .primary)
                                    if let category = task.category, !category.isEmpty {
                                        Text(category)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
                .frame(maxHeight: 260)
            }

            Divider()

            HStack {
                Toggle("Concluídas (\(store.completedTasks.count))", isOn: $showCompleted)
                    .toggleStyle(.checkbox)
                    .font(.caption)
                Spacer()
                if showCompleted && !store.completedTasks.isEmpty {
                    Button("Limpar") {
                        store.clearCompleted()
                    }
                    .buttonStyle(.borderless)
                    .font(.caption)
                }
                Button("Sair") {
                    NSApp.terminate(nil)
                }
                .buttonStyle(.borderless)
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .frame(width: 340)
    }
}

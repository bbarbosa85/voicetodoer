import Foundation

#if canImport(FoundationModels)
import FoundationModels

@Generable
struct ParsedTaskItem: Sendable {
    @Guide(description: "Título curto, direto e acionável da tarefa em português.")
    var title: String

    @Guide(description: "Categoria opcional curta (ex: Trabalho, Pessoal, Compras), ou nil.")
    var category: String?
}

@Generable
struct ParsedTaskList: Sendable {
    @Guide(description: "Lista de tarefas individuais extraídas da fala do usuário.")
    var items: [ParsedTaskItem]
}
#endif

/// Converte texto livre em tarefas estruturadas usando o modelo local do macOS (FoundationModels).
@MainActor
final class LocalTaskParserService {
    func parseTasks(from rawInput: String) async -> [TodoTask] {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        #if canImport(FoundationModels)
        if SystemLanguageModel.default.isAvailable {
            do {
                let session = LanguageModelSession(
                    instructions: """
                    Você é um assistente de produtividade. Extraia tarefas individuais e acionáveis \
                    a partir do texto ditado pelo usuário em português. Remova vícios de linguagem \
                    e mantenha cada título curto e claro.
                    """
                )
                let response = try await session.respond(
                    to: "Converta em tarefas: \(trimmed)",
                    generating: ParsedTaskList.self
                )
                let parsed = response.content.items.map {
                    TodoTask(title: $0.title, category: $0.category)
                }
                if !parsed.isEmpty {
                    return parsed
                }
            } catch {
                // Fallback simples caso o modelo local falhe
            }
        }
        #endif

        // Fallback determinístico caso Apple Intelligence não esteja ativo
        return [TodoTask(title: trimmed)]
    }
}

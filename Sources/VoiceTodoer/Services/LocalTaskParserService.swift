import Foundation

#if canImport(FoundationModels)
import FoundationModels

@Generable
struct ParsedTaskItem: Sendable {
    @Guide(description: "Short, clear task title in the input language.")
    var title: String

    @Guide(description: "Optional short category, or nil.")
    var category: String?

    @Guide(description: "Days from today if mentioned (0=today, 1=tomorrow), or nil.")
    var dueDaysFromToday: Int?
}

@Generable
struct ParsedTaskList: Sendable {
    @Guide(description: "Extracted tasks.")
    var items: [ParsedTaskItem]
}
#endif

/// Converts freeform text into structured tasks using macOS on-device FoundationModels.
@MainActor
final class LocalTaskParserService {
    #if canImport(FoundationModels)
    private var cachedInstructionsLocale: String?
    private var cachedSession: LanguageModelSession?
    #endif

    /// Pré-aquece o modelo local em segundo plano (ex: ao abrir o app ou iniciar o ditado).
    func prewarm(localeIdentifier: String) {
        #if canImport(FoundationModels)
        guard SystemLanguageModel.default.isAvailable else { return }
        let session = getOrCreateSession(localeIdentifier: localeIdentifier)
        session.prewarm()
        #endif
    }

    func parseTasks(from rawInput: String, localeIdentifier: String = "en-US") async -> [TodoTask] {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        #if canImport(FoundationModels)
        if SystemLanguageModel.default.isAvailable {
            do {
                let session = getOrCreateSession(localeIdentifier: localeIdentifier)
                let response = try await session.respond(
                    to: trimmed,
                    generating: ParsedTaskList.self
                )
                let calendar = Calendar.current
                let startOfToday = calendar.startOfDay(for: Date())
                let parsed = response.content.items.map { item -> TodoTask in
                    let dueDate: Date? = item.dueDaysFromToday.flatMap { offset in
                        calendar.date(byAdding: .day, value: max(0, offset), to: startOfToday)
                    }
                    return TodoTask(title: item.title, dueDate: dueDate, category: item.category)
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

    #if canImport(FoundationModels)
    private func getOrCreateSession(localeIdentifier: String) -> LanguageModelSession {
        if let cachedSession, cachedInstructionsLocale == localeIdentifier {
            return cachedSession
        }
        let session = LanguageModelSession(
            instructions: """
            Extract actionable tasks from the user's dictation (locale: \(localeIdentifier)). \
            Keep each title concise in the input language. Set dueDaysFromToday if a timeframe is mentioned.
            """
        )
        self.cachedSession = session
        self.cachedInstructionsLocale = localeIdentifier
        return session
    }
    #endif
}

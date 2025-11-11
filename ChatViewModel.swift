import Foundation
import SwiftUI
import FoundationModels
import Combine

@MainActor
class ChatViewModel: ObservableObject {
    @Published var messages: [Message] = []
    @Published var input: String = ""
    @Published var isResponding: Bool = false
    @Published var availabilityStatus: String = "Verifica disponibilità del modello..."
    @Published private(set) var isModelReady: Bool = false
    @Published var personaInstruction: String = ChatViewModel.defaultPersona

    private let model: SystemLanguageModel
    private var session: LanguageModelSession?
    private var currentInstructionSignature: String?
    private var streamingTask: Task<Void, Never>?

    private static let defaultPersona = """
    Sei un assistente conversazionale che gira interamente sul dispositivo dell'utente. Sii chiaro, non inventare informazioni e sottolinea quando ti mancano dati per rispondere.
    """

    init(model: SystemLanguageModel = .default) {
        self.model = model
        Task {
            await self.initializeSessionIfNeeded(force: true)
        }
    }

    deinit {
        streamingTask?.cancel()
    }

    func send() {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        streamingTask?.cancel()

        Task {
            await self.performSend(text: text)
        }
    }

    func refreshAvailabilityStatus() {
        Task {
            await self.initializeSessionIfNeeded(force: true)
        }
    }

    private func performSend(text: String) async {
        guard await initializeSessionIfNeeded(force: false), let session else {
            return
        }

        let userMessage = Message(id: UUID(), text: text, isUser: true, isStreaming: false)
        messages.append(userMessage)
        input = ""
        isResponding = true

        let assistantMessageID = UUID()
        let placeholder = Message(id: assistantMessageID, text: "", isUser: false, isStreaming: true)
        messages.append(placeholder)

        let prompt = composePrompt(userText: text)
        streamingTask = Task {
            await self.streamResponse(session: session, prompt: prompt, messageID: assistantMessageID)
        }
    }

    private func initializeSessionIfNeeded(force: Bool) async -> Bool {
        let trimmedInstruction = personaInstruction.trimmingCharacters(in: .whitespacesAndNewlines)

        if !force,
           session != nil,
           currentInstructionSignature == trimmedInstruction,
           isModelReady {
            availabilityStatus = "Modello on-device pronto."
            return true
        }

        streamingTask?.cancel()
        session = nil
        currentInstructionSignature = nil

        let availability = model.availability
        availabilityStatus = Self.description(for: availability)

        guard case .available = availability else {
            isModelReady = false
            return false
        }

        if trimmedInstruction.isEmpty || trimmedInstruction == Self.defaultPersona {
            session = LanguageModelSession(model: model)
        } else {
            session = LanguageModelSession(model: model, instructions: trimmedInstruction)
        }

        currentInstructionSignature = trimmedInstruction
        isModelReady = true
        availabilityStatus = "Modello on-device pronto."
        return true
    }

    private static func description(for availability: SystemLanguageModel.Availability) -> String {
        switch availability {
        case .available:
            return "Modello on-device pronto."
        case .unavailable(let reason):
            switch reason {
            case .deviceNotEligible:
                return "Il dispositivo non supporta Apple Intelligence."
            case .appleIntelligenceNotEnabled:
                return "Attiva Apple Intelligence nelle impostazioni per usare il modello."
            case .modelNotReady:
                return "Il modello si sta preparando, riprova tra poco."
            @unknown default:
                return "Modello non disponibile al momento."
            }
        }
    }

    private func composePrompt(userText: String) -> String {
        var sections: [String] = []
        if !userText.isEmpty {
            sections.append("Domanda utente:\n\(userText)")
        }

        let persona = personaInstruction.trimmingCharacters(in: .whitespacesAndNewlines)
        let personaBlock = persona.isEmpty ? Self.defaultPersona : persona
        let header = "Istruzioni di sistema:\n\(personaBlock)"

        if sections.isEmpty {
            return header + "\n\nSaluta l'utente."
        } else {
            return header + "\n\n" + sections.joined(separator: "\n\n") + "\n\nIn base a queste informazioni, dai una risposta utile e citali eventuali limiti."
        }
    }

    private func streamResponse(session: LanguageModelSession, prompt: String, messageID: UUID) async {
        defer { isResponding = false }

        do {
            let stream = session.streamResponse(to: prompt)
            for try await snapshot in stream {
                let partial = snapshot.content
                updateMessage(id: messageID, text: partial, isStreaming: true)
            }
            updateMessage(id: messageID, isStreaming: false)
        } catch {
            handleGenerationFailure(error, replaceMessageID: messageID)
        }
    }


    private func handleGenerationFailure(_ error: Error, replaceMessageID: UUID? = nil) {
        if case LanguageModelSession.GenerationError.assetsUnavailable(let context) = error {
            availabilityStatus = "Apple Intelligence non è disponibile sul dispositivo: \(context.debugDescription)"
            isModelReady = false
        }

        let errorText = "Errore Foundation Model: \(error.localizedDescription)"
        if let id = replaceMessageID {
            updateMessage(id: id, text: errorText, isStreaming: false)
        } else {
            let errorMessage = Message(
                id: UUID(),
                text: errorText,
                isUser: false,
                isStreaming: false
            )
            messages.append(errorMessage)
        }
    }

    private func updateMessage(id: UUID, text: String? = nil, isStreaming: Bool? = nil) {
        guard let index = messages.firstIndex(where: { $0.id == id }) else { return }
        var updated = messages[index]
        if let text { updated.text = text }
        if let isStreaming { updated.isStreaming = isStreaming }
        messages[index] = updated
    }
}

struct Message: Identifiable {
    let id: UUID
    var text: String
    let isUser: Bool
    var isStreaming: Bool
}

import Foundation

struct NotificationReadCandidate {
    let identifier: String
    let date: Date
    let message: IncomingMessage

    func markReadSelection(in thread: [Self]) -> NotificationReadSelection {
        guard let cid = message.trustedConversationID?.nilIfEmpty else { return NotificationReadSelection(message: message, identifiers: [identifier]) }
        let siblings = thread.filter { $0.identifier != identifier && $0.message.trustedConversationID == cid }
        let latest = siblings.max { $0.date < $1.date }
        let selected = latest.flatMap { $0.date > date ? $0.message : nil } ?? message
        return NotificationReadSelection(message: selected, identifiers: [identifier] + siblings.map(\.identifier))
    }
}

struct NotificationReadSelection {
    let message: IncomingMessage
    fileprivate let identifiers: [String]

    func identifiersToRemove(after result: String?) -> [String] {
        guard result == "read" || result == "already-read" else { return [] }
        return identifiers
    }
}

import Foundation

struct NotificationReadCandidate {
    let identifier: String
    let date: Date
    let message: IncomingMessage

    func markReadSelection(in thread: [Self]) -> (message: IncomingMessage, identifiers: [String]) {
        guard let cid = message.trustedConversationID?.nilIfEmpty else { return (message, [identifier]) }
        let siblings = thread.filter { $0.identifier != identifier && $0.message.trustedConversationID == cid }
        let latest = siblings.max { $0.date < $1.date }
        let selected = latest.flatMap { $0.date > date ? $0.message : nil } ?? message
        return (selected, [identifier] + siblings.map(\.identifier))
    }
}

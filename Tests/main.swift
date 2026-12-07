import Foundation

// Compiled with the parser, OTP handling, and WebScripts by scripts/test.sh.
if CommandLine.arguments.contains("--mark-read-script") {
    print(WebScripts.markConversationRead(cid: "12345", body: "Your verification code is 482913.", senderName: "Acme"))
    exit(0)
}
if CommandLine.arguments.contains("--phone-status-script") {
    print(WebScripts.phoneStatus)
    exit(0)
}
if CommandLine.arguments.contains("--notification-open-script") {
    let cid = CommandLine.arguments.contains("--trusted-cid") ? "12345" : nil
    print(WebScripts.selectConversation(cid: cid, name: "Alex", phone: "+15550102030", snippet: "Meet at the park"))
    exit(0)
}
if CommandLine.arguments.contains("--reply-target-script") {
    let cid = CommandLine.arguments.contains("--trusted-cid") ? "12345" : nil
    print(WebScripts.selectReplyConversation(cid: cid, name: "Acme", phone: nil, body: "Your verification code is 482913."))
    exit(0)
}
if CommandLine.arguments.contains("--fill-reply-script") {
    print(WebScripts.fillReply("See you soon", url: "https://messages.google.com/web/u/0/conversations/12345", replyID: "reply-1"))
    exit(0)
}
if CommandLine.arguments.contains("--dom-click-send-script") {
    print(WebScripts.domClickSend(url: "https://messages.google.com/web/u/0/conversations/12345", text: "See you soon"))
    exit(0)
}
if CommandLine.arguments.contains("--settings-script") {
    print(WebScripts.settingsPage)
    exit(0)
}
if CommandLine.arguments.contains("--helper-script") {
    print(WebScripts.helper)
    exit(0)
}
var failures = 0
func expect<T: Equatable>(_ actual: T, _ expected: T, _ label: String) {
    if actual == expected {
        print("ok   \(label)")
    } else {
        print("FAIL \(label): got \(actual), expected \(expected)")
        failures += 1
    }
}

// OTP extraction
expect(OTPExtractor.extract(from: "Your verification code is 482913. Don't share it."), "482913", "en verification code")
expect(OTPExtractor.extract(from: "G-748211 is your Google verification code."), "748211", "google G- prefix")
expect(OTPExtractor.extract(from: "Use 3391 to log in to Acme"), "3391", "4 digit login")
expect(OTPExtractor.extract(from: "Votre code de vérification est 120934"), "120934", "fr code")
expect(OTPExtractor.extract(from: "Ваш код: 5521"), "5521", "ru code")
expect(OTPExtractor.extract(from: "验证码 884213，5分钟内有效"), "884213", "zh code")
expect(OTPExtractor.extract(from: "Running 10 min late, see you at 1830"), nil, "no keyword")
expect(OTPExtractor.extract(from: "Call me at 555 1234 tonight"), nil, "phone number, no keyword")
// Emoji before the text must not shift the keyword away from the code next to it.
expect(OTPExtractor.extract(from: "🎉🎉 Order 1234: your code is 567890"), "567890", "emoji before keyword")
expect(OTPExtractor.extract(from: "👋🏽👋🏽 Ref 2207: your code is 913377"), "913377", "skin tone emoji before keyword")

let postalMessage = IncomingMessage(title: "Store", body: "Postal code 61820")
expect(postalMessage.handleAutomaticOTP(enabled: true) { _ in true }, false, "postal code does not intercept a notification")
expect(OTPExtractor.extract(from: "ZIP code 61820-1234"), nil, "ZIP+4 is not an OTP cue")
expect(OTPExtractor.extract(from: "ZIP code: 61820. Code 482913"), "482913", "postal context does not hide a standalone OTP cue")
expect(OTPExtractor.extract(from: "Verify your postal code is 61820"), nil, "a postal number stays excluded alongside an OTP cue")
expect(OTPExtractor.extract(from: "Code 61820"), "61820", "standalone code still accepts five digits")
expect(OTPExtractor.extract(from: "Security code: 482913"), "482913", "security code remains a supported OTP cue")

expect(OTPExtractor.extract(from: "Verify by 2026/12/07 using 482913."), "482913", "slash-delimited date does not compete with an OTP")
expect(OTPExtractor.extract(from: "Sign in before 2026/12/07"), nil, "date without an OTP does not intercept the message")
expect(OTPExtractor.extract(from: "Sign in before 2026-12-07. PIN 2026"), "2026", "same digits can be an OTP outside the date")
for date in ["12/07/2026", "07.12.2026", "12/2026"] {
    expect(OTPExtractor.extract(from: "Password resets on \(date)"), nil, "date \(date) is not an OTP")
}

// Automatic OTP handling must leave ordinary messages visible.
for body in ["Shipping update: order 482913 is on its way.", "Your zipcode is 61820.", "Скидка по штрихкоду 123456"] {
    let message = IncomingMessage(title: "Store", body: body)
    expect(message.handleAutomaticOTP(enabled: true) { _ in true }, false, "keeps ordinary message alerts: \(body)")
}
expect(OTPExtractor.extract(from: "For help with your code, see ticket 908133. Your code is 482913."), "482913", "considers a later occurrence of the same keyword")
expect(OTPExtractor.extract(from: "再送です。確認コードは 482913 です。"), "482913", "Japanese keyword can sit inside unspaced text")
expect(OTPExtractor.extract(from: "Ihre Besta\u{308}tigung: 482913"), "482913", "matches decomposed accented keywords")

for keyword in ["Bestätigungscode", "Verifizierungscode", "Sicherheitscode", "Einmalcode"] {
    expect(OTPExtractor.extract(from: "Ihr \(keyword) lautet 482913."), "482913", "matches German compound OTP keyword \(keyword)")
}

// Notification payload: Google Messages dictionary form (as decompiled from Texty).
let dictPayload: [String: Any] = [
    "title": "Alex",
    "options": [
        "body": "Hey, are we still on for tonight?",
        "tag": "cid:12345",
        "data": ["participants": [["displayName": "Me"], ["displayName": "Alex • +1 555-0100", "name": "Alex"]]],
    ],
]
let m1 = IncomingMessage.parse(dictPayload)
expect(m1?.conversationID, "12345", "dict cid from tag")
expect(m1?.senderName, "Alex", "dict sender name")
expect(m1?.senderPhone, "+1 555-0100", "dict phone from display name")
expect(m1?.body, "Hey, are we still on for tonight?", "dict body")

// Texty's own array form: [title, options]
let m2 = IncomingMessage.parse(["Sam", ["body": "ok"]] as [Any])
expect(m2?.displayName, "Sam", "array form title fallback")

// Base64 protobuf form: field 1 = "98765432" (cid), field 2 = "+15550100" (phone).
var proto = Data([0x0a, 8]) + Data("98765432".utf8) + Data([0x12, 9]) + Data("+15550100".utf8)
let m3 = IncomingMessage.parse(["title": "Taylor", "options": ["body": "hi", "data": proto.base64EncodedString()]])
expect(m3?.conversationID, "98765432", "protobuf cid")
expect(m3?.senderPhone, "+15550100", "protobuf phone")
_ = proto.count

// A truncated field can claim a length larger than the available payload or Int.
for lengthBytes: [UInt8] in [[0x7f], Array(repeating: 0xff, count: 8) + [0x7f],
                              Array(repeating: 0x80, count: 9) + [0x01]] {
    let payload = (proto + Data([0x1a]) + Data(lengthBytes)).base64EncodedString()
    let message = IncomingMessage.parse(["title": "Taylor", "options": ["body": "hi", "data": payload]])
    expect(message?.conversationID, "98765432", "length overflow preserves earlier protobuf fields: \(lengthBytes)")
}

expect(IncomingMessage.parse(["title": "", "options": [:]]) == nil, true, "empty payload rejected")

// Automatic handling gates every alert path on a successful copy.
let otp = IncomingMessage(title: "Acme", body: "Your verification code is 482913.")
var copied: [String] = []
expect(otp.handleAutomaticOTP(enabled: true) { copied.append($0); return true }, true, "auto-copied OTP skips normal alerts")
expect(copied, ["482913"], "automatic handling copies once")
expect(otp.handleAutomaticOTP(enabled: false) { _ in failures += 1; return true }, false, "disabled auto-copy keeps normal alerts")
expect(otp.handleAutomaticOTP(enabled: true) { _ in false }, false, "failed clipboard write keeps normal alerts")
expect(m1!.handleAutomaticOTP(enabled: true) { _ in failures += 1; return true }, false, "ordinary messages keep normal alerts")

// Never mutate a conversation based on a guessed protobuf ID.
expect(m1?.trustedConversationID, "12345", "tag ID is trusted for mark-read")
expect(m3?.trustedConversationID, nil, "protobuf ID is not trusted for mark-read")
let explicit = IncomingMessage.parse(["title": "Acme", "options": ["body": otp.body, "data": ["conversationId": "12345"]]])
expect(explicit?.trustedConversationID, "12345", "dictionary ID is trusted for mark-read")
expect(m2?.trustedConversationID, nil, "missing ID cannot be used for mark-read")
let roundTrip = try! JSONDecoder().decode(IncomingMessage.self, from: JSONEncoder().encode(m1!))
expect(roundTrip.trustedConversationID, "12345", "trusted ID survives notification encoding")
let oldNotification = Data(#"{"title":"Acme","body":"hi","conversationID":"12345"}"#.utf8)
expect((try? JSONDecoder().decode(IncomingMessage.self, from: oldNotification))?.trustedConversationID, nil, "old notifications decode without a trusted ID")

// Notifications can share a thread identifier based on their display name alone.
let older = Date(timeIntervalSince1970: 1)
let newer = Date(timeIntervalSince1970: 2)
let tapped = NotificationReadCandidate(identifier: "tapped", date: older, message: IncomingMessage(title: "Alex", body: "See you soon"))
let otherAlex = NotificationReadCandidate(identifier: "other", date: newer, message: IncomingMessage(title: "Alex", body: "Are we still meeting?"))
let ambiguousThread = tapped.markReadSelection(in: [tapped, otherAlex])
expect(ambiguousThread.message, tapped.message, "mark-read for a name-only thread uses the tapped message")
expect(ambiguousThread.identifiersToRemove(after: "read"), ["tapped"], "mark-read leaves another same-name alert delivered")

let trustedTapped = NotificationReadCandidate(identifier: "tapped", date: older, message: m1!)
var newerMessage = m1!
newerMessage.body = "Another message in the same conversation"
let trustedNewest = NotificationReadCandidate(identifier: "newest", date: newer, message: newerMessage)
var guessedMessage = newerMessage
guessedMessage.trustedConversationID = nil
guessedMessage.body = "Message with the same guessed ID"
let guessed = NotificationReadCandidate(identifier: "guessed", date: Date(timeIntervalSince1970: 3), message: guessedMessage)
let verifiedThread = trustedTapped.markReadSelection(in: [trustedTapped, trustedNewest, guessed])
expect(verifiedThread.message, newerMessage, "mark-read uses the latest preview for a verified thread")

for result: String? in ["draft-present", "interrupted", "timeout", nil] {
    expect(verifiedThread.identifiersToRemove(after: result), [], "keeps alerts after mark-read failure: \(result ?? "script error")")
}
for result in ["read", "already-read"] {
    expect(Set(verifiedThread.identifiersToRemove(after: result)), ["tapped", "newest"], "clears verified alerts after \(result)")
}

var phoneStatus = PhoneStatusNotifications()
expect(phoneStatus.shouldPost(online: false, enabled: false), false, "muted phone outage posts nothing")
expect(phoneStatus.shouldPost(online: true, enabled: true), false, "re-enabling phone alerts does not announce an unreported recovery")
expect(phoneStatus.shouldPost(online: false, enabled: true), true, "enabled phone outage posts")
expect(phoneStatus.shouldPost(online: true, enabled: true), true, "reported phone outage gets a recovery notice")
expect(phoneStatus.shouldPost(online: false, enabled: true), true, "a second phone outage posts")
expect(phoneStatus.shouldPost(online: true, enabled: false), false, "muted phone recovery posts nothing")
expect(phoneStatus.shouldPost(online: false, enabled: false), false, "a later muted phone outage posts nothing")
expect(phoneStatus.shouldPost(online: true, enabled: true), false, "a muted recovery consumes its prior outage")

print(failures == 0 ? "All tests passed" : "\(failures) test(s) failed")
exit(failures == 0 ? 0 : 1)

import Foundation

/// Finds one-time codes in incoming message text. Texty ships per-language keyword and
/// prefix/suffix regex tables (en, fr, es, de, ja, ru, zh-Hans, pt-BR, ko, it); this is a
/// compact equivalent: a message must contain an OTP keyword, and the code nearest that
/// keyword wins.
enum OTPExtractor {
    private static let keywords: [String] = [
        // English
        "code", "otp", "passcode", "password", "pin", "verification", "verify", "one-time",
        "one time", "security code", "login", "log in", "sign in", "authentication", "2fa", "token",
        // French / Spanish / Portuguese / Italian / German
        "code de", "mot de passe", "código", "codigo", "contraseña", "senha", "codice",
        "verifica", "bestätigung", "passwort", "anmeldung", "verifizierung", "einmal",
        "bestätigungscode", "verifizierungscode", "sicherheitscode", "einmalcode",
        // Russian
        "код", "пароль",
    ]

    private static let keywordRegex: NSRegularExpression = {
        let words = keywords.map(NSRegularExpression.escapedPattern(for:)).joined(separator: "|")
        // Japanese, Chinese, and Korean keywords can occur without spaces.
        let unspaced = "認証|確認コード|コード|验证码|驗證碼|校验码|动态码|인증|인증번호"
        // A lookahead includes overlapping keywords such as "security code" and "code".
        return try! NSRegularExpression(
            pattern: #"(?=(?<![\p{L}\p{M}])(?:\#(words))(?![\p{L}\p{M}])|(?:\#(unspaced)))"#,
            options: [.caseInsensitive])
    }()

    private static let codeRegex = try! NSRegularExpression(
        pattern: #"(?<![\w-])((?:[A-Z]{1,3}-)?\d{4,8}|\d{3}[ -]\d{3})(?![\w-])"#,
        options: [])

    private static let postalCodeRegex = try! NSRegularExpression(
        pattern: #"\b(?:postal|zip)\h+code\b(?:\h+is\b)?\h*[:=]?\h*(?:\d{5}-\d{4}|\d{4,8})(?![\w-])"#,
        options: [.caseInsensitive])

    private static let dateRegex: NSRegularExpression = {
        let year = #"(?:19|20|21)\d{2}"#
        let yearFirst = #"\#(year)([/.-])\d{1,2}\1\d{1,2}"#
        let yearLast = #"\d{1,2}([/.-])\d{1,2}\2\#(year)"#
        let monthAndYear = #"(?:0?[1-9]|1[0-2])/\#(year)"#
        return try! NSRegularExpression(pattern: #"(?<!\d)(?:\#(yearFirst)|\#(yearLast)|\#(monthAndYear))(?!\d)"#)
    }()

    static func extract(from text: String) -> String? {
        let normalized = text.precomposedStringWithCanonicalMapping
        let ns = normalized as NSString
        // Compare keyword and code offsets in UTF-16 on the same normalized text.
        let range = NSRange(location: 0, length: ns.length)
        let postalRanges = postalCodeRegex.matches(in: normalized, range: range).map(\.range)
        func isPostal(_ offset: Int) -> Bool {
            postalRanges.contains { NSLocationInRange(offset, $0) }
        }
        // Ignore both the generic cue and its number, without hiding a separate OTP.
        let keywordOffsets = keywordRegex.matches(in: normalized, range: range)
            .map { $0.range.location }.filter { !isPostal($0) }
        guard !keywordOffsets.isEmpty else { return nil }

        let dateRanges = dateRegex.matches(in: normalized, range: range).map(\.range)
        let matches = codeRegex.matches(in: normalized, range: range)
        let candidates: [(code: String, location: Int)] = matches.compactMap { m in
            guard !isPostal(m.range.location),
                  !dateRanges.contains(where: { NSIntersectionRange(m.range, $0).length > 0 }) else { return nil }
            var code = ns.substring(with: m.range(at: 1))
            if code.contains("-"), let dash = code.lastIndex(of: "-"),
               code[code.startIndex..<dash].allSatisfy({ $0.isLetter }) {
                code = String(code[code.index(after: dash)...]) // "G-123456" -> "123456"
            }
            code = code.replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "-", with: "")
            guard code.count >= 4, code.count <= 8 else { return nil }
            return (code, m.range.location)
        }
        guard !candidates.isEmpty else { return nil }

        return candidates.min { a, b in
            distance(a.location, keywordOffsets) < distance(b.location, keywordOffsets)
        }?.code
    }

    private static func distance(_ loc: Int, _ offsets: [Int]) -> Int {
        offsets.map { abs($0 - loc) }.min() ?? Int.max
    }
}

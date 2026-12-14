import AuthenticationServices
import CryptoKit
import Foundation
import Security
import SwiftUI

/**
 * Reads busy times from Google Calendar so Grandma plans quick dinners on busy nights (web: src/lib/gcal.ts).
 *
 * The household signs in with Google in a secure browser sheet and grants free/busy access only:
 * Grandma sees when they are busy, never what the events are. OAuth 2.0 for installed apps with PKCE,
 * talking to Google directly. iOS OAuth clients have no secret, so nothing goes through the Worker.
 * The refresh token is kept in the Keychain; access tokens live in memory only.
 */
enum GoogleConfig {
    /// The iOS OAuth client ID from Google Cloud Console (client type "iOS", bundle ID com.yogeandblub.hearth),
    /// e.g. "1234-abcd.apps.googleusercontent.com". Public by design. Empty = only the sample calendar is offered.
    static let clientID = ""

    static var isSetUp: Bool { !clientID.isEmpty }
    /// Google's redirect for iOS clients is the client ID reversed
    static var redirectScheme: String { "com.googleusercontent.apps." + clientID.replacingOccurrences(of: ".apps.googleusercontent.com", with: "") }
    static var redirectURI: String { redirectScheme + ":/oauth2redirect" }
}

/// A stretch of time the calendar says is taken
struct BusyBlock: Codable, Hashable {
    var start: Date
    var end: Date
}

/// What the calendar said at the last sync
struct CalendarSync: Codable {
    enum Source: String, Codable { case google, sample }
    var source: Source
    var blocks: [BusyBlock]
    var syncedAt: Date
}

enum CalendarError: LocalizedError {
    case notSetUp, cancelled, signedOut, google(String)
    var errorDescription: String? {
        switch self {
        case .notSetUp: "Google Calendar isn't set up in this build yet."
        case .cancelled: "The Google window was closed before connecting."
        case .signedOut: "Google signed Hearth out. Connect again to keep your calendar in sync."
        case let .google(message): message
        }
    }
}

@MainActor
enum GoogleCalendar {
    static let scope = "https://www.googleapis.com/auth/calendar.freebusy"
    private static var access: (token: String, expires: Date)?

    static var isConnected: Bool { Keychain.refreshToken != nil }

    /// Opens Google's sign-in and keeps the refresh token. `session` comes from the SwiftUI environment.
    static func connect(using session: WebAuthenticationSession) async throws {
        guard GoogleConfig.isSetUp else { throw CalendarError.notSetUp }
        let verifier = randomURLSafe(48)
        let challenge = Data(SHA256.hash(data: Data(verifier.utf8))).base64URL
        var url = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        url.queryItems = [
            .init(name: "client_id", value: GoogleConfig.clientID),
            .init(name: "redirect_uri", value: GoogleConfig.redirectURI),
            .init(name: "response_type", value: "code"),
            .init(name: "scope", value: scope),
            .init(name: "code_challenge", value: challenge),
            .init(name: "code_challenge_method", value: "S256"),
        ]
        let callback: URL
        do {
            callback = try await session.authenticate(using: url.url!, callbackURLScheme: GoogleConfig.redirectScheme)
        } catch {
            throw CalendarError.cancelled
        }
        let query = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        guard let code = query.first(where: { $0.name == "code" })?.value else {
            throw CalendarError.google(query.first(where: { $0.name == "error" })?.value == "access_denied"
                ? "Calendar access wasn't granted." : "Google didn't finish signing in.")
        }
        let t = try await token(["grant_type": "authorization_code", "code": code, "code_verifier": verifier, "redirect_uri": GoogleConfig.redirectURI])
        guard let refresh = t.refresh_token else { throw CalendarError.google("Google didn't return a sign-in that lasts. Try connecting again.") }
        Keychain.refreshToken = refresh
        access = (t.access_token, .now.addingTimeInterval(TimeInterval(t.expires_in)))
    }

    /// Forgets the sign-in here and asks Google to revoke it
    static func disconnect() async {
        if let refresh = Keychain.refreshToken {
            var req = URLRequest(url: URL(string: "https://oauth2.googleapis.com/revoke")!)
            req.httpMethod = "POST"
            req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            req.httpBody = "token=\(refresh)".data(using: .utf8)
            _ = try? await URLSession.shared.data(for: req)
        }
        Keychain.refreshToken = nil
        access = nil
    }

    /// Busy blocks on the primary calendar for this week and next (Monday to Monday)
    static func fetchBusy() async throws -> [BusyBlock] {
        let token = try await validToken()
        var req = URLRequest(url: URL(string: "https://www.googleapis.com/calendar/v3/freeBusy")!)
        req.httpMethod = "POST"
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let iso = ISO8601DateFormatter()
        let body: [String: Any] = [
            "timeMin": iso.string(from: Days.date(.this, 0)),
            "timeMax": iso.string(from: Days.date(.next, 7)),
            "items": [["id": "primary"]],
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await URLSession.shared.data(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 401 { access = nil; throw CalendarError.signedOut }
        guard status == 200 else { throw CalendarError.google("Google Calendar answered \(status). Try again in a moment.") }

        struct FreeBusy: Decodable {
            struct Cal: Decodable { struct Span: Decodable { let start: String; let end: String }; let busy: [Span] }
            let calendars: [String: Cal]
        }
        let parsed = try JSONDecoder().decode(FreeBusy.self, from: data)
        return (parsed.calendars["primary"]?.busy ?? []).compactMap { s in
            guard let a = iso.date(from: s.start), let b = iso.date(from: s.end) else { return nil }
            return BusyBlock(start: a, end: b)
        }
    }

    /// A made-up fortnight of commitments, for trying the flow without a Google account
    static func sampleBusy() -> [BusyBlock] {
        func at(_ day: Int, _ from: Int, _ to: Int) -> BusyBlock {
            let d = Days.date(day < 7 ? .this : .next, day % 7)
            let cal = Calendar.current
            return BusyBlock(start: cal.date(bySettingHour: from, minute: 0, second: 0, of: d)!,
                             end: cal.date(bySettingHour: to, minute: 0, second: 0, of: d)!)
        }
        return [at(0, 9, 17), at(1, 17, 19), at(3, 18, 20), at(4, 12, 13), at(8, 17, 20), at(9, 9, 10), at(11, 19, 21), at(12, 16, 18)]
    }

    // MARK: Tokens

    private struct TokenResponse: Decodable {
        let access_token: String
        let expires_in: Int
        let refresh_token: String?
    }

    private static func validToken() async throws -> String {
        if let a = access, a.expires > .now.addingTimeInterval(60) { return a.token }
        guard let refresh = Keychain.refreshToken else { throw CalendarError.signedOut }
        do {
            let t = try await token(["grant_type": "refresh_token", "refresh_token": refresh])
            access = (t.access_token, .now.addingTimeInterval(TimeInterval(t.expires_in)))
            return t.access_token
        } catch CalendarError.signedOut {
            Keychain.refreshToken = nil // revoked or expired: the household has to connect again
            throw CalendarError.signedOut
        }
    }

    private static func token(_ form: [String: String]) async throws -> TokenResponse {
        var req = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var all = form; all["client_id"] = GoogleConfig.clientID
        var c = URLComponents(); c.queryItems = all.map { URLQueryItem(name: $0.key, value: $0.value) }
        req.httpBody = c.percentEncodedQuery?.data(using: .utf8)
        let (data, response) = try await URLSession.shared.data(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 400 || status == 401, String(decoding: data, as: UTF8.self).contains("invalid_grant") { throw CalendarError.signedOut }
        guard status == 200 else { throw CalendarError.google("Google sign-in answered \(status). Try again.") }
        return try JSONDecoder().decode(TokenResponse.self, from: data)
    }

    private static func randomURLSafe(_ bytes: Int) -> String {
        var b = [UInt8](repeating: 0, count: bytes)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes, &b)
        return Data(b).base64URL
    }
}

// MARK: - Busy nights

enum BusyNights {
    /**
     * Does this day's calendar leave too little time to cook a proper dinner?
     * Gets the busy blocks that touch the given day (any time, any length).
     *
     * Default rule, the same as the website's: a commitment that overlaps 5 to 8 pm makes it a busy night.
     * Tune this to how the household actually lives: a late meeting that ends at 5:15 might not matter,
     * while a full day of meetings might leave nobody wanting to cook.
     */
    static func isBusyEvening(_ blocks: [BusyBlock], on day: Date) -> Bool {
        let cal = Calendar.current
        let from = cal.date(bySettingHour: 17, minute: 0, second: 0, of: day)!
        let to = cal.date(bySettingHour: 20, minute: 0, second: 0, of: day)!
        return blocks.contains { $0.start < to && $0.end > from }
    }

    /// The blocks that touch one day, cut to that day
    static func blocks(_ all: [BusyBlock], on day: Date) -> [BusyBlock] {
        let cal = Calendar.current
        let start = cal.startOfDay(for: day)
        let end = cal.date(byAdding: .day, value: 1, to: start)!
        return all.filter { $0.start < end && $0.end > start }
            .map { BusyBlock(start: max($0.start, start), end: min($0.end, end)) }
            .sorted { $0.start < $1.start }
    }

    /// "5 PM – 8 PM", or "All day"
    static func describe(_ b: BusyBlock, on day: Date) -> String {
        let cal = Calendar.current
        if b.start <= cal.startOfDay(for: day) && b.end >= cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: day))! { return "All day" }
        let f = Date.FormatStyle().hour(.defaultDigits(amPM: .abbreviated)).minute()
        let t = { (d: Date) in d.formatted(f).replacingOccurrences(of: ":00", with: "") }
        return "\(t(b.start)) – \(t(b.end))"
    }

    /// Busy nights for this week and next, as day indexes (0 = Monday)
    static func nights(_ all: [BusyBlock]) -> [Week: [Int]] {
        var out: [Week: [Int]] = [.this: [], .next: []]
        for week in [Week.this, .next] {
            for d in 0..<7 {
                let day = Days.date(week, d)
                if isBusyEvening(blocks(all, on: day), on: day) { out[week, default: []].append(d) }
            }
        }
        return out
    }
}

// MARK: - Keychain

private enum Keychain {
    private static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "com.yogeandblub.hearth.google",
        kSecAttrAccount as String: "refresh-token",
    ]

    static var refreshToken: String? {
        get {
            var q = query
            q[kSecReturnData as String] = true
            q[kSecMatchLimit as String] = kSecMatchLimitOne
            var out: CFTypeRef?
            guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
            return String(decoding: d, as: UTF8.self)
        }
        set {
            SecItemDelete(query as CFDictionary)
            guard let newValue else { return }
            var q = query
            q[kSecValueData as String] = Data(newValue.utf8)
            q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            SecItemAdd(q as CFDictionary, nil)
        }
    }
}

private extension Data {
    var base64URL: String {
        base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }
}

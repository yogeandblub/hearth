import AuthenticationServices
import CryptoKit
import Foundation
import Security
import SwiftUI

/**
 * Reads the primary Google Calendar so Grandma can plan around events.
 *
 * The household grants read-only event access via installed-app OAuth with PKCE.
 * Sign-in and calendar sync talk to Google directly. Chat can include the cached event details.
 * The refresh token is kept in the Keychain; access tokens live in memory only.
 */
enum GoogleConfig {
    /// The iOS OAuth client ID from Google Cloud Console (client type "iOS", bundle ID com.yogeandblub.hearth),
    /// e.g. "1234-abcd.apps.googleusercontent.com". Public by design. Empty = only the sample calendar is offered.
    static let clientID = "156690484328-ep33hdlt6d0hf3jpdfo2trrnopihfpoa.apps.googleusercontent.com"

    static var isSetUp: Bool { !clientID.isEmpty }
    /// Google's redirect for iOS clients is the client ID reversed
    static var redirectScheme: String { "com.googleusercontent.apps." + clientID.replacingOccurrences(of: ".apps.googleusercontent.com", with: "") }
    static var redirectURI: String { redirectScheme + ":/oauth2redirect" }
}

/// An event on the calendar (older saves only have the times). Free events, all-day ones and those the
/// household declined are kept to show and read, but don't make a day busy.
struct BusyBlock: Codable, Hashable {
    var start: Date
    var end: Date
    var title: String? = nil
    var notes: String? = nil    // the event's description, as plain text
    var location: String? = nil
    var allDay: Bool? = nil
    var free: Bool? = nil       // marked "free" in Google, or declined

    /// Counts toward busy days
    var takesTime: Bool { allDay != true && free != true }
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
        case .signedOut: "Google signed Kitchenfolk out. Connect again to keep your calendar in sync."
        case let .google(message): message
        }
    }
}

@MainActor
enum GoogleCalendar {
    static let scope = "https://www.googleapis.com/auth/calendar.events.readonly"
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

    /**
     * Events on the primary calendar for this week and next (Monday to Monday), with their titles,
     * descriptions and places, so Grandma can show them and plan around them (eating out, a potluck, a late
     * practice). Repeating events come back as single occurrences. Cancelled events are dropped; free and
     * declined ones are kept but marked, so they don't make a day busy.
     */
    static func fetchBusy() async throws -> [BusyBlock] {
        let token = try await validToken()
        let iso = ISO8601DateFormatter()
        var url = URLComponents(string: "https://www.googleapis.com/calendar/v3/calendars/primary/events")!
        url.queryItems = [
            .init(name: "timeMin", value: iso.string(from: Days.date(.this, 0))),
            .init(name: "timeMax", value: iso.string(from: Days.date(.next, 7))),
            .init(name: "singleEvents", value: "true"),
            .init(name: "orderBy", value: "startTime"),
            .init(name: "maxResults", value: "250"),
        ]
        var req = URLRequest(url: url.url!)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 401 { access = nil; throw CalendarError.signedOut }
        if status == 403, String(decoding: data, as: UTF8.self).contains("insufficient") {
            // Connected before Hearth read events (free/busy only): it needs the new permission
            access = nil
            Keychain.refreshToken = nil
            throw CalendarError.signedOut
        }
        guard status == 200 else { throw CalendarError.google("Google Calendar answered \(status). Try again in a moment.") }

        struct Events: Decodable {
            struct Time: Decodable { let dateTime: String?; let date: String? }
            struct Attendee: Decodable {
                let isYou: Bool?
                let responseStatus: String?
                enum CodingKeys: String, CodingKey { case isYou = "self", responseStatus }
            }
            struct Item: Decodable {
                let status: String?
                let summary: String?
                let description: String?
                let location: String?
                let start: Time?
                let end: Time?
                let transparency: String?
                let eventType: String?
                let attendees: [Attendee]?
            }
            let items: [Item]?
        }
        let day = DateFormatter()
        day.dateFormat = "yyyy-MM-dd"
        day.timeZone = .current
        let precise = ISO8601DateFormatter()
        precise.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        func date(_ t: Events.Time?) -> (Date, Bool)? {
            if let s = t?.dateTime, let d = iso.date(from: s) ?? precise.date(from: s) { return (d, false) }
            if let s = t?.date, let d = day.date(from: s) { return (d, true) }
            return nil
        }
        let parsed = try JSONDecoder().decode(Events.self, from: data)
        return (parsed.items ?? []).compactMap { e -> BusyBlock? in
            guard e.status != "cancelled", e.eventType != "workingLocation",
                  let from = date(e.start), let to = date(e.end) else { return nil }
            let (start, allDay, end) = (from.0, from.1, to.0)
            let declined = e.attendees?.contains { $0.isYou == true && $0.responseStatus == "declined" } ?? false
            return BusyBlock(start: start, end: end, title: e.summary?.trimmingCharacters(in: .whitespacesAndNewlines),
                             notes: e.description.map(plainText), location: e.location, allDay: allDay,
                             free: e.transparency == "transparent" || declined)
        }
    }

    /// Google descriptions can hold HTML: keep the words and line breaks, at most 1,000 characters
    private static func plainText(_ html: String) -> String {
        var t = html.replacingOccurrences(of: #"<br\s*/?>|</p>|</li>"#, with: "\n", options: [.regularExpression, .caseInsensitive])
        t = t.replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
        for (a, b) in ["&amp;": "&", "&lt;": "<", "&gt;": ">", "&quot;": "\"", "&#39;": "'", "&nbsp;": " "] { t = t.replacingOccurrences(of: a, with: b) }
        t = t.replacingOccurrences(of: #"\n{3,}"#, with: "\n\n", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
        return String(t.prefix(1000))
    }

    /// A made-up fortnight of events, for trying the flow without a Google account. Some ask Grandma to do
    /// something: a dinner out, a lunch out, a potluck to bring a dish to.
    static func sampleBusy() -> [BusyBlock] {
        func at(_ day: Int, _ from: Int, _ to: Int, _ title: String, _ notes: String? = nil, _ place: String? = nil) -> BusyBlock {
            let d = Days.date(day < 7 ? .this : .next, day % 7)
            let cal = Calendar.current
            return BusyBlock(start: cal.date(bySettingHour: from, minute: 0, second: 0, of: d)!,
                             end: cal.date(bySettingHour: to, minute: 0, second: 0, of: d)!,
                             title: title, notes: notes, location: place, allDay: false, free: false)
        }
        return [
            at(0, 9, 17, "Team offsite", "Lunch is catered.", "Downtown office"),
            at(1, 17, 19, "Soccer practice", "Pick up Maya at 7."),
            at(3, 19, 21, "Dinner at Sam's", "Sam's birthday. Bring a card."),
            at(4, 12, 13, "Lunch with Priya", nil, "Tartine"),
            at(8, 17, 20, "Parent-teacher evening"),
            at(9, 9, 10, "Dentist"),
            at(11, 19, 21, "Date night", "Reservation at 7:30.", "Nopa"),
            at(12, 16, 18, "Holiday potluck", "Everyone brings a dish. We signed up for a side."),
        ]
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
        return blocks.contains { $0.takesTime && $0.start < to && $0.end > from }
    }

    /**
     * A busy day: the evening is taken (no time to cook dinner), or the morning is (7 to 9 am: no time for
     * breakfast), or meetings fill most of the working day (6 hours or more between 8 am and 6 pm, so
     * nobody wants to cook after). Grandma then plans quick or made-ahead meals all day.
     */
    static func isBusyDay(_ blocks: [BusyBlock], on day: Date) -> Bool {
        let cal = Calendar.current
        func at(_ h: Int) -> Date { cal.date(bySettingHour: h, minute: 0, second: 0, of: day)! }
        let blocks = blocks.filter(\.takesTime)
        let morning = blocks.contains { $0.start < at(9) && $0.end > at(7) }
        if morning || isBusyEvening(blocks, on: day) { return true }
        let workStart = at(8), workEnd = at(18)
        var countedThrough = workStart
        var worked: TimeInterval = 0
        for block in blocks.sorted(by: { $0.start < $1.start }) {
            let from = max(block.start, countedThrough)
            let to = min(block.end, workEnd)
            guard to > from else { continue }
            worked += to.timeIntervalSince(from)
            countedThrough = to
        }
        return worked >= 6 * 3600
    }

    /// The blocks that touch one day, cut to that day
    static func blocks(_ all: [BusyBlock], on day: Date) -> [BusyBlock] {
        let cal = Calendar.current
        let start = cal.startOfDay(for: day)
        let end = cal.date(byAdding: .day, value: 1, to: start)!
        return all.filter { $0.start < end && $0.end > start }
            .map { b in var cut = b; cut.start = max(b.start, start); cut.end = min(b.end, end); return cut } // keeps title and notes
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
                if isBusyDay(blocks(all, on: day), on: day) { out[week, default: []].append(d) }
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

import Foundation
import Supabase

enum HostFailure: LocalizedError {
    case disabled, unavailable, stale, location, exhausted

    var errorDescription: String? {
        switch self {
        case .disabled: "Sharing isn’t configured for this build. Your draft is saved."
        case .unavailable: "Couldn’t sync your plan. Check your connection and try again."
        case .stale: "The plan changed. Refresh before making another change."
        case .location: "Allow location in Settings or choose an area to search."
        case .exhausted: "No more matches nearby. Try a wider search or change your preferences."
        }
    }
}

@MainActor
protocol OutingService {
    func read(_ id: UUID) async throws -> (Outing, URL)
    func save(_ plan: Outing) async throws -> (Outing, URL)
    func delete(_ id: UUID) async throws
}

@MainActor
final class InvitationService: OutingService {
    private var authClient: SupabaseClient?
    static var local: Bool {
        #if DEBUG && targetEnvironment(simulator)
            ProcessInfo.processInfo.arguments.contains("-LocalInvites")
        #else
            false
        #endif
    }

    private func request(_ id: UUID, method: String, plan: Outing? = nil) async throws -> (Data, URL) {
        let base: URL
        let bearer: String
        #if DEBUG && targetEnvironment(simulator)
            if Self.local {
                base = URL(string: "http://127.0.0.1:8787")!
                bearer = "simulator"
            } else {
                (base, bearer) = try await credentials()
            }
        #else
            (base, bearer) = try await credentials()
        #endif
        let endpoint = Self.local ? base : base.appending(path: "functions/v1/invites")
        var request = URLRequest(url: endpoint.appending(path: "api/outings/\(id.uuidString)"), timeoutInterval: 12)
        request.httpMethod = method
        request.setValue("Bearer \(bearer)", forHTTPHeaderField: "Authorization")
        if let plan {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            var payload = plan
            payload.replies = []
            request.httpBody = try encoder.encode(payload)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            if (response as? HTTPURLResponse)?.statusCode == 409 { throw HostFailure.stale }
            throw HostFailure.unavailable
        }
        return (data, base)
    }

    private func credentials() async throws -> (URL, String) {
        guard let origin = BuildSettings.value("PLOTWIST_ORIGIN"), BuildSettings.publicOrigin(origin) != nil,
            let project = BuildSettings.value("PLOTWIST_SUPABASE_URL"), let url = BuildSettings.publicOrigin(project),
            let key = BuildSettings.value("PLOTWIST_SUPABASE_KEY"), key.hasPrefix("sb_publishable_")
        else { throw HostFailure.disabled }
        let client = authClient ?? SupabaseClient(supabaseURL: url, supabaseKey: key)
        authClient = client
        if client.auth.currentSession == nil { _ = try await client.auth.signInAnonymously() }
        return (url, try await client.auth.session.accessToken)
    }

    private func decode(_ response: (Data, URL)) throws -> (Outing, URL) {
        struct Link: Decodable { let path: String }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let path = try decoder.decode(Link.self, from: response.0).path
        let link: URL
        if Self.local {
            link = response.1.appending(path: path)
        } else {
            guard let origin = BuildSettings.value("PLOTWIST_ORIGIN"),
                let guestURL = BuildSettings.inviteURL(origin: origin, path: path)
            else { throw HostFailure.disabled }
            link = guestURL
        }
        return (try decoder.decode(Outing.self, from: response.0), link)
    }

    func read(_ id: UUID) async throws -> (Outing, URL) {
        try await decode(request(id, method: "GET"))
    }

    func save(_ plan: Outing) async throws -> (Outing, URL) {
        try await decode(request(plan.id, method: "PUT", plan: plan))
    }

    func delete(_ id: UUID) async throws {
        _ = try await request(id, method: "DELETE")
    }
}

enum BuildSettings {
    static func value(_ key: String) -> String? {
        let bundled = Bundle.main.object(forInfoDictionaryKey: key) as? String
        return [bundled, ProcessInfo.processInfo.environment[key]].compactMap { $0 }
            .first { !$0.isEmpty && !$0.hasPrefix("$(") }
    }

    static func inviteURL(origin: String, path: String) -> URL? {
        guard publicOrigin(origin) != nil,
            path.range(of: #"^/p/[A-Za-z0-9_-]{43}$"#, options: .regularExpression) != nil
        else { return nil }
        // Only the browser sees the fragment. Host credentials go solely to Supabase.
        return URL(string: origin + "/Plotwist/#" + path.dropFirst(3))
    }

    static func publicOrigin(_ value: String) -> URL? {
        guard let url = URL(string: value), let host = url.host,
            value == "https://"+host, host == host.lowercased(),
            !host.hasSuffix(".localhost"),
            host.range(of: #"^([a-z0-9]([a-z0-9-]*[a-z0-9])?\.)+[a-z]{2,}$"#, options: .regularExpression) != nil
        else { return nil }
        return url
    }
}

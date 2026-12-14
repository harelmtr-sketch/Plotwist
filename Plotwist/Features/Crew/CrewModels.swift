import CoreLocation

struct Crew: Decodable {
    let id, host_id, name, invite_code: String
}

struct Member: Decodable {
    struct Profile: Decodable { let display_name: String? }
    let user_id: String
    let is_ready: Bool
    let lat, lon: Double?
    let city, country: String?
    let profiles: Profile

    func location(host: String) -> CrewMemberLocation {
        let point = lat.flatMap { y in lon.map { CLLocationCoordinate2D(latitude: y, longitude: $0) } }
        let key = city.flatMap { name in country.map { CityKey(locality: name, countryCode: $0) } }
        return CrewMemberLocation(isHost: user_id == host, ready: is_ready, sharedCoordinate: point, city: key)
    }
}

struct SharedLocations: MemberLocationProvider {
    let members: [Member]
    let host: String

    func locations(for participants: [SessionStore.Participant]) async -> [CrewMemberLocation] {
        members.map { $0.location(host: host) }
    }
}

struct Ballot: Codable {
    let session_id, pick_id, user_id, vote: String
}

struct Pick: Codable {
    let id, session_id, name, category: String
    let lat, lon: Double
    let distance_m, rank: Int
    let shown_at: String?

    @MainActor var place: Place {
        Place(name: name, point: .init(latitude: lat, longitude: lon), distance: Double(distance_m))
    }
}

struct Round: Decodable {
    let id, status: String
    let spins_left: Int
    let picks: [Pick]
    let votes: [Ballot]

    // Each spin owns a block of ranks. The host persists the draw order so
    // a relaunch can resume with the same alternatives and spin budget.
    static let stride = 1000
    var draw: [Pick] {
        picks.filter { $0.rank / Self.stride == SessionStore.spinLimit - spins_left }
            .sorted { $0.rank < $1.rank }
    }
    var current: Pick? { draw.last { $0.shown_at != nil } }
    var alternative: Pick? { draw.first { $0.shown_at == nil } }
}

enum CrewDecision: Equatable {
    case wait, advance, approve, lobby, end

    static func resolve(host: Bool, members: Int, likes: Int, dislikes: Int,
                        alternative: Bool, remaining: Int) -> Self {
        guard host, members > 0 else { return .wait }
        if dislikes > members / 2 {
            if alternative { return .advance }
        } else {
            guard likes + dislikes == members else { return .wait }
            if likes > members / 2 { return .approve }
        }
        return remaining > 0 ? .lobby : .end
    }
}

import CoreLocation
import Supabase

@MainActor
final class CrewAPI {
    private let client = SupabaseClient(
        supabaseURL: URL(string: "https://jrecbwewnacuuucqeysw.supabase.co")!,
        supabaseKey: "sb_publishable_7E8Qqy0HUAZzp6bfqRXz0Q_1FLqF6r4"
    )
    private let location = HostLocation()
    private let resolver = CityResolver()
    private(set) var userID = ""

    func authenticate() async throws {
        if client.auth.currentSession == nil {
            _ = try await client.auth.signInAnonymously()
        }
        userID = try await client.auth.session.user.id.uuidString.lowercased()
    }

    func restore(_ id: String) async throws -> Crew? {
        let rows: [Crew] = try await client.from("crews").select().eq("id", value: id).execute().value
        return rows.first
    }

    func enter(name: String, value: String, joining: Bool) async throws -> Crew {
        try await client.from("profiles").update(["display_name": name]).eq("id", value: userID).execute()
        return try await client.rpc(joining ? "join_crew" : "create_crew",
                                    params: [joining ? "p_invite_code" : "p_name": value]).execute().value
    }

    func leave(_ crew: Crew) async throws {
        if crew.host_id == userID {
            try await client.from("crews").delete().eq("id", value: crew.id).execute()
        } else {
            try await client.from("crew_members").delete().eq("crew_id", value: crew.id)
                .eq("user_id", value: userID).execute()
        }
    }

    enum LocationError: LocalizedError {
        case unavailable
        var errorDescription: String? { "Allow location in Settings and try again to ready up." }
    }

    func ready(_ ready: Bool, crew: Crew) async throws {
        var fields: [String: AnyJSON] = ["is_ready": .bool(ready), "lat": .null, "lon": .null,
                                        "city": .null, "country": .null, "location_updated_at": .null]
        if ready {
            guard let point = await location.coordinate() else { throw LocationError.unavailable }
            fields["lat"] = .double(point.latitude)
            fields["lon"] = .double(point.longitude)
            fields["location_updated_at"] = .string(Date.now.ISO8601Format())
            if let city = await resolver.city(at: point) {
                fields["city"] = .string(city.locality)
                fields["country"] = .string(city.countryCode)
            }
        }
        try await client.from("crew_members").update(fields).eq("crew_id", value: crew.id)
            .eq("user_id", value: userID).execute()
    }

    func members(_ crew: Crew) async throws -> [Member] {
        try await client.from("crew_members").select("*,profiles(display_name)")
            .eq("crew_id", value: crew.id).order("joined_at").execute().value
    }

    func round(_ crew: Crew) async throws -> Round? {
        let rows: [Round] = try await client.from("sessions").select("*,picks(*),votes(*)")
            .eq("crew_id", value: crew.id).order("created_at", ascending: false).limit(1).execute().value
        return rows.first
    }

    func recent(_ crew: Crew) async throws -> Set<String> {
        struct Visit: Decodable { let place_key: String }
        let rows: [Visit] = try await client.from("visits").select("place_key").eq("crew_id", value: crew.id)
            .gt("visited_at", value: Date.now.addingTimeInterval(-30 * 86400).ISO8601Format()).execute().value
        return Set(rows.map(\.place_key))
    }

    func newRound(_ crew: Crew) async throws -> Round {
        guard crew.host_id == userID else { throw URLError(.noPermissionsToReadFile) }
        return try await client.from("sessions").insert(["crew_id": crew.id, "created_by": userID])
            .select("*,picks(*),votes(*)").single().execute().value
    }

    func spin(crew: Crew, round: Round, origin: SearchOrigin, category: String, places: [Place]) async throws {
        guard userID == crew.host_id, round.status == "lobby", round.spins_left > 0 else { return }
        let left = round.spins_left - 1
        let base = (SessionStore.spinLimit - left) * Round.stride
        // If inserting succeeded but publishing failed, finish that draw on retry.
        var chosen = category
        if let saved = round.picks.first(where: { $0.rank == base }) {
            chosen = saved.category
        } else {
            var pool = places
            var random = SystemRandomNumberGenerator()
            var picks: [Pick] = []
            while let place = PlacePicker.candidate(from: pool, using: &random), picks.count < Round.stride {
                picks.append(Pick(id: UUID().uuidString, session_id: round.id, name: place.name, category: category,
                                  lat: place.coordinate.latitude, lon: place.coordinate.longitude,
                                  distance_m: Int(place.distance.rounded()), rank: base + picks.count,
                                  shown_at: picks.isEmpty ? Date.now.ISO8601Format() : nil))
                pool.removeAll { $0.id == place.id }
            }
            try await client.from("picks").insert(picks).execute()
        }
        let midpoint: Bool
        if case .midpoint = origin.reason { midpoint = true } else { midpoint = false }
        let update: [String: AnyJSON] = [
            "spins_left": .integer(left), "chosen_category": .string(chosen), "status": .string("voting"),
            "origin_lat": .double(origin.coordinate.latitude), "origin_lon": .double(origin.coordinate.longitude),
            "origin_mode": .string(midpoint ? "midpoint" : "host")
        ]
        try await client.from("sessions").update(update).eq("id", value: round.id)
            .eq("spins_left", value: round.spins_left).eq("status", value: "lobby").execute()
    }

    func vote(_ vote: SessionStore.Vote, pick: Pick) async throws {
        let ballot = Ballot(session_id: pick.session_id, pick_id: pick.id, user_id: userID,
                            vote: vote == .like ? "like" : "dislike")
        try await client.from("votes").upsert(ballot, onConflict: "pick_id,user_id").execute()
    }

    func transition(_ action: CrewDecision, crew: Crew, round: Round) async throws {
        guard userID == crew.host_id, round.status == "voting", let pick = round.current else { return }
        let status: String
        switch action {
        case .wait: return
        case .advance:
            guard let next = round.alternative else { return }
            try await client.from("picks").update(["shown_at": Date.now.ISO8601Format()])
                .eq("id", value: next.id).execute()
            status = "voting"
        case .approve:
            try await commitDestination(crew: crew, pick: pick)
            return
        case .lobby: status = "lobby"
        case .end: status = "cancelled"
        }
        // Picks aren't published. Touch the session after changing the visible pick.
        try await client.from("sessions").update(["status": status]).eq("id", value: round.id)
            .eq("status", value: "voting").execute()
    }

    static func missingCommitRPC(_ error: Error) -> Bool {
        if let error = error as? PostgrestError { return error.code == "PGRST202" }
        return (error as? HTTPError)?.response.statusCode == 404
    }

    private func commitDestination(crew: Crew, pick: Pick) async throws {
        do {
            try await client.rpc("commit_destination", params: [
                "p_session_id": pick.session_id, "p_pick_id": pick.id
            ]).execute()
        } catch where Self.missingCommitRPC(error) {
            // Before 0006, require a successful voting → locked transition before recording a visit.
            try await client.from("sessions").update(["status": "locked"])
                .eq("id", value: pick.session_id).eq("crew_id", value: crew.id)
                .eq("status", value: "voting").select("id").single().execute()
            let visit: [String: AnyJSON] = [
                "id": .string(pick.id), "crew_id": .string(crew.id), "session_id": .string(pick.session_id),
                "place_name": .string(pick.name), "place_key": .string(pick.place.id),
                "lat": .double(pick.lat), "lon": .double(pick.lon), "category": .string(pick.category)
            ]
            try await client.from("visits").upsert(visit, ignoreDuplicates: true).execute()
        }
    }

    func listen(_ crew: Crew, refresh: @escaping @MainActor @Sendable () -> Void) async throws {
        let channel = client.channel("crew-\(crew.id)-\(UUID())")
        let streams = ["crew_members", "sessions", "votes"].map { table in
            channel.postgresChange(AnyAction.self, table: table,
                                   filter: table == "votes" ? nil : .eq("crew_id", value: crew.id))
        }
        do {
            try await channel.subscribeWithError()
            await withTaskGroup(of: Void.self) { group in
                for stream in streams {
                    group.addTask { for await _ in stream { await refresh() } }
                }
                group.addTask {
                    for await state in channel.statusChange where state == .subscribed { await refresh() }
                }
                // Reconcile missed changes, including deletes without a filterable old row.
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .seconds(30)) } catch { break }
                    refresh()
                }
                group.cancelAll()
            }
        } catch {
            await client.removeChannel(channel)
            throw error
        }
        await client.removeChannel(channel)
    }
}

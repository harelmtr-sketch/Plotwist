import CoreLocation

@MainActor
protocol MemberLocationProvider {
    func locations(for participants: [SessionStore.Participant]) async -> [CrewMemberLocation]
}

final class DemoMemberLocationProvider: MemberLocationProvider {
    private let hostLocation = HostLocation()
    private let cities = CityResolver()

    func locations(for participants: [SessionStore.Participant]) async -> [CrewMemberLocation] {
        guard let host = await hostLocation.coordinate() else { return [] }
        var members: [CrewMemberLocation] = []
        for member in participants where member.ready {
            let point = coordinate(for: member, host: host)
            let city: CityKey? = if let point { await cities.city(at: point) } else { nil }
            members.append(CrewMemberLocation(
                isHost: member.id == SessionStore.hostID, ready: true,
                sharedCoordinate: point, city: city
            ))
        }
        return members
    }

    private func coordinate(for member: SessionStore.Participant, host: CLLocationCoordinate2D) -> CLLocationCoordinate2D? {
        #if DEBUG
        if let point = member.debugCoordinate { return point }
        let offsets = ["maya": (0.002, -0.001), "eli": (-0.001, 0.003), "noa": (0.001, 0.002)]
        let offset = offsets[member.id] ?? (0, 0)
        return CLLocationCoordinate2D(latitude: host.latitude + offset.0, longitude: host.longitude + offset.1)
        #else
        return member.id == SessionStore.hostID ? host : nil
        #endif
    }
}

import Foundation

/// Trips the traveller saved on this phone. Kept on the device only (UserDefaults); nothing is sent anywhere.
@MainActor
final class TripStore: ObservableObject {
    @Published private(set) var trips: [SavedTrip] = []
    private let key = "savedTrips.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([SavedTrip].self, from: data) {
            trips = saved
        }
    }

    func isSaved(_ destination: Destination) -> Bool { trips.contains { $0.id == destination.slug } }

    func save(_ trip: SavedTrip) {
        trips.removeAll { $0.id == trip.id }
        trips.insert(trip, at: 0)
        persist()
    }

    func remove(_ destination: Destination) {
        trips.removeAll { $0.id == destination.slug }
        persist()
    }

    func remove(atOffsets offsets: IndexSet) {
        trips.remove(atOffsets: offsets)
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(trips) { UserDefaults.standard.set(data, forKey: key) }
    }
}

import Foundation
import UserNotifications

/// A reminder on the phone itself, a few days before a saved trip, to get and install the eSIM while there is still Wi-Fi.
/// Local notifications only: no server, no account, nothing leaves the phone.
enum TripReminder {
    static let daysBefore = 3

    enum Outcome { case scheduled(Date), tooSoon, notAllowed }

    /// 10:00 local time, three days before the flight; the next morning when the flight is closer than that.
    static func date(for departure: Date, now: Date = Date(), calendar: Calendar = .current) -> Date? {
        let flight = calendar.startOfDay(for: departure)
        for back in stride(from: daysBefore, through: 0, by: -1) {
            guard let day = calendar.date(byAdding: .day, value: -back, to: flight),
                  let at = calendar.date(bySettingHour: 10, minute: 0, second: 0, of: day) else { continue }
            if at > now { return at }
        }
        return nil
    }

    static func schedule(_ trip: SavedTrip) async -> Outcome {
        cancel(trip.destination)
        guard let departure = trip.departure, let at = date(for: departure) else { return .tooSoon }
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return .notAllowed }
        let content = UNMutableNotificationContent()
        content.title = "Your trip to \(trip.destination.name) is coming up"
        content.body = "Compare plans for \(trip.days) days and install your eSIM while you are still on Wi-Fi."
        content.sound = .default
        let when = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: at)
        let request = UNNotificationRequest(identifier: id(trip.destination), content: content,
                                            trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: false))
        do { try await center.add(request) } catch { return .notAllowed }
        return .scheduled(at)
    }

    static func cancel(_ destination: Destination) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id(destination)])
    }

    private static func id(_ destination: Destination) -> String { "trip.\(destination.slug)" }
}

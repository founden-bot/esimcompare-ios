import Foundation

enum APIError: LocalizedError {
    case badStatus(Int)
    case unreadable
    var errorDescription: String? {
        switch self {
        case .badStatus(let code): return "eSIMCompare answered \(code). Please try again in a moment."
        case .unreadable: return "The answer could not be read. Please try again."
        }
    }
}

/// eSIMCompare's public read-only API: the same comparison the website and its assistant apps answer from.
enum API {
    static let base = URL(string: "https://esimcompare.co")!
    private static let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 25
        config.httpAdditionalHeaders = [
            "User-Agent": "eSIMCompare-iOS/1.0 (co.esimcompare.app)",
            "Accept": "application/json",
        ]
        return URLSession(configuration: config)
    }()

    private static func get(_ path: String, _ query: [URLQueryItem] = []) async throws -> Data {
        var parts = URLComponents(url: base.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { parts.queryItems = query }
        let (data, response) = try await session.data(from: parts.url!)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(code) else { throw APIError.badStatus(code) }
        return data
    }

    static func destinations() async throws -> [Destination] {
        let data = try await get("/api/v1/destinations")
        return try JSONDecoder().decode(DestinationList.self, from: data).destinations
    }

    /// What the traveller reads when a load fails: the phone's own words for no connection, never "cancelled".
    static func message(_ error: Error) -> String {
        if error is CancellationError || (error as? URLError)?.code == .cancelled { return "The plans did not finish loading." }
        return error.localizedDescription
    }

    static func compare(_ destination: Destination, days: Int, gb: Int) async throws -> Comparison {
        let data = try await get("/api/v1/holiday-picks", [
            URLQueryItem(name: "destination", value: destination.slug),
            URLQueryItem(name: "days", value: String(days)),
            URLQueryItem(name: "gb", value: String(gb)),
            URLQueryItem(name: "client", value: "ios"),
        ])
        guard let j = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw APIError.unreadable }
        let picks = (j["recommended_picks"] as? [[String: Any]] ?? []).compactMap(Plan.init)
        let pickIDs = Set(picks.map(\.id))
        let cheapest = (j["cheapest_plans"] as? [[String: Any]] ?? []).compactMap(Plan.init).filter { !pickIDs.contains($0.id) }
            .sorted { $0.shownPrice < $1.shownPrice }  // cheapest by the price the traveller pays, code included
        return Comparison(
            destination: (j["country"] as? String) ?? destination.name,
            picks: picks,
            cheapest: cheapest,
            plansCompared: Int(Plan.number(j["plans_compared"]) ?? 0),
            providersCompared: Int(Plan.number(j["providers_compared"]) ?? 0),
            destinationPage: (j["destination_page"] as? String).flatMap(URL.init(string:)),
            note: j["note"] as? String
        )
    }
}

import Foundation

struct Destination: Identifiable, Hashable, Codable {
    let name: String
    let slug: String
    let iso2: String
    let region: String
    let plans: Int
    let providers: Int
    var id: String { slug }

    /// The country's flag from its ISO code (regions such as "Europe" have none).
    var flag: String {
        let code = iso2.uppercased()
        guard code.count == 2, code.allSatisfy({ $0.isASCII && $0.isLetter }) else { return "🌍" }
        var out = ""
        for scalar in code.unicodeScalars {
            if let s = UnicodeScalar(127397 + scalar.value) { out.unicodeScalars.append(s) }
        }
        return out
    }
}

extension Destination {
    /// Shown only when the live destination list cannot be read.
    /// Its slugs are the site's own (a country's ISO code in lowercase), so a trip saved from it is the same trip later.
    static let fallback: [Destination] = [
        ("Japan", "jp", "JP"), ("United States", "us", "US"), ("Thailand", "th", "TH"),
        ("United Kingdom", "gb", "GB"), ("Türkiye", "tr", "TR"), ("France", "fr", "FR"),
        ("Italy", "it", "IT"), ("Spain", "es", "ES"), ("Mexico", "mx", "MX"),
        ("United Arab Emirates", "ae", "AE"), ("South Korea", "kr", "KR"),
        ("Europe", "europe", ""),
    ].map { Destination(name: $0.0, slug: $0.1, iso2: $0.2, region: "", plans: 0, providers: 0) }
}

struct DestinationList: Codable {
    let count: Int
    let destinations: [Destination]
}

/// One plan as /api/v1/holiday-picks answers it. Read field by field so a field the site adds or reshapes never breaks the app.
struct Plan: Identifiable, Hashable {
    let id: String
    let provider: String
    let title: String
    let data: String
    let validityDays: Int
    let priceUsd: Double
    let payUsd: Double?
    let pricePerGb: Double?
    let network: String?
    let speedPolicy: String?
    let code: String?
    let codeOff: String?
    let codeAutoApplied: Bool
    let priceIsEstimate: Bool
    let priceNote: String?
    let checked: String?
    let buyURL: URL
    let pageURL: URL?

    init?(_ j: [String: Any]) {
        guard let provider = j["provider"] as? String,
              let title = j["plan"] as? String,
              let price = Plan.number(j["price_usd"]),
              let buy = (j["buy_url"] as? String).flatMap(URL.init(string:)) else { return nil }
        self.provider = provider
        self.title = title
        self.data = (j["data"] as? String) ?? ""
        self.validityDays = Int(Plan.number(j["validity_days"]) ?? 0)
        self.priceUsd = price
        self.payUsd = Plan.number(j["price_after_reader_discount_usd"]) ?? Plan.number(j["price_through_buy_url_usd"]) ?? Plan.number(j["price_with_code_usd"])
        self.pricePerGb = Plan.number(j["price_per_gb_usd"])
        self.network = j["local_network"] as? String
        self.speedPolicy = j["speed_policy"] as? String
        self.code = (j["reader_discount_code"] as? String) ?? (j["discount_code"] as? String) ?? (j["discount_code_applied"] as? String)
        if let s = j["reader_discount_off"] as? String { self.codeOff = s }
        else if let n = Plan.number(j["reader_discount_off"]) { self.codeOff = "\(Int(n))% off" }
        else { self.codeOff = nil }
        self.codeAutoApplied = (j["discount_auto_applied"] as? Bool) ?? (j["discount_code_applied"] != nil)
        self.priceIsEstimate = (j["price_is_estimate"] as? Bool) ?? false
        self.priceNote = j["price_estimate_note"] as? String
        self.checked = j["price_checked"] as? String
        self.buyURL = buy
        self.pageURL = (j["plan_page"] as? String).flatMap(URL.init(string:))
        self.id = buy.absoluteString
    }

    static func number(_ v: Any?) -> Double? {
        if let d = v as? Double { return d }
        if let i = v as? Int { return Double(i) }
        if let n = v as? NSNumber { return n.doubleValue }
        if let s = v as? String { return Double(s) }
        return nil
    }

    /// What the traveller pays through our link (after a reader discount when one applies).
    var shownPrice: Double { payUsd ?? priceUsd }
}

struct Comparison {
    let destination: String
    let picks: [Plan]
    let cheapest: [Plan]
    let plansCompared: Int
    let providersCompared: Int
    let destinationPage: URL?
    let note: String?
}

struct SavedTrip: Codable, Identifiable, Hashable {
    let destination: Destination
    var days: Int
    var gb: Int
    /// The day the traveller flies, when they asked for a reminder (absent in trips saved without one).
    var departure: Date? = nil
    var id: String { destination.slug }
}

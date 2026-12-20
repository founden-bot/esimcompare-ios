import SwiftUI

@main
struct ESIMCompareApp: App {
    @StateObject private var store = TripStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
            .tint(Brand.ink)
        }
    }
}

enum Brand {
    /// The one brand colour (electric lime #CDFD02), used only as a fill with black on top.
    static let lime = Color(red: 0xCD / 255, green: 0xFD / 255, blue: 0x02 / 255)
    static let ink = Color(red: 0x0F / 255, green: 0x17 / 255, blue: 0x2A / 255)
    static let site = URL(string: "https://esimcompare.co")!
    static let partnerLine = "Some of the links are from our partners. We might earn a commission if you click one. We order plans by value for your trip (the price for the data and days you need), and partners can rank higher."
}

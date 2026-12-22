import SwiftUI
import UIKit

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

/// `-demoTour` at launch plays a short scripted walk through the app (the App Store preview video is recorded from it).
let demoTour = ProcessInfo.processInfo.arguments.contains("-demoTour")
/// True only while our build machine takes the App Store pictures and preview: Apple's guideline 2.3.7 keeps prices out of
/// both, so the plan cards say where the price sits instead of showing it. A traveller's app always shows every price.
let storePictures = demoTour || ProcessInfo.processInfo.arguments.contains("-storePictures")

func pause(_ seconds: Double) async {
    try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
}

enum Brand {
    /// The one brand colour (electric lime #CDFD02), used only as a fill with black on top.
    static let lime = Color(red: 0xCD / 255, green: 0xFD / 255, blue: 0x02 / 255)
    /// Near-black on light backgrounds, white on dark ones, so links and icons stay readable in dark mode.
    static let ink = Color(UIColor { $0.userInterfaceStyle == .dark ? .white : UIColor(red: 0x0F / 255, green: 0x17 / 255, blue: 0x2A / 255, alpha: 1) })
    static let site = URL(string: "https://esimcompare.co")!
    static let partnerLine = "Some of the links are from our partners. We might earn a commission if you click one. We order plans by value for your trip (the price for the data and days you need), and partners can rank higher."
}

/// The app's one main button: brand lime with black text, readable in light and dark mode.
struct LimeButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(Brand.lime.opacity(configuration.isPressed ? 0.7 : 1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .foregroundStyle(.black)
    }
}

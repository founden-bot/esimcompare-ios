import SwiftUI

struct AboutView: View {
    var body: some View {
        List {
            Section {
                Text("eSIMCompare compares travel eSIM data plans from dozens of sellers for every destination, so you can see what your trip costs before you land. Prices come from each seller's own pages and feeds and are checked through the day.")
            }
            Section("How plans are ordered") {
                Text("Plans are ordered by value for your trip: the price for the data and days you need. You buy from the seller on its own site, and it sends you the eSIM to install.")
                Text(Brand.partnerLine).foregroundStyle(.secondary)
            }
            Section("Privacy") {
                Text("This app has no accounts, ads or tracking. Your saved trips, reminders and eSIM codes stay on this iPhone.")
                Link("Privacy policy", destination: URL(string: "https://esimcompare.co/legal/privacy")!)
            }
            Section {
                Link("esimcompare.co", destination: Brand.site)
                Link("How we compare", destination: URL(string: "https://esimcompare.co/methodology")!)
            }
        }
        .navigationTitle("About")
    }
}

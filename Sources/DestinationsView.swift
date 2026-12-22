import SwiftUI

enum Route: Hashable {
    case trip(Destination, days: Int, gb: Int)
    case about
}

struct RootView: View {
    private enum Tab { case compare, install }
    @State private var path = NavigationPath()
    /// `-openInstall` at launch opens the second tab (used for the App Store screenshots).
    @State private var tab: Tab = ProcessInfo.processInfo.arguments.contains("-openInstall") ? .install : .compare

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack(path: $path) {
                DestinationsView(path: $path)
                    .navigationDestination(for: Route.self) { route in
                        switch route {
                        case .trip(let destination, let days, let gb):
                            TripView(destination: destination, days: days, gb: gb)
                        case .about:
                            AboutView()
                        }
                    }
            }
            .tabItem { Label("Compare", systemImage: "magnifyingglass") }
            .tag(Tab.compare)
            NavigationStack { InstallView() }
                .tabItem { Label("Install", systemImage: "simcard") }
                .tag(Tab.install)
        }
    }
}

struct DestinationsView: View {
    @Binding var path: NavigationPath
    @EnvironmentObject private var store: TripStore
    @State private var all: [Destination] = []
    @State private var query = ""
    @State private var loading = true
    @State private var failure: String?
    @State private var openedFromLaunch = false

    /// The places most travellers on eSIMCompare look up, shown first while nothing is typed.
    private let popularSlugs = ["japan", "united-states", "thailand", "united-kingdom", "turkey", "france", "italy",
                                "spain", "mexico", "united-arab-emirates", "south-korea", "europe"]

    private var matches: [Destination] {
        let q = query.trimmingCharacters(in: .whitespaces).folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        guard !q.isEmpty else { return all }
        return all.filter {
            $0.name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current).contains(q)
                || $0.iso2.lowercased() == q.lowercased()
        }
    }

    private var popular: [Destination] {
        popularSlugs.compactMap { slug in all.first { $0.slug == slug } }
    }

    var body: some View {
        List {
            if query.isEmpty {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Where are you travelling?")
                            .font(.title2.weight(.bold))
                        Text("Compare travel eSIM data plans from dozens of sellers for your exact trip, then install the one you choose.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                }
                if !store.trips.isEmpty {
                    Section("Your trips") {
                        ForEach(store.trips) { trip in
                            NavigationLink(value: Route.trip(trip.destination, days: trip.days, gb: trip.gb)) {
                                DestinationRow(destination: trip.destination, detail: tripLine(trip))
                            }
                        }
                        .onDelete { store.remove(atOffsets: $0) }
                    }
                }
                if !popular.isEmpty {
                    Section("Popular for the holidays") {
                        ForEach(popular) { destination in
                            NavigationLink(value: Route.trip(destination, days: 7, gb: 5)) {
                                DestinationRow(destination: destination)
                            }
                        }
                    }
                }
            }
            Section(query.isEmpty ? "All destinations" : "Destinations") {
                if loading {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Loading destinations").foregroundStyle(.secondary)
                    }
                } else if let failure {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(failure).foregroundStyle(.secondary)
                        Button("Try again") { Task { await load() } }
                            .buttonStyle(LimeButtonStyle())
                    }
                } else if matches.isEmpty {
                    Text("No destination matches \"\(query)\".").foregroundStyle(.secondary)
                } else {
                    ForEach(matches) { destination in
                        NavigationLink(value: Route.trip(destination, days: 7, gb: 5)) {
                            DestinationRow(destination: destination)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("eSIMCompare")
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Country or region")
        .autocorrectionDisabled()
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                NavigationLink(value: Route.about) {
                    Image(systemName: "info.circle")
                }
                .accessibilityLabel("About eSIMCompare")
            }
        }
        .task { if all.isEmpty { await load() } }
        .task {
            guard demoTour else { return }
            await pause(5.0)
            for ch in "Japan" {
                query.append(ch)
                await pause(0.22)
            }
            await pause(0.9)
            if let japan = (all.isEmpty ? Destination.fallback : all).first(where: { $0.slug == "japan" }) {
                path.append(Route.trip(japan, days: 7, gb: 5))
            }
        }
        .refreshable { await load() }
    }

    private func tripLine(_ trip: SavedTrip) -> String {
        let need = "\(trip.days) days · \(trip.gb) GB"
        guard let departure = trip.departure else { return need }
        return "\(departure.formatted(.dateTime.day().month(.abbreviated))) · \(need)"
    }

    private func load() async {
        loading = all.isEmpty
        failure = nil
        do {
            all = try await API.destinations()
            openLaunchDestination()
        } catch {
            if all.isEmpty { failure = error.localizedDescription }
        }
        loading = false
    }

    /// `-openDestination <slug>` at launch opens that trip directly (used for the App Store screenshots).
    private func openLaunchDestination() {
        guard !openedFromLaunch else { return }
        openedFromLaunch = true
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-openDestination"), i + 1 < args.count,
              let destination = all.first(where: { $0.slug == args[i + 1] }) else { return }
        path.append(Route.trip(destination, days: 7, gb: 5))
    }
}

struct DestinationRow: View {
    let destination: Destination
    var detail: String? = nil

    var body: some View {
        HStack(spacing: 12) {
            Text(destination.flag)
                .font(.title2)
                .frame(width: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(destination.name).font(.body.weight(.medium))
                Text(detail ?? (destination.plans > 0 ? "\(destination.plans.formatted()) plans · \(destination.providers) sellers" : "Compare plans"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

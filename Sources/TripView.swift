import SwiftUI
import UIKit

struct TripView: View {
    let destination: Destination
    @State var days: Int
    @State var gb: Int
    @EnvironmentObject private var store: TripStore
    @State private var result: Comparison?
    @State private var loading = false
    @State private var loadCount = 0
    @State private var failure: String?
    @State private var remind = false
    @State private var departure = Calendar.current.date(byAdding: .day, value: 14, to: Date()) ?? Date()
    @State private var reminderNote: String?

    init(destination: Destination, days: Int, gb: Int) {
        self.destination = destination
        _days = State(initialValue: days)
        _gb = State(initialValue: gb)
    }

    private let dataOptions = [1, 3, 5, 10, 20, 50]
    private var request: String { "\(destination.slug)|\(days)|\(gb)" }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                tripControls
                    .id("top")
                reminderCard
                if let failure, result == nil {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(failure).foregroundStyle(.secondary)
                        Button("Try again") { Task { await load() } }.buttonStyle(LimeButtonStyle())
                    }
                    .padding()
                } else if let result {
                    results(result)
                        .opacity(loading ? 0.35 : 1)
                        .overlay(alignment: .top) {
                            if loading {
                                ProgressView("Updating prices")
                                    .padding(.horizontal, 16).padding(.vertical, 10)
                                    .background(.regularMaterial, in: Capsule())
                                    .padding(.top, 40)
                            }
                        }
                        .animation(.easeInOut(duration: 0.2), value: loading)
                } else {
                    loadingCard
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 32)
        }
        .task {
            guard demoTour else { return }
            await pause(4.5)
            withAnimation { gb = 10 }
            await pause(4.5)
            for _ in 0..<3 {
                days += 1
                await pause(0.35)
            }
            await pause(4.0)
            withAnimation(.easeInOut(duration: 1.2)) { proxy.scrollTo("more", anchor: .top) }
            await pause(4.0)
            withAnimation(.easeInOut(duration: 1.2)) { proxy.scrollTo("top", anchor: .top) }
        }
        }
        .background(Color(.systemGroupedBackground))
        .refreshable { await Task { await load() }.value }  // its own task: SwiftUI cancels the refresh when the view redraws
        .navigationTitle("\(destination.flag) \(destination.name)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    if store.isSaved(destination) {
                        store.remove(destination)
                        remind = false
                        reminderNote = nil
                    } else {
                        store.save(currentTrip)
                    }
                } label: {
                    Image(systemName: store.isSaved(destination) ? "bookmark.fill" : "bookmark")
                }
                .accessibilityLabel(store.isSaved(destination) ? "Remove saved trip" : "Save this trip")
            }
        }
        .task(id: request) {
            try? await Task.sleep(nanoseconds: 250_000_000)
            if Task.isCancelled { return }
            await load()
            if store.isSaved(destination) { store.save(currentTrip) }
        }
        .onAppear {
            if let saved = store.trip(to: destination)?.departure, saved > Date() {
                departure = saved
                remind = true
            }
        }
    }

    private var tripControls: some View {
        VStack(alignment: .leading, spacing: 14) {
            Stepper(value: $days, in: 1...90) {
                HStack {
                    Text("Trip length")
                    Spacer()
                    Text("\(days) \(days == 1 ? "day" : "days")").font(.body.monospacedDigit().weight(.semibold))
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Data you need")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(dataOptions, id: \.self) { option in
                            Button { gb = option } label: {
                                Text("\(option) GB")
                                    .font(.subheadline.monospacedDigit())
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(gb == option ? Brand.lime : Color(.secondarySystemBackground), in: Capsule())
                                    .foregroundStyle(gb == option ? Color.black : Color.primary)
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(gb == option ? .isSelected : [])
                        }
                    }
                }
                Text("Maps, messages and some browsing use about 0.5 GB a day; video and hotspot use far more.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.top, 8)
    }

    private var currentTrip: SavedTrip {
        SavedTrip(destination: destination, days: days, gb: gb, departure: remind ? departure : nil)
    }

    /// Saves the trip with its flight date and sets a reminder on this iPhone, so the eSIM is installed before leaving.
    private var reminderCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle("Remind me before I fly", isOn: Binding(get: { remind }, set: { on in
                remind = on
                Task { await updateReminder() }
            }))
            if remind {
                DatePicker("I fly on", selection: Binding(get: { departure }, set: { day in
                    departure = day
                    Task { await updateReminder() }
                }), in: Date()..., displayedComponents: .date)
            }
            if let reminderNote {
                Text(reminderNote).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding()
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func updateReminder() async {
        guard remind else {
            TripReminder.cancel(destination)
            reminderNote = nil
            if store.isSaved(destination) { store.save(currentTrip) }
            return
        }
        store.save(currentTrip)
        switch await TripReminder.schedule(currentTrip) {
        case .scheduled(let at):
            reminderNote = "Trip saved. We remind you on \(at.formatted(.dateTime.weekday(.wide).day().month(.wide))) to install your eSIM."
        case .tooSoon:
            reminderNote = "Trip saved. You fly today, so install your eSIM now while you have Wi-Fi."
        case .notAllowed:
            reminderNote = "Trip saved. Notifications are off for eSIMCompare: turn them on in Settings to get the reminder."
        }
    }

    private var loadingCard: some View {
        VStack(spacing: 12) {
            ForEach(0..<3, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Brand.lime.opacity(0.18))
                    .frame(height: 120)
            }
        }
        .accessibilityLabel("Comparing plans")
    }

    @ViewBuilder
    private func results(_ r: Comparison) -> some View {
        if r.picks.isEmpty && r.cheapest.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("No plan covers \(gb) GB for \(days) days in \(r.destination) right now.")
                    .font(.headline)
                Text("Try less data or a shorter trip.").foregroundStyle(.secondary)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        } else {
            if !r.picks.isEmpty {
                sectionTitle("Our picks for your trip")
                ForEach(Array(r.picks.enumerated()), id: \.element.id) { index, plan in
                    PlanCard(plan: plan, highlight: index == 0)
                }
            }
            if !r.cheapest.isEmpty {
                sectionTitle("More plans that fit, cheapest first")
                    .id("more")
                ForEach(r.cheapest) { plan in
                    PlanCard(plan: plan, highlight: false)
                }
            }
            if let page = r.destinationPage {
                Link(destination: page) {
                    HStack {
                        Text("See every plan for \(r.destination)")
                            .font(.body.weight(.semibold))
                        Spacer()
                        Image(systemName: "arrow.up.right")
                    }
                    .padding()
                    .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .foregroundStyle(Brand.ink)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("\(r.plansCompared.formatted()) plans from \(r.providersCompared) sellers compared for \(r.destination). Prices in US dollars as each seller states them, with the day each was checked.")
                Text(Brand.partnerLine)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.top, 4)
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text).font(.headline).padding(.top, 6)
    }

    /// Only the newest load speaks: changing the days or the data stops the one before it, whose end shows nothing.
    private func load() async {
        loadCount += 1
        let mine = loadCount, asked = request
        loading = true
        failure = nil
        do {
            let answer = try await API.compare(destination, days: days, gb: gb)
            if mine == loadCount { result = answer }
        } catch {
            if mine == loadCount, asked == request { failure = API.message(error) }
        }
        if mine == loadCount { loading = false }
    }
}

struct PlanCard: View {
    let plan: Plan
    let highlight: Bool
    @Environment(\.openURL) private var openURL
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(plan.provider).font(.headline)
                    Text("\(plan.data) · \(plan.validityDays) days")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if storePictures {
                    Text("Price in app").font(.subheadline).foregroundStyle(.secondary)
                } else {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(price(plan.shownPrice))
                            .font(.title3.monospacedDigit().weight(.bold))
                        if plan.payUsd != nil, plan.payUsd != plan.priceUsd {
                            Text(price(plan.priceUsd)).font(.caption.monospacedDigit()).strikethrough().foregroundStyle(.secondary)
                        }
                    }
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                if !storePictures, let perGb = plan.pricePerGb, perGb > 0 {
                    detail("dollarsign.circle", "\(price(perGb)) per GB")
                }
                if let network = plan.network, !network.isEmpty {
                    detail("antenna.radiowaves.left.and.right", network)
                }
                if let speed = plan.speedPolicy, !speed.isEmpty {
                    detail("speedometer", speed)
                }
                if !storePictures, plan.priceIsEstimate, let note = plan.priceNote {
                    detail("info.circle", note)
                }
                if let checked = plan.checked {
                    detail("checkmark.seal", "Price checked \(checked)")
                }
            }
            if !storePictures, let code = plan.code {
                HStack(spacing: 8) {
                    Image(systemName: "tag")
                    Text(plan.codeAutoApplied ? "Discount applied through this link" : "Code \(code)\(plan.codeOff.map { ", \($0)" } ?? "")")
                        .font(.subheadline)
                    Spacer()
                    if !plan.codeAutoApplied {
                        Button(copied ? "Copied" : "Copy") {
                            UIPasteboard.general.string = code
                            copied = true
                        }
                        .font(.subheadline.weight(.semibold))
                    }
                }
                .padding(10)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            // The plan's own page, whose button continues to the seller. Never /go directly: Safari opens it with no visit
            // to the site before it, so the host would first show the traveller a "verifying your browser" page.
            Button("View plan at \(plan.provider)") { openURL(plan.pageURL ?? plan.buyURL) }
                .buttonStyle(LimeButtonStyle())
        }
        .padding()
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(highlight ? Brand.ink : Color.clear, lineWidth: 1.5)
        )
    }

    private func detail(_ symbol: String, _ text: String) -> some View {
        Label(text, systemImage: symbol)
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    private func price(_ value: Double) -> String {
        value.formatted(.currency(code: "USD").precision(.fractionLength(2)))
    }
}

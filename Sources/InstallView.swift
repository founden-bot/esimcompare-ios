import CoreImage
import PhotosUI
import SwiftUI
import UIKit

/// The code an eSIM seller sends after a purchase: `LPA:1$<server address>$<activation code>`, as text or inside a QR code.
struct ActivationCode: Equatable {
    let server: String
    let code: String
    /// The whole string as the seller sent it (a trailing part, such as "$$1", says a confirmation code is needed).
    let raw: String

    /// Finds the code anywhere in a pasted text, so a whole paragraph of the seller's email works too.
    init?(in text: String) {
        let pattern = #"LPA:1\$([A-Za-z0-9.-]+\.[A-Za-z]{2,})\$([A-Za-z0-9-]*)((?:\$[A-Za-z0-9.]*)*)"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let m = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let server = Range(m.range(at: 1), in: text),
              let code = Range(m.range(at: 2), in: text),
              let tail = Range(m.range(at: 3), in: text) else { return nil }
        self.server = String(text[server])
        self.code = String(text[code])
        self.raw = "LPA:1$\(self.server)$\(self.code)\(text[tail])"
    }

    /// Apple's own set-up address (iOS 17.4 and later): opening it starts the iPhone's eSIM installation with this code.
    var installURL: URL? {
        var parts = URLComponents(string: "https://esimsetup.apple.com/esim_qrcode_provisioning")
        parts?.queryItems = [URLQueryItem(name: "carddata", value: raw)]
        return parts?.url
    }

    static func read(from image: Data) -> ActivationCode? {
        guard let picture = CIImage(data: image),
              let detector = CIDetector(ofType: CIDetectorTypeQRCode, context: nil, options: [CIDetectorAccuracy: CIDetectorAccuracyHigh])
        else { return nil }
        for case let qr as CIQRCodeFeature in detector.features(in: picture) {
            if let text = qr.messageString, let found = ActivationCode(in: text) { return found }
        }
        return nil
    }
}

/// Whether this iPhone takes an eSIM, by its model. Apple's own check (CTCellularPlanProvisioning) answers only carriers'
/// apps: without their entitlement it said "no" on an iPhone 15 (22 Dec 2026, a real one), so it is never asked here.
enum ESIMSupport {
    case yes, no, unknown

    static let current: ESIMSupport = {
        var info = utsname()
        uname(&info)
        let machine = withUnsafeBytes(of: &info.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        // "iPhone15,4"; in the simulator the model it plays is in the environment.
        let model = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] ?? machine
        guard model.hasPrefix("iPhone"), let family = Int(model.dropFirst(6).prefix { $0 != "," }) else { return .unknown }
        return family >= 11 ? .yes : .no  // iPhone11,x are the iPhone XS and XR, the first with eSIM
    }()

    var title: String {
        switch self {
        case .yes: return "This iPhone model supports eSIM"
        case .no: return "This iPhone model has no eSIM"
        case .unknown: return "Check that this iPhone supports eSIM"
        }
    }

    var detail: String {
        switch self {
        case .yes: return "Some sold in mainland China, Hong Kong and Macao do not. To be sure, dial *#06# in the Phone app: an EID number means eSIM works."
        case .no: return "A travel eSIM needs an iPhone XS, XR or later."
        case .unknown: return "iPhone XS, XR and later models do. To be sure, dial *#06# in the Phone app: an EID number means eSIM works."
        }
    }
}

/// Checks the iPhone and installs an eSIM bought from any seller. Everything here happens on the phone: no picture and
/// no code is sent anywhere by this app.
struct InstallView: View {
    @State private var pasted = ""
    @State private var picture: PhotosPickerItem?
    @State private var found: ActivationCode?
    @State private var problem: String?
    @State private var copied: String?
    @Environment(\.openURL) private var openURL

    private let support = ESIMSupport.current

    var body: some View {
        List {
            Section("1. Check this iPhone") {
                Label {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(support.title)
                            .font(.body.weight(.medium))
                        Text(support.detail)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: support == .yes ? "checkmark.circle.fill" : support == .no ? "xmark.circle" : "questionmark.circle")
                }
                Label {
                    Text("Open Settings, General, About and look for Carrier Lock. \"No SIM restrictions\" means a travel eSIM from any seller will work.")
                        .font(.subheadline)
                } icon: {
                    Image(systemName: "lock.open")
                }
            }

            Section {
                PhotosPicker(selection: $picture, matching: .images) {
                    Label("Choose a picture of the QR code", systemImage: "qrcode.viewfinder")
                }
                TextField("Or paste the code, LPA:1$...", text: $pasted, axis: .vertical)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .lineLimit(1...4)
                    .accessibilityLabel("Activation code from your seller")
                if let problem {
                    Text(problem).font(.subheadline).foregroundStyle(.secondary)
                }
                if let found { result(found) }
            } header: {
                Text("2. Install the eSIM you bought")
            } footer: {
                Text("After you buy, the seller emails you a QR code. If that email is on this iPhone you cannot scan it with the camera, so save a screenshot of it and choose it here. The picture and the code stay on this iPhone.")
            }

            Section("3. When you land") {
                step("airplane.arrival", "In Settings, Cellular, turn on the travel eSIM and choose it for Cellular Data.")
                step("arrow.triangle.2.circlepath", "Turn on Data Roaming for the travel eSIM. Most travel plans need it.")
                step("phone", "Keep your home line on for calls and texts, with its Data Roaming off so it uses no data abroad.")
            }
        }
        .listStyle(.insetGrouped)
        .scrollDismissesKeyboard(.immediately)
        .navigationTitle("Install your eSIM")
        .onChange(of: pasted) { text in
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            found = ActivationCode(in: trimmed)
            problem = found == nil && trimmed.count >= 12 ? "No eSIM code in that text yet. It starts with LPA:1$ and is in your seller's email." : nil
        }
        .onChange(of: picture) { item in
            guard let item else { return }
            Task { await read(item) }
        }
        .onAppear {
            if let sample = InstallView.launchCode, pasted.isEmpty { pasted = sample }
        }
    }

    @ViewBuilder
    private func result(_ code: ActivationCode) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("eSIM code found", systemImage: "checkmark.circle.fill").font(.body.weight(.medium))
            value("Server address (SM-DP+)", code.server)
            if !code.code.isEmpty { value("Activation code", code.code) }
            if #available(iOS 17.4, *), let url = code.installURL {
                Button("Install on this iPhone") { openURL(url) }
                    .buttonStyle(LimeButtonStyle())
                Text("Your iPhone asks you to confirm before it adds the eSIM. Stay on Wi-Fi until it is done.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("In Settings, Cellular, Add eSIM, choose Use QR Code, then Enter Details Manually, and copy these two values in.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 6)
    }

    private func value(_ label: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.caption).foregroundStyle(.secondary)
                Text(text).font(.subheadline.monospaced()).textSelection(.enabled)
            }
            Spacer()
            Button(copied == text ? "Copied" : "Copy") {
                UIPasteboard.general.string = text
                copied = text
            }
            .font(.subheadline.weight(.medium))
            .buttonStyle(.borderless)
        }
    }

    private func step(_ symbol: String, _ text: String) -> some View {
        Label { Text(text).font(.subheadline) } icon: { Image(systemName: symbol) }
    }

    private func read(_ item: PhotosPickerItem) async {
        problem = nil
        let data = try? await item.loadTransferable(type: Data.self)
        let code = data.flatMap(ActivationCode.read(from:))
        found = code
        if code == nil {
            problem = "No eSIM QR code found in that picture. Try a sharper screenshot with the whole square in view."
        }
        picture = nil
    }

    /// `-sampleCode` at launch fills in an example code (used for the App Store screenshots only).
    private static var launchCode: String? {
        ProcessInfo.processInfo.arguments.contains("-sampleCode") ? "LPA:1$smdp.example.com$TRAVEL-ESIM-2027" : nil
    }
}

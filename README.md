# eSIMCompare for iPhone

A native SwiftUI app that compares travel eSIM data plans for a destination, trip length and data allowance, live from
https://esimcompare.co (`/api/v1/destinations`, `/api/v1/holiday-picks?client=ios`). Links open the plan's page on the
site in Safari, tagged `utm_source=ios_app&utm_medium=app`, so the app's readers and the buys they start are counted.

- Two tabs: Compare (destinations, trips, a reminder on the phone before a flight) and Install (checks the iPhone, reads
  the seller's eSIM code from pasted text or a picture of the QR code, and starts Apple's installation).

- Spec: `project.yml` (XcodeGen). Bundle id `co.esimcompare.app`.
- Build: GitHub Actions (`.github/workflows/build.yml`) archives unsigned on a macOS runner, takes App Store
  screenshots in the simulator and attaches the `.ipa`, screenshots and icon to a release `build-<n>`.
- Upload: the `.ipa` goes to Apple through the Founden platform's build door, which signs it with the team's
  distribution certificate: `curl -sS -X POST -T ESIMCompare.ipa "$FOUNDEN_BACKEND_URL/enterprise/companies/$FOUNDEN_COMPANY_ID/app-store/builds?name=ESIMCompare.ipa" -H "Authorization: Bearer $FOUNDEN_API_TOKEN"`.
- The app collects no data: no accounts, analytics or ads; saved trips, reminders, pictures and eSIM codes stay on the phone.

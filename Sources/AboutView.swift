import SwiftUI

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        List {
            Section("What this app does") {
                Text("Freeze Alert reads the National Weather Service forecast for your ZIP code, marks the nights cold enough to freeze pipes and reminds you that afternoon. If a pipe bursts, it walks you through the first hour, even with no connection.")
            }
            Section("Where the facts come from") {
                Text("Forecasts and warnings: the National Weather Service (weather.gov). Freeze advice: State Farm. Drying time: the EPA. Costs: HomeAdvisor and HomeGuide. Insurance: Amica. Claim deadlines: each state's own law.")
            }
            Section("Good to know") {
                Text("This app is made by WaterDamageRepair.Now. It is not the National Weather Service or any government agency, and is not affiliated with one.")
                Text("A forecast can be wrong, and a reminder can come late or not at all. Do not rely on this app alone to protect a home or a life. It is not an emergency service: in danger, call 911.")
            }
            Section("Your privacy") {
                Text("No account, no ads, no tracking. Your photos, notes and numbers stay on this iPhone. To read the forecast, the app sends the National Weather Service an approximate point for your ZIP code. We use US housing department residential centers where verified and Census points elsewhere. Repair help opens our website for your ZIP code.")
            }
            Section {
                Button("Ask us something") { openURL(Brand.page("/contact", zip: nil, from: "about")) }
                Button("Privacy policy") { openURL(Brand.page("/legal/privacy", zip: nil, from: "about")) }
            } footer: {
                Text(verbatim: "Freeze Alert \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
            }
        }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
    }
}

import SwiftUI

/// The first hour of a burst or frozen pipe. Works with no connection.
struct BurstView: View {
    let open: (AppTab) -> Void
    @EnvironmentObject private var watch: FreezeWatch
    @EnvironmentObject private var home: HomeStore
    @Environment(\.openURL) private var openURL
    @State private var frozen = Launch.frozen
    @State private var done: Set<Int> = []

    private var guide: Guide.Situation { frozen ? Guide.shared.frozen : Guide.shared.burst }

    var body: some View {
        List {
            Section {
                Picker("What happened", selection: $frozen) {
                    Text("It burst").tag(false)
                    Text("It is frozen").tag(true)
                }
                .pickerStyle(.segmented)
            }
            .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            shutoff
            Section(frozen ? "Thaw it safely" : "Do this first, in this order") {
                ForEach(Array(guide.steps.enumerated()), id: \.offset) { i, step in
                    CheckRow(text: step, done: done.contains(i)) {
                        if done.contains(i) { done.remove(i) } else { done.insert(i) }
                    }
                }
            }
            Section {
                Button { openURL(Brand.burstHelp(zip: watch.place?.zip, from: frozen ? "frozen" : "burst")) } label: {
                    HStack {
                        Text(verbatim: watch.place.map { String(localized: "Repair help and costs for \($0.zip)") } ?? String(localized: "Repair help and costs near you")).font(.body.weight(.semibold))
                        Spacer()
                        Image(systemName: "arrow.up.right").accessibilityHidden(true)
                    }
                }
                ForEach(home.contacts.filter { !$0.phone.isEmpty }) { contact in
                    Button { if let url = contact.call { openURL(url) } } label: {
                        Label { Text(verbatim: contact.name.isEmpty ? contact.kind.call : String(localized: "Call \(contact.name)")) } icon: { Image(systemName: "phone") }
                    }
                }
            } header: {
                Text("Get help")
            } footer: {
                Text("The first button opens our page, waterdamagerepair.now, in your browser. This app is not an emergency service: if anyone is in danger, call 911.")
            }
        }
        .navigationTitle("Pipe burst")
        .toolbar { if !done.isEmpty { ToolbarItem(placement: .primaryAction) { Button("Start over") { done = [] } } } }
        .onChange(of: frozen) { _ in done = [] }
    }

    @ViewBuilder private var shutoff: some View {
        let valve = home.spots[.water]
        Section("Your main water shutoff") {
            if let valve, valve.saved {
                HStack(alignment: .top, spacing: 12) {
                    if let photo = home.photo(.water) {
                        Image(uiImage: photo).resizable().scaledToFill().frame(width: 72, height: 72)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous)).accessibilityLabel(Text("Your photo of it"))
                    }
                    Text(valve.note.isEmpty ? String(localized: "See your photo.") : valve.note)
                }
                .contentShape(Rectangle())
                .onTapGesture { open(.home) }
            } else {
                Button("Save where it is, before you need it") { open(.home) }
            }
        }
    }
}

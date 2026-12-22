import SwiftUI

/// What the job usually costs, what insurance usually covers, and how long the state's law gives an insurer to act.
struct CostsView: View {
    @EnvironmentObject private var watch: FreezeWatch
    @Environment(\.openURL) private var openURL
    @AppStorage("state") private var chosen = ""

    private var state: String {
        let code = chosen.isEmpty ? watch.place?.state ?? "" : chosen
        return Guide.rules(code) == nil ? "" : code
    }
    private var costs: [Guide.Cost] {
        let burst = Guide.shared.burst.costs
        let labels = Set(burst.map(\.label))
        return burst + Guide.shared.frozen.costs.filter { !labels.contains($0.label) && $0.label != "Repairing the burst pipe" }
    }

    var body: some View {
        List {
            Section {
                ForEach(costs) { cost in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(LocalizedStringKey(cost.label))
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            if let unit = cost.unit { Text("\(cost.range) per \(NSLocalizedString(unit, comment: ""))").font(.body.weight(.semibold)) } else { Text(verbatim: cost.range).font(.body.weight(.semibold)) }
                            if let average = cost.average { Text("average \(average)").foregroundStyle(.secondary) }
                            Spacer(minLength: 0)
                            Text(verbatim: cost.publisher).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
                Button { openURL(Brand.burstHelp(zip: watch.place?.zip, from: "costs")) } label: {
                    HStack {
                        Text("Repair help and costs near you").font(.body.weight(.semibold))
                        Spacer()
                        Image(systemName: "arrow.up.right").accessibilityHidden(true)
                    }
                }
            } header: {
                Text("What it usually costs")
            } footer: {
                Text("National ranges as each publisher gives them, read in November 2026. Your own quote decides.")
            }
            Section("What home insurance usually covers") {
                Text(LocalizedStringKey(Guide.shared.burst.insurance))
                Text(LocalizedStringKey(Guide.shared.frozen.insurance))
            }
            deadlines
        }
        .navigationTitle("Costs and claims")
    }

    private var deadlines: some View {
        Section {
            Picker("State", selection: Binding(get: { state }, set: { chosen = $0 })) {
                if state.isEmpty { Text("Choose a state").tag("") }
                ForEach(Places.states, id: \.code) { Text(verbatim: $0.name).tag($0.code) }
            }
            if let rules = Guide.rules(state) {
                step("To answer your claim", rules.reply)
                step("To accept or deny it", rules.decide)
                step("To pay it", rules.pay)
                if let note = rules.note, !Brand.spanish { Text(verbatim: note).font(.subheadline).foregroundStyle(.secondary) }
                Button { if let url = URL(string: "tel:" + rules.department.phone.filter(\.isNumber)) { openURL(url) } } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: rules.department.name)
                        Text(verbatim: rules.department.phone).font(.subheadline)
                    }
                }
            }
        } header: {
            Text("How long your insurer has")
        } footer: {
            Text("The number of days each state's law gives a home insurer, read in the law on December 22, 2026. The department takes complaints about insurers. This is not legal advice.")
        }
    }

    private func step(_ title: LocalizedStringKey, _ rule: Guide.Rule?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                Spacer(minLength: 8)
                if let rule { Text("\(rule.n) \(NSLocalizedString(rule.unit, comment: ""))").font(.body.weight(.semibold)) } else { Text("No set number").foregroundStyle(.secondary) }
            }
            if let rule {
                Text(verbatim: Brand.spanish ? rule.cite : String(localized: "after \(rule.from) (\(rule.cite))")).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

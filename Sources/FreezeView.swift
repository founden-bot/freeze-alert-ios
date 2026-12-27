import SwiftUI

/// The first screen: will the pipes freeze this week, on which nights, and what to do before the first of them.
struct FreezeView: View {
    let open: (AppTab) -> Void
    @EnvironmentObject private var watch: FreezeWatch
    @State private var editing = false
    @State private var about = false
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        Group {
            if watch.place == nil { ZipStart() } else { week }
        }
        .navigationTitle(watch.place == nil ? Text("Freeze Alert") : Text(verbatim: watch.place!.name))
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button { about = true } label: { Label("About this app", systemImage: "info.circle") }
            }
            if let place = watch.place {
                ToolbarItem(placement: .primaryAction) {
                    Button { editing = true } label: { Text(verbatim: place.zip) }.accessibilityLabel(Text("Change ZIP code"))
                }
            }
        }
        .sheet(isPresented: $editing) { NavigationStack { ZipStart(change: true) }.presentationDetents([.medium]) }
        .sheet(isPresented: $about) { NavigationStack { AboutView() } }
    }

    private var week: some View {
        List {
            if watch.forecast != nil, !watch.nights.isEmpty {
                Section { summary.listRowInsets(EdgeInsets()).listRowBackground(Color.clear) } footer: { source }
                warnings
                Section { reminder } footer: { reminderNote }
                if watch.next != nil { checklist }
            } else if watch.failed {
                Section {
                    Text("The forecast could not be read. Check your connection and try again.")
                    Button("Try again") { Task { await watch.refresh() } }
                }
            } else {
                Section { HStack { Spacer(); ProgressView("Reading the forecast"); Spacer() }.padding(.vertical, 40) }.listRowBackground(Color.clear)
            }
            Section {
                Button { open(.burst) } label: { Label("A pipe burst: what to do now", systemImage: "drop.triangle") }
            }
        }
        .refreshable { await watch.refresh() }
    }

    private func day(_ night: Night, _ width: Date.FormatStyle.Symbol.Weekday) -> String {
        night.evening.formatted(Date.FormatStyle(timeZone: watch.calendar.timeZone).weekday(width))
    }

    private func name(_ night: Night) -> String {
        if watch.isTonight(night) { return String(localized: "tonight") }
        return String(localized: "\(day(night, .wide)) night")
    }

    private var summary: some View {
        let cold = watch.next
        let lowest = watch.nights.min { $0.low < $1.low }
        return VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: cold == nil ? "checkmark.circle" : "snowflake").font(.system(size: 34, weight: .medium)).accessibilityHidden(true)
                if let cold {
                    Text("Pipes can freeze \(name(cold))").font(.title2.weight(.bold))
                    Text("Low of \(cold.low)°F. \(watch.freezing.count) of the next \(watch.nights.count) nights reach \(watch.threshold)°F or colder.").font(.body)
                } else if let lowest {
                    Text("No pipe-freezing night in sight").font(.title2.weight(.bold))
                    Text("The coldest of the next \(watch.nights.count) nights is \(lowest.low)°F, \(name(lowest)).").font(.body)
                }
            }
            .accessibilityElement(children: .combine)
            nights
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .foregroundStyle(cold == nil ? Color.primary : Color.white)
        .background(cold == nil ? Color(uiColor: .secondarySystemGroupedBackground) : Brand.blue, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    /// The overnight lows side by side, or below each other once the reader's text is too large for seven columns.
    private var nights: some View {
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 4))
        return layout {
            ForEach(watch.nights) { night in
                let cold = watch.freezes(night)
                VStack(spacing: 6) {
                    Text(verbatim: day(night, .abbreviated)).font(.caption)
                    Image(systemName: "snowflake").font(.caption).opacity(cold ? 1 : 0)
                    Text(verbatim: "\(night.low)°").font(.body.weight(.semibold)).monospacedDigit()
                }
                .lineLimit(1).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(Color.white.opacity(cold ? 0.18 : 0), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: "\(day(night, .wide)), \(night.low)°F" + (cold ? ", " + String(localized: "Pipes can freeze") : "")))
            }
        }
    }

    @ViewBuilder private var source: some View {
        if let forecast = watch.forecast {
            Text("National Weather Service forecast for \(forecast.zip), read \(forecast.readAt.formatted(date: .abbreviated, time: .shortened)).")
                .accessibilityIdentifier("forecast-" + forecast.zip)
        }
    }

    @ViewBuilder private var warnings: some View {
        if let warnings = watch.forecast?.warnings, !warnings.isEmpty {
            Section("In effect now") {
                ForEach(warnings) { w in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(LocalizedStringKey(w.event)).font(.body.weight(.semibold))
                        if let ends = w.ends {
                            Text("Until \(ends.formatted(Date.FormatStyle(timeZone: watch.calendar.timeZone).weekday(.wide).hour().minute())), \(w.office)").font(.subheadline).foregroundStyle(.secondary)
                        } else {
                            Text(verbatim: w.office).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        } else if watch.forecast?.warnings == nil {
            Section { Text("Weather warnings could not be read just now.").font(.subheadline).foregroundStyle(.secondary) }
        }
    }

    @ViewBuilder private var reminder: some View {
        Toggle("Remind me at 5 PM", isOn: Binding(get: { watch.remind }, set: { on in Task { await watch.setRemind(on) } }))
        Picker("When the low is", selection: $watch.threshold) {
            ForEach(FreezeWatch.thresholds, id: \.self) { Text("\($0)°F or colder").tag($0) }
        }
        if watch.refused {
            Button("Allow notifications in Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
        }
    }

    private var reminderNote: some View {
        Text("Before each night this cold. Pipes in attics, crawl spaces and outside walls are most at risk below 20°F (State Farm). Choose a warmer low if yours are not insulated. In a cold spell, open the app every few days: iOS decides when it may read a new forecast by itself.")
    }

    private var checklist: some View {
        Section("Before the freeze") {
            ForEach(Array(Guide.shared.prevention.enumerated()), id: \.offset) { i, step in
                CheckRow(text: step, done: watch.done.contains(i)) { watch.toggle(i) }
            }
        }
    }
}

struct CheckRow: View {
    let text: String
    let done: Bool
    let tap: () -> Void
    var body: some View {
        Button(action: tap) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(systemName: done ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(done ? Brand.blue : Color.secondary)
                Text(LocalizedStringKey(text)).foregroundStyle(Color.primary).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.vertical, 2)
        .accessibilityAddTraits(done ? .isSelected : [])
    }
}

/// Asks for the ZIP code to watch.
struct ZipStart: View {
    var change = false
    @EnvironmentObject private var watch: FreezeWatch
    @Environment(\.dismiss) private var dismiss
    @State private var zip = ""
    @State private var unknown = false
    @FocusState private var typing: Bool

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if !change { Image(systemName: "thermometer.snowflake").font(.system(size: 52)).foregroundStyle(Brand.blue).padding(.top, 40).accessibilityHidden(true) }
                Text(change ? "Watch another ZIP code" : "Will your pipes freeze this week?").font(.title2.weight(.bold)).multilineTextAlignment(.center)
                Text("Type your home's ZIP code to see the coming nights cold enough to freeze its pipes, and get a reminder that afternoon.")
                    .foregroundStyle(.secondary).multilineTextAlignment(.center)
                TextField("ZIP code", text: $zip)
                    .keyboardType(.numberPad).textContentType(.postalCode).multilineTextAlignment(.center)
                    .font(.title2.monospacedDigit()).padding(14)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .focused($typing)
                    .onChange(of: zip) { new in
                        let digits = String(new.filter(\.isNumber).prefix(5))
                        if digits != new { zip = digits }
                        unknown = false
                    }
                if unknown { Text("We have no US ZIP code area by that number. A nearby one works too.").font(.subheadline).multilineTextAlignment(.center) }
                Button {
                    if watch.set(zip: zip) { dismiss() } else { unknown = true }
                } label: { Text("Show my nights").frame(maxWidth: .infinity) }
                .buttonStyle(.borderedProminent).controlSize(.large).disabled(zip.count != 5)
                Text("For your forecast and local repair help. No account.").font(.footnote).foregroundStyle(.secondary)
            }
            .padding(24)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .toolbar { if change { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } } }
        .onAppear { if change { typing = true } }
    }
}

import PhotosUI
import SwiftUI

enum SpotKind: String, Codable, CaseIterable, Identifiable {
    case water, power
    var id: String { rawValue }
    var title: LocalizedStringKey { self == .water ? "Main water shutoff" : "Breaker panel" }
    var hint: LocalizedStringKey { self == .water ? "Where it is and how it turns. It is often where the water line enters the house, by the water heater or beside the meter." : "Where it is, and which breakers feed the rooms with water pipes." }
}

struct Spot: Codable {
    var note = ""
    var hasPhoto = false
    var saved: Bool { hasPhoto || !note.isEmpty }
}

struct Contact: Codable, Identifiable {
    enum Kind: String, Codable, CaseIterable {
        case plumber, insurer, water
        /// The words on its button when no name was saved with the number.
        var call: String {
            switch self {
            case .plumber: return String(localized: "Call my plumber")
            case .insurer: return String(localized: "Call my insurer's claims line")
            case .water: return String(localized: "Call my water company")
            }
        }
        var title: String {
            switch self {
            case .plumber: return String(localized: "My plumber")
            case .insurer: return String(localized: "My insurer's claims line")
            case .water: return String(localized: "My water company")
            }
        }
    }
    let kind: Kind
    var name = ""
    var phone = ""
    var id: Kind { kind }
    var call: URL? { URL(string: "tel:" + phone.filter { $0.isNumber || $0 == "+" }) }
}

/// What the household writes down before it needs it. Kept in this app's own folder on the phone, sent nowhere.
@MainActor
final class HomeStore: ObservableObject {
    private struct Kept: Codable {
        var spots: [SpotKind: Spot] = [.water: Spot(), .power: Spot()]
        var contacts = Contact.Kind.allCases.map { Contact(kind: $0) }
        var policy = ""
    }
    @Published private var kept = Kept() { didSet { save() } }
    @Published private var photos: [SpotKind: UIImage] = [:]
    private let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    private var file: URL { folder.appendingPathComponent("home.json") }
    private func photoFile(_ kind: SpotKind) -> URL { folder.appendingPathComponent("\(kind.rawValue).jpg") }

    init() {
        if Launch.demo {
            kept.spots[.water] = Spot(note: String(localized: "Basement, left of the water heater. Turn the red handle clockwise until it stops."))
            kept.spots[.power] = Spot(note: String(localized: "Garage wall. Kitchen is 7, laundry is 12."))
            kept.contacts = [Contact(kind: .plumber, name: "North Side Plumbing", phone: "(612) 555-0142"), Contact(kind: .insurer, name: "", phone: "(612) 555-0117"), Contact(kind: .water, name: "", phone: "")]
            return
        }
        if let data = try? Data(contentsOf: file), let read = try? JSONDecoder().decode(Kept.self, from: data) { kept = read }
        for kind in SpotKind.allCases { if let data = try? Data(contentsOf: photoFile(kind)) { photos[kind] = UIImage(data: data) } }
    }

    var spots: [SpotKind: Spot] { kept.spots }
    var contacts: [Contact] { kept.contacts }
    func photo(_ kind: SpotKind) -> UIImage? { photos[kind] }
    func note(_ kind: SpotKind) -> Binding<String> { Binding(get: { self.kept.spots[kind]?.note ?? "" }, set: { self.kept.spots[kind, default: Spot()].note = $0 }) }
    var policy: Binding<String> { Binding(get: { self.kept.policy }, set: { self.kept.policy = $0 }) }
    func contact(_ kind: Contact.Kind) -> Binding<Contact> {
        Binding(get: { self.kept.contacts.first { $0.kind == kind } ?? Contact(kind: kind) },
                set: { new in self.kept.contacts = Contact.Kind.allCases.map { k in k == kind ? new : self.kept.contacts.first { $0.kind == k } ?? Contact(kind: k) } })
    }

    func setPhoto(_ image: UIImage?, for kind: SpotKind) {
        let small = image.map { shrink($0) }
        photos[kind] = small
        if let data = small?.jpegData(compressionQuality: 0.8) { try? data.write(to: photoFile(kind), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]) } else { try? FileManager.default.removeItem(at: photoFile(kind)) }
        kept.spots[kind, default: Spot()].hasPhoto = small != nil
    }

    private func shrink(_ image: UIImage) -> UIImage {
        let longest = max(image.size.width, image.size.height)
        let scale = min(1, 1600 / max(longest, 1))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
    }

    private func save() {
        guard !Launch.demo, let data = try? JSONEncoder().encode(kept) else { return }
        try? data.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}

struct HomeView: View {
    @EnvironmentObject private var home: HomeStore

    var body: some View {
        Form {
            ForEach(SpotKind.allCases) { SpotSection(kind: $0) }
            Section {
                ForEach(Contact.Kind.allCases, id: \.self) { kind in
                    let contact = home.contact(kind)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(verbatim: kind.title).font(.subheadline).foregroundStyle(.secondary)
                        TextField("Name", text: contact.name).textContentType(.organizationName)
                        TextField("Phone number", text: contact.phone).keyboardType(.phonePad).textContentType(.telephoneNumber)
                    }
                    .padding(.vertical, 2)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("Home insurance policy number").font(.subheadline).foregroundStyle(.secondary)
                    TextField("Policy number", text: home.policy).autocorrectionDisabled()
                }
                .padding(.vertical, 2)
            } header: {
                Text("Who to call")
            } footer: {
                Text("What you save here stays on this iPhone. The numbers appear as buttons on the Pipe burst screen.")
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("My home")
    }
}

private struct SpotSection: View {
    let kind: SpotKind
    @EnvironmentObject private var home: HomeStore
    @State private var picked: PhotosPickerItem?
    @State private var camera = false

    var body: some View {
        Section {
            if let photo = home.photo(kind) {
                Image(uiImage: photo).resizable().scaledToFill().frame(height: 200).frame(maxWidth: .infinity).clipped()
                    .listRowInsets(EdgeInsets()).accessibilityLabel(Text("Your photo of it"))
            }
            TextField("Where it is", text: home.note(kind), axis: .vertical).lineLimit(2...6).accessibilityIdentifier("note-\(kind.rawValue)")
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button { camera = true } label: { Label("Take a photo", systemImage: "camera") }
            }
            PhotosPicker(selection: $picked, matching: .images) { Label("Choose a photo", systemImage: "photo") }
            if home.photo(kind) != nil { Button("Remove the photo", role: .destructive) { home.setPhoto(nil, for: kind) } }
        } header: {
            Text(kind.title)
        } footer: {
            Text(kind.hint)
        }
        .onChange(of: picked) { item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) { home.setPhoto(image, for: kind) }
                picked = nil
            }
        }
        .fullScreenCover(isPresented: $camera) { CameraView { home.setPhoto($0, for: kind) }.ignoresSafeArea() }
    }
}

private struct CameraView: UIViewControllerRepresentable {
    let taken: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_: UIImagePickerController, context _: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let view: CameraView
        init(_ view: CameraView) { self.view = view }
        func imagePickerController(_: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { view.taken(image) }
            view.dismiss()
        }
        func imagePickerControllerDidCancel(_: UIImagePickerController) { view.dismiss() }
    }
}

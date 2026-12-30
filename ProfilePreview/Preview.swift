import SwiftUI
import UniformTypeIdentifiers

private struct Profile {
    let name: String
    let tweak: String
    let settings: [String: String]

    init(url: URL) throws {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        var bytes = Data()
        while bytes.count < 65537, let chunk = try file.read(upToCount: 65537 - bytes.count), !chunk.isEmpty {
            bytes.append(chunk)
        }
        let invalid = CocoaError(.fileReadCorruptFile)
        let data = try bytes.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> Data in
            var start: UnsafePointer<UInt8>?
            let length = profile_json(raw.bindMemory(to: UInt8.self).baseAddress, raw.count, &start)
            guard length > 0, let start else { throw invalid }
            return Data(bytes: start, count: length)
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any], json.count == 3,
              let name = json["name"] as? String, (1...64).contains(name.count),
              let tweak = json["tweak"] as? String, (1...64).contains(tweak.count),
              let values = json["values"] as? [String: Any], !values.isEmpty,
              values.values.allSatisfy({ $0 is String || $0 is NSNumber }) else { throw invalid }
        self.name = name
        self.tweak = tweak
        settings = values.mapValues { String(describing: $0) }
    }
}

@main
struct ProfilePreviewApp: App {
    var body: some Scene { WindowGroup { ProfileView() } }
}

private struct ProfileView: View {
    @State private var picking = false
    @State private var failed = false
    @State private var profile: Profile?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button("Открыть профиль .deb", systemImage: "folder") { picking = true }
                    Button("Пример NetHUD", systemImage: "doc.text") {
                        if let url = Bundle.main.url(forResource: "Example", withExtension: "deb") { load(url) }
                    }
                } footer: {
                    Text("Только просмотр. Настройки iPhone и твиков не изменяются.")
                }
                if let profile {
                    Section("Профиль") {
                        LabeledContent("Название", value: profile.name)
                        LabeledContent("Твик", value: profile.tweak)
                    }
                    Section("Параметры файла") {
                        ForEach(profile.settings.keys.sorted(), id: \.self) { key in
                            LabeledContent(key, value: profile.settings[key] ?? "")
                        }
                    }
                }
            }
            .navigationTitle("Profile Preview")
            .fileImporter(isPresented: $picking, allowedContentTypes: [.data]) { result in
                switch result {
                case .success(let url): load(url)
                case .failure: failed = true
                }
            }
            .alert("Не удалось открыть профиль", isPresented: $failed) {
                Button("OK", role: .cancel) {}
            } message: { Text("Выберите доступный файл .deb с настройками в формате jinsb.") }
        }
    }

    private func load(_ url: URL) {
        guard url.pathExtension.lowercased() == "deb", let next = try? Profile(url: url) else {
            failed = true
            return
        }
        profile = next
    }
}

import FridayCore
import Foundation
import Observation
import PhoneKit
import SwiftUI
import Voice

/// The lifelike voices that can be added to this iPhone. In the settings such a voice is written "supertonic:F1".
@MainActor @Observable
final class PhoneVoices {
    static let shared = PhoneVoices()
    enum State: Equatable { case absent, coming(Double?), here }
    static let all: [(model: LocalVoice, name: String, about: String, size: String)] = [
        (.supertonic, "Supertonic", "31 languages, Hindi too", "220 MB"), (.phonon, "Phonon", "Small and quick, English", "175 MB"), (.kokoro, "Kokoro", "The most natural, English. Needs a newer iPhone", "750 MB"),
    ]

    private(set) var states: [LocalVoice: State]
    private(set) var trouble: String?
    @ObservationIgnored private var warm: (model: LocalVoice, mouth: any Mouth)?
    @ObservationIgnored private var getting: Task<Void, Never>?
    /// A voice too big for this iPhone would end the app. Then it isn't tried again by itself.
    private static let trying = "voice.trying"

    private init() {
        states = Dictionary(uniqueKeysWithValues: LocalVoice.allCases.map { ($0, LocalModels.isHere($0.rawValue) && UserDefaults.standard.bool(forKey: "voice.\($0.rawValue)") ? .here : .absent) })
        if let id = UserDefaults.standard.string(forKey: Self.trying), let model = LocalVoice(rawValue: id) {
            UserDefaults.standard.removeObject(forKey: Self.trying)
            broken = model
            trouble = "That voice was too much for this iPhone, so I use Apple's"
        }
    }
    @ObservationIgnored private var broken: LocalVoice?

    static func read(_ voice: String) -> (model: LocalVoice, voice: String)? {
        let parts = voice.split(separator: ":", maxSplits: 1).map(String.init)
        guard parts.count == 2, let model = LocalVoice(rawValue: parts[0]), model.voices.contains(where: { $0.id == parts[1] }) else { return nil }
        return (model, parts[1])
    }

    func get(_ model: LocalVoice, then: @escaping () -> Void) {
        guard states[model] == .absent, getting == nil else { return }
        states[model] = .coming(nil); trouble = nil; broken = nil
        getting = Task {
            do {
                try await model.download { part in Task { @MainActor in if case .coming = self.states[model] { self.states[model] = .coming(part) } } }
                states[model] = .coming(nil)
                try await load(model)
                UserDefaults.standard.set(true, forKey: "voice.\(model.rawValue)")
                // It can be had again, so it needn't fill your backup.
                if var place = LocalModels.place(of: model.rawValue) { var how = URLResourceValues(); how.isExcludedFromBackup = true; try? place.setResourceValues(how) }
                states[model] = .here
                then()
            } catch {
                states[model] = .absent
                trouble = "That didn't work. \(error.localizedDescription)"
            }
            getting = nil
        }
    }

    func remove(_ model: LocalVoice) {
        if warm?.model == model { warm = nil }
        do { try LocalModels.remove(model.rawValue); UserDefaults.standard.removeObject(forKey: "voice.\(model.rawValue)"); states[model] = .absent } catch { trouble = "I couldn't remove it" }
    }

    private func load(_ model: LocalVoice) async throws {
        guard warm?.model != model else { return }
        warm = nil
        let mouth = model.mouth()
        UserDefaults.standard.set(model.rawValue, forKey: Self.trying)
        defer { UserDefaults.standard.removeObject(forKey: Self.trying) }
        try await mouth.load { _ in }
        warm = (model, mouth)
    }

    /// The sound of it, or `nil` if Apple's voice should speak: this one is still waking up, or can't.
    func sound(_ words: String, _ voice: String, speed: Double, waits: Bool) async -> (samples: [Float], rate: Double)? {
        guard let (model, voice) = Self.read(voice), states[model] == .here, broken != model else { return nil }
        if warm?.model != model {
            if !waits { Task { try? await load(model) }; return nil }
            guard (try? await load(model)) != nil else { return nil }
        }
        guard let mouth = warm?.mouth, let sound = try? await mouth.say(words, voice: voice, speed: speed), !sound.samples.isEmpty else { return nil }
        return sound
    }

    /// The first answer then needn't wait.
    func warmUp(_ voice: String) { if let (model, _) = Self.read(voice), states[model] == .here, broken != model, warm == nil { Task { try? await load(model) } } }
    /// The iPhone needs the room.
    func rest() { warm = nil }
}

struct VoicesPage: View {
    @Environment(\.theme) private var theme
    @Bindable var phone: Phone
    private let voices = PhoneVoices.shared
    @State private var apple: [(id: String, name: String, about: String)] = []
    @State private var leaving: LocalVoice?

    var body: some View {
        Page(name: "Friday's voice") {
            ForEach(PhoneVoices.all, id: \.model) { one in
                Section {
                    switch voices.states[one.model] ?? .absent {
                    case .absent: Button("Download, \(one.size)") { voices.get(one.model) { pick("\(one.model.rawValue):\(one.model.voices[0].id)") } }
                    case .coming(let part):
                        VStack(alignment: .leading, spacing: 8) {
                            Text(part.map { "\(Int($0 * 100)) % of \(one.size)" } ?? "Getting ready. This can take a minute. Please stay here").font(.footnote).foregroundStyle(theme.quiet)
                            if let part { ProgressView(value: part) } else { ProgressView().progressViewStyle(.linear) }
                        }.padding(.vertical, 4)
                    case .here:
                        ForEach(one.model.voices, id: \.id) { voice in row("\(one.model.rawValue):\(voice.id)", voice.name, voice.about) }
                        Button("Remove, \(one.size)", role: .destructive) { leaving = one.model }
                    }
                } header: { Text(one.name) } footer: { Foot { Text(one.about) } }
            }
            Section {
                row("", "The best one here", "Apple")
                ForEach(apple, id: \.id) { row($0.id, $0.name, $0.about) }
            } header: { Text("Apple's") } footer: { Foot { Text(voices.trouble ?? "More of these are free: Settings app, Accessibility, Read & Speak, Voices.") } }
        }
        .task { apple = Speaking.voices() }
        .confirmationDialog("Remove this voice?", isPresented: .init(get: { leaving != nil }, set: { if !$0 { leaving = nil } }), titleVisibility: .visible) {
            Button("Remove", role: .destructive) {
                guard let leaving else { return }
                if phone.settings.voice.hasPrefix(leaving.rawValue + ":") { phone.settings.voice = "" }
                voices.remove(leaving)
            }
        } message: { Text("You can download it again.") }
    }

    private func pick(_ id: String) { phone.settings.voice = id; phone.sample() }

    private func row(_ id: String, _ name: String, _ about: String) -> some View {
        Button { pick(id) } label: {
            HStack {
                Text(name).foregroundStyle(theme.words)
                Text(about).font(.footnote).foregroundStyle(theme.quiet).lineLimit(1)
                Spacer()
                if phone.settings.voice == id { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(theme.glow) }
            }.contentShape(.rect)
        }
        .buttonStyle(.plain).accessibilityAddTraits(phone.settings.voice == id ? .isSelected : [])
    }
}

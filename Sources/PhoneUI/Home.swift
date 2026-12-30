import PhoneKit
import PhotosUI
import StarUI
import SwiftUI

struct Home: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var calm
    let phone: Phone
    @Binding var burst: Int
    @Binding var star: CGPoint
    @Binding var starSize: Double
    @Binding var sheet: PhoneRoom.Sheet?
    @State private var draft = ""
    @State private var photo: Data?
    @FocusState private var typing: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                RoundButton("History", "clock.arrow.circlepath") { sheet = .history }
                Spacer()
                if !phone.turns.isEmpty, !phone.isBusy { RoundButton("New talk", "square.and.pencil") { phone.clear() }.transition(.opacity) }
                RoundButton("Settings", "gearshape") { sheet = .settings }
            }
            .padding(.horizontal, 16).padding(.top, 4)
            if phone.turns.isEmpty { rest } else { talk }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .bottom, spacing: 0) { below }
        .contentShape(.rect)
        .onTapGesture { typing = false }
        .animation(calm ? nil : .spring(duration: 0.45, bounce: 0), value: phone.turns.isEmpty)
        .animation(calm ? nil : .spring(duration: 0.35, bounce: 0), value: phone.agreeing)
        .animation(calm ? nil : .spring(duration: 0.35, bounce: 0), value: typing)
    }

    private func bigStar(_ size: Double) -> some View {
        Button { typing = false; if phone.isBusy && phone.agreeing == nil && phone.missing == nil { phone.stop() } else { phone.listen() } } label: {
            LivingStar(phone.star == .hidden ? .listening("") : phone.star, light: theme.light, voice: phone.voice, size: size, burst: burst)
                .background { if !theme.isNight { Circle().fill(RadialGradient(colors: theme.orb + [.clear], center: .center, startRadius: 0, endRadius: size * 0.3)).frame(width: size * 0.6, height: size * 0.6) } }
                .contentShape(.circle.inset(by: size * 0.16))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(phone.isListening ? "I'm done talking" : phone.isBusy ? "Stop" : "Talk to Friday")
        .onGeometryChange(for: CGPoint.self) { let box = $0.frame(in: .named("room")); return CGPoint(x: box.midX, y: box.midY) } action: { (star, starSize) = ($0, size) }
    }

    // MARK: At rest

    private var rest: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            bigStar(typing ? 170 : 330).padding(.vertical, typing ? -30 : -46)
            Text(phone.isListening ? (heard.isEmpty ? "I'm listening" : heard) : greeting)
                .font(.title.weight(.semibold)).multilineTextAlignment(.center).lineLimit(5).minimumScaleFactor(0.7).contentTransition(.opacity)
                .padding(.horizontal, 28)
            Text(phone.isListening ? "Tap the star when you're done" : "Tap the star and talk")
                .font(.subheadline).foregroundStyle(theme.quiet).padding(.top, 8)
            Spacer(minLength: 0)
            Spacer(minLength: 0)
            if !phone.isListening, !typing { ideas.padding(.bottom, 14).transition(.opacity) }
        }
        .frame(maxWidth: .infinity)
    }

    private var heard: String { if case .listening(let words) = phone.star { words } else { "" } }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: .now)
        return "Good \(hour < 5 ? "evening" : hour < 12 ? "morning" : hour < 18 ? "afternoon" : "evening")"
    }

    private var ideas: some View {
        // What you did last comes first.
        let own = phone.history.reversed().filter { $0.ending != .failed && !$0.said.isEmpty && $0.said.count < 40 }.map(\.said)
        let some = ["What's on my calendar today?", "Remind me to call home at 6 pm", "Set a timer for 10 minutes", "Why is the sky blue?"]
        let all = (own + some).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }.prefix(5)
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(all, id: \.self) { idea in
                    Button { phone.say(idea) } label: { Text(idea).font(.subheadline).lineLimit(1).padding(.horizontal, 15).frame(height: 40).contentShape(.capsule) }.buttonStyle(Pressed()).glassy(.capsule)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 6)
        }
        .scrollClipDisabled()
    }

    // MARK: The talk

    private var talk: some View {
        VStack(spacing: 0) {
            bigStar(150).padding(.top, -26).padding(.bottom, -24)
            ScrollView {
                VStack(alignment: .leading, spacing: 26) { ForEach(phone.turns) { TurnView(phone: phone, turn: $0) } }
                    .frame(maxWidth: 640).frame(maxWidth: .infinity)
                    .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 22)
            }
            .defaultScrollAnchor(.bottom, for: .sizeChanges)
            .defaultScrollAnchor(.top, for: .alignment)
            .scrollDismissesKeyboard(.interactively)
            .mask { LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.04), .init(color: .black, location: 0.97), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom) }
            if phone.isListening { Text(heard.isEmpty ? "I'm listening" : heard).font(.title3.weight(.medium)).multilineTextAlignment(.center).lineLimit(4).padding(.horizontal, 24).padding(.bottom, 12).transition(.opacity) }
        }
    }

    // MARK: Below

    @ViewBuilder private var below: some View {
        VStack(spacing: 10) {
            if let question = phone.agreeing { Agree(question: question) { phone.agree($0) }.transition(.move(edge: .bottom).combined(with: .opacity)) }
            if let missing = phone.missing { Text(missing).font(.headline).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 22) }
            if let photo, let image = Image(data: photo) {
                HStack {
                    image.resizable().scaledToFill().frame(width: 58, height: 58).clipShape(.rect(cornerRadius: 14, style: .continuous))
                    Text("Ask about this picture").font(.subheadline).foregroundStyle(theme.quiet)
                    Spacer()
                    Button("Remove the picture", systemImage: "xmark.circle.fill") { self.photo = nil }.labelStyle(.iconOnly).font(.title3).foregroundStyle(theme.quiet).frame(width: 44, height: 44)
                }
                .padding(.horizontal, 22)
            }
            HStack(spacing: 4) {
                PictureButton(photo: $photo).disabled(phone.isBusy)
                TextField("", text: $draft, prompt: Text(phone.missing != nil ? "Your answer" : photo != nil ? "What do you want to know?" : "Ask Friday").foregroundStyle(theme.faint), axis: .vertical)
                    .textFieldStyle(.plain).lineLimit(1...5).focused($typing).submitLabel(.send).onSubmit(send)
                    .onChange(of: draft) { if draft.hasSuffix("\n") { draft.removeLast(); send() } }
                    .padding(.vertical, 13)
                main
            }
            .padding(.horizontal, 5)
            .glassy(.rect(cornerRadius: 27, style: .continuous))
            .padding(.horizontal, 14)
        }
        .padding(.bottom, 8)
    }

    /// Talk, send or stop: whichever makes sense now.
    private var main: some View {
        let hasWords = !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || photo != nil
        let waits = phone.agreeing != nil || phone.missing != nil
        let what: (name: String, image: String) = phone.isBusy && !waits ? ("Stop", "stop.fill") : hasWords ? ("Send", "arrow.up") : phone.isListening ? ("I'm done talking", "waveform") : ("Talk", "mic.fill")
        return Button {
            if phone.isBusy, !waits { phone.stop() } else if hasWords { send() } else { typing = false; phone.listen() }
        } label: {
            Image(systemName: what.image).font(.system(size: 16, weight: .bold)).contentTransition(.symbolEffect(.replace)).foregroundStyle(theme.onGlow).frame(width: 38, height: 38)
                .background(phone.isBusy && !waits ? theme.bad : theme.glow, in: .circle).frame(width: 44, height: 44).contentShape(.circle)
        }
        .buttonStyle(Pressed()).accessibilityLabel(what.name)
    }

    private func send() {
        let words = draft
        if let photo {
            (draft, self.photo) = ("", nil)
            typing = false
            Task { let read = await Pictures.words(in: photo); phone.ask(about: photo, words: read, words.trimmingCharacters(in: .whitespacesAndNewlines)) }
        } else if !words.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            draft = ""
            typing = false
            phone.say(words)
        }
    }
}

/// What you said, and what came of it.
struct TurnView: View {
    @Environment(\.theme) private var theme
    let phone: Phone
    let turn: Turn

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !turn.said.isEmpty {
                Text(turn.said).font(.body).padding(.horizontal, 15).padding(.vertical, 10)
                    .background(theme.soft(), in: .rect(cornerRadius: 20, style: .continuous))
                    .frame(maxWidth: .infinity, alignment: .trailing).padding(.leading, 44)
            }
            if !turn.steps.isEmpty {
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(Array(turn.steps.enumerated()), id: \.offset) { _, step in Label(step, systemImage: "checkmark").font(.subheadline).foregroundStyle(theme.quiet).labelStyle(Step()) }
                }
            }
            if turn.ending == .going {
                HStack(spacing: 9) { ProgressView().controlSize(.small); Text(doing).font(.subheadline).foregroundStyle(theme.quiet) }.accessibilityElement(children: .combine)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 9) {
                    if turn.ending != .answered { Image(systemName: turn.ending == .done ? "checkmark.circle.fill" : "exclamationmark.circle.fill").foregroundStyle(turn.ending == .done ? theme.good : theme.bad).accessibilityLabel(turn.ending == .done ? "Done" : "It didn't work") }
                    Text(turn.answer).font(.title3).lineSpacing(3).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 8) {
                    if let link = turn.link, let name = turn.linkName { small(name, "magnifyingglass") { phone.openLink(link) } }
                    if phone.canUndo == turn.id { small("Undo", "arrow.uturn.backward") { phone.undo() } }
                    if turn.ending == .answered, turn.by != "iPhone" { Text(turn.by).font(.caption).foregroundStyle(theme.faint) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contextMenu { if !turn.answer.isEmpty { ShareLink(item: turn.answer); if !turn.said.isEmpty { Button("Say it again", systemImage: "arrow.clockwise") { phone.say(turn.said) } } } }
    }

    private var doing: String {
        switch phone.star { case .working(let words, _, _): words; case .asking: "Waiting for you"; default: "Thinking" }
    }

    private func small(_ name: String, _ image: String, act: @escaping () -> Void) -> some View {
        Button(action: act) { Label(name, systemImage: image).font(.subheadline.weight(.medium)).padding(.horizontal, 14).frame(minHeight: 36).background(theme.soft(), in: .capsule).frame(minHeight: 44).contentShape(.rect) }.buttonStyle(Pressed())
    }

    private struct Step: LabelStyle {
        @Environment(\.theme) private var theme
        func makeBody(configuration: Configuration) -> some View { HStack(alignment: .firstTextBaseline, spacing: 9) { configuration.icon.font(.caption.weight(.bold)).foregroundStyle(theme.good); configuration.title } }
    }
}

/// A yes or no, for something that can't be taken back.
struct Agree: View {
    @Environment(\.theme) private var theme
    let question: Agreeing
    let answer: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(question.title).font(.headline)
            if let words = question.message, !words.isEmpty { ScrollView { Text(words).font(.body).frame(maxWidth: .infinity, alignment: .leading) }.frame(maxHeight: 150).fixedSize(horizontal: false, vertical: true) }
            HStack(spacing: 10) {
                Button { answer(false) } label: { Text("No").font(.body.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 48).background(theme.soft(), in: .capsule) }
                Button { answer(true) } label: { Text(question.yes).font(.body.weight(.semibold)).foregroundStyle(theme.onGlow).frame(maxWidth: .infinity, minHeight: 48).background(theme.warn, in: .capsule) }
            }
            .buttonStyle(Pressed())
        }
        .padding(18)
        .glassy(.rect(cornerRadius: 28, style: .continuous))
        .padding(.horizontal, 14)
    }
}

import Foundation
import FridayCore

/// What an AI wants done on the iPhone. It only picks from what the iPhone can do; plain code does it, and says what happened.
public struct PhonePlan: Equatable, Sendable {
    /// An answer, or what it couldn't do.
    public var say: String?
    /// What it still needs to know.
    public var ask: String?
    public var steps: [Order]
    /// Steps that weren't what the iPhone knows, or had no real time in them.
    public var lost = 0

    public static func prompt(_ said: String, before: [Planner.Exchange] = [], now: Date = .now, zone: TimeZone = .current, hasMac: Bool, usual: Order.Messenger = .messages) -> Planner.Sent {
        let clock = DateFormatter()
        clock.locale = Locale(identifier: "en_US_POSIX"); clock.timeZone = zone; clock.dateFormat = "EEEE yyyy-MM-dd'T'HH:mm"
        let system = """
            You are Friday, the friendly voice assistant on the user's iPhone. It is \(clock.string(from: now)).
            Decide what the user wants. Reply with one JSON object and nothing else: {"do": [steps], "say": "", "ask": ""}

            These steps exist, and no others. Times look like 2026-12-31T09:00.
            {"act":"remind","what":"Buy milk","at":"TIME"}   without "at" it is only on the list. Also for notes and shopping lists, one step for each thing
            {"act":"event","title":"Lunch with Sam","at":"TIME","minutes":60}
            {"act":"move","title":"Dentist","at":"TIME"}   an event that is already in the calendar
            {"act":"drop","kind":"timer|alarm|reminder|event","what":"Dentist"}   "what" may be "all"; leave it out for the only or last one
            {"act":"timer","seconds":600}   {"act":"alarm","at":"TIME"}
            {"act":"agenda","day":"today|tomorrow|week"}   {"act":"reminders"}   these are read out to the user
            {"act":"message","app":"WhatsApp|Messages|Telegram|Mail","to":"Mum","text":"I'm late"}   it is only written: the user presses send
            {"act":"chat","app":"WhatsApp","to":"Mum"}   {"act":"call","to":"Mum"}
            {"act":"open","app":"Spotify"}
            {"act":"find","in":"Web|YouTube|Spotify|Maps|App Store|Amazon","what":"lo-fi"}   also to play something
            {"act":"map","to":"Pune airport"}   the way there
            {"act":"light","on":true}   {"act":"battery"}
            {"act":"settings","page":"\(Order.SettingsPage.allCases.map(\.rawValue).joined(separator: "|"))"}   no app may switch these, so this only shows the page
            {"act":"shortcut","name":"Good Night"}   only if the user names a shortcut
            \(hasMac ? #"{"act":"mac","text":"make a note: buy milk"}   for things in apps or files on the user's Mac, or if they say so"# : "")

            Rules:
            - Do what the user means, with as many steps as it takes, in order. Leave "say" empty then: the phone itself says what was done. Never claim in "say" that something was done.
            - A question, or just talk: "do" is empty, and "say" is the answer. It is read out loud: one to three short, plain sentences, more only if they ask you to write or explain. No lists, no Markdown, no links. If you aren't sure of a fact, say so.
            - Anything that changes by the hour (weather, news, scores, prices): a "find" step on the Web.
            - If you can't do it with these steps, take the step that helps most, and say in one short sentence what is left to the user. Nothing here can switch settings, change the volume, press buttons in other apps, or read messages.
            - Only if you can't go on without it: "do" is empty and "ask" is one short question.
            - Write a message as the user would say it to that person: "ask Priya if she is free" becomes "Are you free?". Without an app named, use \(usual.rawValue).
            - Names stay as the user says them. "Him", "it" or "change it to ten" mean what was said earlier.
            - "say" and "ask" are in the user's language.
            """
        let earlier = before.isEmpty ? "" : "Earlier in this talk:\n" + before.suffix(6).map { "The user said: \($0.question)\nFriday: \($0.answer)\n" }.joined() + "\nNow the user says: "
        return Planner.Sent(system: system, prompt: earlier + said)
    }

    /// `nil` if it isn't a plan: then it is an answer in plain words.
    public static func read(_ text: String, said: String, now: Date = .now, calendar: Calendar = .current, hasMac: Bool) -> PhonePlan? {
        guard let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}"), start < end,
              let all = try? JSONSerialization.jsonObject(with: Data(text[start...end].utf8)) as? [String: Any], all["do"] != nil || all["say"] != nil || all["ask"] != nil else { return nil }
        func words(_ value: Any?) -> String? { (value as? String).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.flatMap { $0.isEmpty ? nil : $0 } }
        let wanted = all["do"] as? [[String: Any]] ?? [], steps = wanted.prefix(20).compactMap { step($0, said, now, calendar, hasMac, words) }
        return PhonePlan(say: words(all["say"]), ask: words(all["ask"]), steps: steps, lost: wanted.count - steps.count)
    }

    /// Whatever isn't exactly one of the steps is left out.
    private static func step(_ one: [String: Any], _ said: String, _ now: Date, _ calendar: Calendar, _ hasMac: Bool, _ words: (Any?) -> String?) -> Order? {
        func text(_ key: String) -> String? { words(one[key]) }
        func time() -> Date? {
            guard let raw = text("at") else { return nil }
            let clock = DateFormatter()
            clock.locale = Locale(identifier: "en_US_POSIX"); clock.calendar = calendar; clock.timeZone = calendar.timeZone
            for format in ["yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd HH:mm"] { clock.dateFormat = format; if let date = clock.date(from: raw) { return date > now.addingTimeInterval(-60) ? date : nil } }
            return nil
        }
        func messenger() -> Order.Messenger { Order.Messenger.allCases.first { $0.rawValue.lowercased() == text("app")?.lowercased() } ?? .messages }
        func number(_ key: String) -> Int? { (one[key] as? NSNumber)?.intValue }
        switch text("act") {
        // A time that can't be read must not become a reminder without one.
        case "remind": return text("what").flatMap { what in text("at") == nil ? .remind(what, nil) : time().map { .remind(what, $0) } }
        case "event": guard let title = text("title"), let at = time() else { return nil }; return .event(title, at, minutes: min(1440, max(5, number("minutes") ?? 60)))
        case "move": guard let title = text("title"), let at = time() else { return nil }; return .move(title, at, hasTime: true)
        case "drop": return Order.Kind(rawValue: text("kind") ?? "").map { .drop($0, text("what")) }
        case "timer": return number("seconds").flatMap { (1...86400).contains($0) ? .timer(seconds: $0) : nil }
        case "alarm": return time().map { .alarm($0) }
        case "agenda": return Order.Day(rawValue: text("day") ?? "today").map { .agenda($0) }
        case "reminders": return .reminders
        case "message": return text("text").map { .message(messenger(), to: text("to"), $0) }
        case "chat": return text("to").map { .chat(messenger(), $0, call: false) }
        case "call": return text("to").map { .call($0) }
        case "open": return text("app").flatMap(PhoneApp.named).map { .open($0) }
        case "find": guard let finder = Order.Finder.named(text("in")), let what = text("what") else { return nil }; return .find(finder, what)
        case "map": return text("to").map { .map($0) }
        case "light": return (one["on"] as? Bool).map { .light($0) }
        case "battery": return .battery
        case "settings": return Order.SettingsPage(rawValue: text("page") ?? "").map { .settings($0) }
        // A shortcut can do anything, so you must have named it yourself.
        case "shortcut": return text("name").flatMap { said.localizedCaseInsensitiveContains($0) ? .shortcut($0) : nil }
        case "mac": return hasMac ? text("text").map { .mac($0) } : nil
        default: return nil
        }
    }
}

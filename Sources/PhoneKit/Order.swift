import Foundation
import FridayCore

/// What you want done on the iPhone. Read by plain code: no AI, no waiting, and nothing leaves the phone.
public enum Order: Equatable, Sendable {
    /// Without a time it is only on the list.
    case remind(String, Date?)
    case event(String, Date, minutes: Int)
    case timer(seconds: Int)
    case alarm(Date)
    case message(Messenger, to: String?, String)
    /// "Text Mum I'm late": where the name ends, only your contacts can tell. `or`: when nobody there fits.
    indirect case words(Messenger, String, or: Order)
    /// Only the chat with somebody. `call`: you wanted to call there, and that button is yours to press.
    case chat(Messenger, String, call: Bool)
    case call(String)
    case agenda(Day)
    case site(Site)
    case map(String)
    case open(PhoneApp)
    case shortcut(String)
    /// On your Mac, by the Friday there.
    case mac(String)
    /// It is clear what you want, but something is missing.
    case missing(String, whole: String)
    /// Everything else is for the AI.
    case ask(String)

    public enum Messenger: String, Sendable, CaseIterable { case messages = "Messages", whatsApp = "WhatsApp", mail = "Mail", telegram = "Telegram" }
    public enum Day: String, Sendable { case today, tomorrow, week }

    public static func read(_ said: String, now: Date = .now, calendar: Calendar = .current) -> Order {
        let text = opening(said.replacing("’", with: "'").replacing("“", with: "\"").replacing("”", with: "\""))
        guard !text.isEmpty else { return .ask(said) }
        // "Don't remind me" is no order.
        if text.first(#"^(don't|do not|never|stop|cancel|delete|remove|how|why|should|did|does|do i need|can i|what if)\b"#) != nil { return .ask(said) }
        let readers: [() -> Order?] = [
            { readMac(text) }, { readTimer(text) }, { readAlarm(text, now, calendar) }, { readRemind(text, said, now, calendar) }, { readEvent(text, said, now, calendar) }, { readAgenda(text) }, { readMessage(text) },
            { readCall(text) }, { readMap(text) }, { readShortcut(text) }, { readOpen(text) }, { readSite(text) },
        ]
        var found: Order?
        for reader in readers where found == nil { found = reader() }
        switch found {
        case .missing, nil: break
        case .some(let order): return order
        }
        // "Set a tier for 5 minutes": one letter wrong, by the keyboard or by the ears.
        if let mended = mended(text), mended != text {
            switch read(mended, now: now, calendar: calendar) {
            case .ask, .missing: break
            case let order: return order
            }
        }
        return found ?? .ask(said)
    }

    private static let keywords = ["timer", "alarm", "reminder", "calendar", "remind", "minutes", "seconds", "hours", "tomorrow"]

    private static func mended(_ text: String) -> String? {
        guard text.first(#"^(set|start|make|create|add|put|wake|remi?n?d?|schedule)\b"#) != nil else { return nil }
        return text.split(separator: " ").map { word in
            let plain = word.lowercased()
            guard plain.count >= 4, plain.allSatisfy(\.isLetter), !keywords.contains(plain), !keywords.contains(plain + "s") else { return String(word) }
            return keywords.first { isOneOff(Array(plain), Array($0)) } ?? String(word)
        }.joined(separator: " ")
    }

    /// One letter more, less or different, or two swapped.
    private static func isOneOff(_ a: [Character], _ b: [Character]) -> Bool {
        guard abs(a.count - b.count) <= 1, a != b else { return false }
        let start = zip(a, b).prefix { $0 == $1 }.count
        let (restA, restB) = (a.dropFirst(start), b.dropFirst(start))
        if a.count == b.count { return restA.dropFirst().elementsEqual(restB.dropFirst()) || restA.count >= 2 && restA.dropFirst(2).elementsEqual(restB.dropFirst(2)) && Array(restA.prefix(2).reversed()) == Array(restB.prefix(2)) }
        return a.count < b.count ? restA.elementsEqual(restB.dropFirst()) : restA.dropFirst().elementsEqual(restB)
    }

    /// Something to do that nothing here can do. A small AI would explain how instead of saying so.
    public static func isBeyond(_ said: String) -> Bool {
        opening(said).first(#"^(set|remind|schedule|turn (on|off|up|down)|switch (on|off)|delete|cancel|remove|send|open|launch|start|play|pause|book|order|buy|pay|post|book|mute|lock|move|rename) \S"#) != nil && said.last != "?"
    }

    /// Without "Hey Friday, can you please".
    static func opening(_ said: String) -> String {
        var text = said.trimmingCharacters(in: .whitespacesAndNewlines)
        while let found = text.first(#"^(hey|hi|hello|ok|okay|friday|please|now|can you|could you|would you|will you|i want you to|i need you to|just)\b[ ,.!]*"#), !found.range.isEmpty { text.removeSubrange(found.range) }
        // Not the words you want to send: "text Mum saying thank you".
        while let found = text.first(#"(?<!saying|says|that|:)[ ,]+(please|friday|thanks|thank you)[.!?]*$"#) { text.removeSubrange(found.range) }
        return text
    }

    private static func readMac(_ text: String) -> Order? {
        if let found = text.first(#"^(?:on|in|with) (?:my|the) mac(?:book)?[ ,:]+(.+)$"#), let rest = found.parts[1] { return .mac(rest.sentence) }
        if let found = text.first(#"^(?:tell|ask) (?:my|the) mac(?:book)? (?:to )?(.+)$"#), let rest = found.parts[1] { return .mac(rest.sentence) }
        if let found = text.first(#"^(.+?) on (?:my|the) mac(?:book)?[.!]?$"#), let rest = found.parts[1], rest.first(#"^(what|who|why|how|is|are)\b"#) == nil { return .mac(rest.sentence) }
        return nil
    }

    private static func readTimer(_ text: String) -> Order? {
        guard text.first(#"\btimer\b"#) != nil, text.first(#"^(set|start|make|create|put|begin|timer|a timer|\S+[ -]minutes? timer|\S+[ -]seconds? timer|\S+[ -]hours? timer)\b"#) != nil else { return nil }
        guard let seconds = When.length(text) else { return .missing("For how long?", whole: text + " for ") }
        return seconds <= 86400 ? .timer(seconds: seconds) : nil
    }

    private static func readAlarm(_ text: String, _ now: Date, _ calendar: Calendar) -> Order? {
        guard text.first(#"^(set|make|create|put|add) (an? |the |my )?alarm\b|^alarm\b|^wake me( up)?\b"#) != nil else { return nil }
        // An alarm at 6 is in the morning, where a reminder at 6 is not.
        var plain = text
        guard let clock = When.time(&plain) else {
            if let when = When.read(text, now: now, calendar: calendar), when.hasTime { return .alarm(when.date) }
            return .missing("At what time?", whole: text + " at ")
        }
        guard !clock.isSure, clock.hour < 12, text.first(#"\b(tonight|afternoon|evening|night)\b"#) == nil else { return When.read(text, now: now, calendar: calendar).map { .alarm($0.date) } }
        let isTomorrow = text.first(#"\btomorrow\b"#) != nil
        guard var date = calendar.date(bySettingHour: clock.hour, minute: clock.minute, second: 0, of: now) else { return nil }
        if date <= now || isTomorrow { date = calendar.date(byAdding: .day, value: 1, to: date)! }
        return .alarm(date)
    }

    private static func readRemind(_ text: String, _ said: String, _ now: Date, _ calendar: Calendar) -> Order? {
        let patterns = [
            #"^remind me(?: again)?\b(.*)$"#, #"^(?:set|make|create|add) (?:me )?(?:an? |the )?(?:new )?reminder\b(.*)$"#,
            #"^(?:add|put) (.+?) (?:to|on|in) (?:my |the )?(?:reminders?|to-?do(?: list)?|to do(?: list)?|shopping list|list)\b(.*)$"#, #"^don't let me forget\b(.*)$"#,
        ]
        for pattern in patterns {
            guard let found = text.first(pattern) else { continue }
            let words = found.parts.dropFirst().compactMap { $0 }.joined(separator: " ")
            let when = When.read(words, now: now, calendar: calendar)
            var what = (when?.rest ?? words).tidy
            while let start = what.first(#"^(to|about|that|of|for|i have to|i need to|i must|saying)\b[ ,:]*"#) { what.removeSubrange(start.range) }
            while let end = what.first(#"[ ,]+(at|on|by|to|for)$"#) { what.removeSubrange(end.range) }
            what = what.tidy
            guard !what.isEmpty else { return .missing("What should I remind you of?", whole: text + " to ") }
            // It keeps its time when you named only a day: the list shows it all day.
            return .remind(what.sentence, when?.date)
        }
        return nil
    }

    private static func readEvent(_ text: String, _ said: String, _ now: Date, _ calendar: Calendar) -> Order? {
        let patterns = [
            #"^(?:put|add) (.+?) (?:in|on|to|into) (?:my |the )?calendar\b(.*)$"#, #"^(?:schedule|book) (.+)$"#,
            #"^(?:create|make|add|set up|set) (?:an? )?(?:new )?(?:calendar )?(?:event|appointment)\b(.*)$"#, #"^(?:create|make|add|set up) (?:an? )?((?:meeting|call|lunch|dinner|breakfast)\b.*)$"#,
        ]
        for (place, pattern) in patterns.enumerated() {
            guard let found = text.first(pattern) else { continue }
            var words = found.parts.dropFirst().compactMap { $0 }.joined(separator: " ")
            var minutes = 60
            if let long = words.first(#"\bfor (.+?(?:hours?|hrs?|minutes?|mins?|hour and a half))\b"#), let seconds = When.length(long.parts[1] ?? "") {
                minutes = max(5, seconds / 60)
                words.replaceSubrange(long.range, with: " ")
            }
            let when = When.read(words, now: now, calendar: calendar)
            // "Book a table" isn't about the calendar.
            if place == 1, when == nil { return nil }
            var title = (when?.rest ?? words).tidy
            while let start = title.first(#"^(an? |the |called |named |for |about |titled )"#) { title.removeSubrange(start.range) }
            while let end = title.first(#"[ ,]+(at|on|by|to|for|from)$"#) { title.removeSubrange(end.range) }
            guard !title.tidy.isEmpty else { return .missing("What is it called?", whole: text + " called ") }
            guard let when, when.hasTime else { return .missing("At what time?", whole: text + " at ") }
            return .event(title.tidy.sentence, when.date, minutes: minutes)
        }
        return nil
    }

    private static func readAgenda(_ text: String) -> Order? {
        let asks = [
            #"^(what|anything|do i have|show|read|tell me|give me|is there).*\b(calendar|agenda|schedule|appointments?|meetings?|plans?|reminders)\b"#,
            #"^what('s| is| do i have)? (on |planned |happening )?(for )?(today|tomorrow|this week)$"#, #"^(what does|how does) my (day|week|tomorrow) look"#, #"^my (day|agenda|schedule|calendar)\b"#,
        ]
        let plain = text.tidy
        guard asks.contains(where: { plain.first($0) != nil }), plain.first(#"\b(my|i|today|tomorrow|week|anything)\b"#) != nil else { return nil }
        return .agenda(plain.first(#"\bweek\b"#) != nil ? .week : plain.first(#"\btomorrow\b"#) != nil ? .tomorrow : .today)
    }

    /// "Send uh what's app message to Mum": as it was meant.
    private static func cleaned(_ text: String) -> String {
        text.replacingOccurrences(of: #"\b(uh+|um+|erm+)\b(?!,? huh)[, ]*"#, with: "", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: #"(?<=\w )what'?s[ -]?app\b|^whats[ -]app\b"#, with: "WhatsApp", options: [.regularExpression, .caseInsensitive])
    }

    private static func readMessage(_ said: String) -> Order? {
        var text = cleaned(said)
        let names = #"(whatsapp|telegram|imessage|mail|email|e-mail|text|sms|message)"#
        // "Text Mum on WhatsApp saying hi": the app stands after the person. Later it may be part of what you say: "text Sam: I saw it on WhatsApp".
        var named: String?
        // "Open WhatsApp and text Mum hi": it opens anyway.
        if let found = text.first(#"^(?:open|launch|start|go to) (?:up )?(?:the |my )?(whatsapp|telegram|messages|mail)(?: app)?(?:,? and(?: then)?|,| then) (?=(?:send|write|text|message|tell|say)\b)"#) {
            named = found.parts[1]
            text = String(text[found.range.upperBound...])
        }
        let place = #" (?:on|in|via|using|through|over|with) (?:my )?(whatsapp|telegram|imessage|mail|email)(?: app)?"#
        if let found = text.first(#"^((?:send|write|make|text|message)\b(?:(?! saying | that |[:,]).)*?)\#(place)(?=$|[:,.!]| saying | that )"#) ?? text.first(#"^((?:send|write) (?:an? )?message\b[^:,]*? saying .+)\#(place)[.!]?$"#), let start = found.parts[1] {
            named = found.parts[2]
            text = start + text[found.range.upperBound...]
        }
        func app(_ name: String?) -> Messenger {
            switch (named ?? name)?.lowercased() { case "whatsapp": .whatsApp; case "telegram": .telegram; case "mail", "email", "e-mail": .mail; default: .messages }
        }
        // "Write a WhatsApp message to Mum that I'll be late", "text Sam: on my way", "WhatsApp Mum I'm late".
        let patterns: [(String, app: Int?, who: Int?, what: Int)] = [
            (#"^(?:send|write|make) (?:an? |the )?(?:new )?\#(names)(?: message)?(?: to (.+?))?(?:[:,] ?| saying(?: that)? | that(?: says)? )(.+)$"#, 1, 2, 3),
            (#"^(?:send|write) (?:an? )?message (?:on|in|via|with) \#(names)(?: to (.+?))?(?:[:,] ?| saying(?: that)? | that(?: says)? )(.+)$"#, 1, 2, 3),
            (#"^\#(names) ([^:,]{1,40}?)(?:[:,] ?| saying(?: that)? | that )(.+)$"#, 1, 2, 3),
            (#"^tell ([a-z][^:,]{0,30}?) (?:on|in|via) \#(names)(?:[:,] ?| that | )(.+)$"#, 2, 1, 3),
        ]
        for (pattern, appPart, whoPart, whatPart) in patterns {
            guard let found = text.first(pattern), let what = found.parts[whatPart]?.trimmingCharacters(in: CharacterSet(charactersIn: " \"")), !what.isEmpty else { continue }
            let who = whoPart.flatMap { found.parts[$0] }?.tidy
            return .message(app(appPart.flatMap { found.parts[$0] }), to: who?.isEmpty == true ? nil : who, what.sentence)
        }
        if let found = text.first(#"^(?:send|write|make) (?:an? )?(?:new )?\#(names)(?: message)?(?: to (.+))?$"#), found.parts[1] != nil { return .missing("What should it say?", whole: cleaned(said) + ": ") }
        // "Send Mum a WhatsApp message saying hi".
        if let found = text.first(#"^(?:send|write) (?!an? |the |to )([^:,]{1,40}?) (?:an? )(?:new )?\#(names)(?: message)?(?:[:,] ?| saying(?: that)? | that(?: says)? )(.+)$"#), let who = found.parts[1]?.tidy, let what = found.parts[3]?.tidy, !what.isEmpty {
            return .message(app(found.parts[2]), to: who, what.sentence)
        }
        // "Send hi to Mum on WhatsApp".
        if named != nil, let found = text.first(#"^(?:send|write|say) (.+?) to (.+)$"#), let what = found.parts[1]?.tidy, let who = found.parts[2]?.tidy, !what.isEmpty, !who.isEmpty { return .message(app(nil), to: who, what.sentence) }
        // "Message Mum on WhatsApp hi": the app stands between the person and the words.
        if named == nil, let found = text.first(#"^(?:text|message) (\S+(?: \S+)?)\#(place) (?!saying |that )(.+)$"#), let who = found.parts[1], let what = found.parts[3]?.tidy, !isNobody(who) {
            named = found.parts[2]
            return .message(app(nil), to: who, what.sentence)
        }
        if let found = text.first(#"^(?:open|show(?: me)?|go to) (?:the |my )?(?:(whatsapp|telegram|messages) )?(?:chat|conversation) (?:with|of) (.+)$"#), found.parts[1] ?? named != nil, let who = found.parts[2]?.tidy { return .chat(app(found.parts[1]), who, call: false) }
        // "Text Mum hi", "send Mum hi on WhatsApp", "WhatsApp Mum hi".
        guard let found = text.first(named == nil ? #"^(text|message|whatsapp) (?:message )?(?:to )?(.+)$"# : #"^(text|message|send|write|tell) (?:to )?(.+)$"#), let verb = found.parts[1]?.lowercased(), let words = found.parts[2]?.tidy, !isNobody(words), said.last != "?" else { return nil }
        let cut = words.split(separator: " ", maxSplits: 1).map(String.init)
        // "WhatsApp web isn't working" tells something, "text Zoe I'm late" asks for something.
        let other: Order = verb == "whatsapp" ? .ask(said) : cut.count == 2 ? .message(app(nil), to: cut[0], cut[1].sentence) : .missing("What should it say?", whole: text + (named.map { " on \($0)" } ?? "") + ": ")
        return .words(app(verb), words, or: other)
    }

    /// "On WhatsApp", "no, I want it to go from WhatsApp": an app, and nothing new to say.
    static func elsewhere(_ said: String) -> Messenger? {
        let text = cleaned(opening(said))
        guard case .ask = read(said), said.last != "?", text.split(separator: " ").count <= 14, let found = text.first(#"(?:^|^.* )(?:on|in|via|through|from|using|use|with) (?:my |the )?(messages|imessage|whatsapp|telegram|mail|email)(?: app)?(?: instead)?[.! ]*$"#) else { return nil }
        return switch found.parts[1]?.lowercased() { case "whatsapp": .whatsApp; case "telegram": .telegram; case "mail", "email": .mail; default: .messages }
    }

    /// Words that are no person: "text me the address", "WhatsApp is down".
    private static func isNobody(_ words: String) -> Bool {
        words.first(#"^(me|us|it|this|that|them|him|her|you|i|an?|the|my|your|is|are|was|has|have|does|did|isn't|not|for|in|on|from|size|messages?|messaging|editor|colou?rs?)\b"#) != nil
    }

    private static func readCall(_ text: String) -> Order? {
        // No app may start a call in WhatsApp, only open the chat.
        if let found = cleaned(text).first(#"^(?:(?:video|voice) )?(?:call|ring) (.{1,40}?) (?:on|in|via|using|through|over|with) (?:my )?(whatsapp|telegram)(?: app)?$"#), let who = found.parts[1]?.tidy, let app = found.parts[2]?.lowercased() { return .chat(app == "whatsapp" ? .whatsApp : .telegram, who, call: true) }
        guard let found = text.first(#"^(?:call|ring|phone|dial|facetime) (?:up )?(.+)$"#), let who = found.parts[1]?.tidy, who.count <= 40, who.first(#"^(it|this|that|me|back|a|an|off|for)\b"#) == nil else { return nil }
        return .call(who.sentence)
    }

    private static func readMap(_ text: String) -> Order? {
        for pattern in [#"^(?:navigate|take me|directions|drive|drive me|get me|show me the way|how do i get) to (.+)$"#, #"^(?:get|show|give me) directions to (.+)$"#, #"^(?:find|show me|show) (.+ (?:near me|nearby|near here))$"#] {
            // "Take me to WhatsApp" is no journey.
            if let place = text.first(pattern)?.parts[1]?.tidy, !place.isEmpty { return PhoneApp.named(cleaned(place)).map { .open($0) } ?? .map(place.sentence) }
        }
        return nil
    }

    private static func readShortcut(_ text: String) -> Order? {
        for pattern in [#"^(?:run|start|use) (?:the |my )?shortcut (?:called |named )?(.+)$"#, #"^(?:run|start|use) (?:the |my )?(.+) shortcut$"#] {
            if let name = text.first(pattern)?.parts[1]?.trimmingCharacters(in: CharacterSet(charactersIn: " \".")), !name.isEmpty { return .shortcut(name) }
        }
        return nil
    }

    private static func readOpen(_ text: String) -> Order? {
        guard let name = cleaned(text).first(#"^(?:i want to |i'd like to |i need to |let's |let me )?(?:open|launch|start|go to|show(?: me)?)(?: up)? (?:the |my )?(.+?)(?: app)?(?: (?:for me|right now|now|on (?:my |the |this )?(?:i ?)?phone))*$"#)?.parts[1]?.tidy else { return nil }
        return PhoneApp.named(name).map { .open($0) }
    }

    private static func readSite(_ text: String) -> Order? {
        // Its other sentences are about a Mac.
        if let found = text.first(#"^(?:search|look up|google) (?:for )?(.+)$"#), let words = found.parts[1]?.tidy, text.first(#"\b(on|in) youtube$|^search youtube"#) == nil, case .site(let site)? = Quick.read("google \(words)") { return .site(site) }
        if case .site(let site)? = Quick.read(text) { return .site(site) }
        return nil
    }
}

/// An app that lets others open it. Only these can be opened: the iPhone doesn't show which apps you have.
public struct PhoneApp: Equatable, Sendable {
    public let name: String, link: String
    static let all: [PhoneApp] = [
        ("WhatsApp", "whatsapp://"), ("Messages", "sms:"), ("Mail", "message://"), ("Calendar", "calshow://"), ("Reminders", "x-apple-reminderkit://"), ("Notes", "mobilenotes://"), ("Maps", "maps://"), ("Music", "music://"), ("Photos", "photos-redirect://"),
        ("Podcasts", "podcasts://"), ("App Store", "itms-apps://"), ("Shortcuts", "shortcuts://"), ("Files", "shareddocuments://"), ("Find My", "findmy://"), ("Phone", "mobilephone://"), ("FaceTime", "facetime://"), ("Clock", "clock-alarm://"), ("Books", "ibooks://"), ("Weather", "weather://"),
        ("Spotify", "spotify://"), ("Instagram", "instagram://"), ("YouTube", "youtube://"), ("Telegram", "tg://"), ("Google Maps", "comgooglemaps://"), ("Gmail", "googlegmail://"), ("Chrome", "googlechrome://"), ("X", "twitter://"), ("LinkedIn", "linkedin://"), ("Reddit", "reddit://"),
        ("Netflix", "nflx://"), ("Slack", "slack://"), ("Discord", "discord://"), ("Uber", "uber://"), ("Claude", "claude://"), ("ChatGPT", "chatgpt://"), ("Notion", "notion://"), ("Google Pay", "gpay://"), ("Zomato", "zomato://"), ("Swiggy", "swiggy://"), ("Amazon", "com.amazon.mobile.shopping://"),
    ].map { PhoneApp(name: $0.0, link: $0.1) }

    static func named(_ said: String) -> PhoneApp? {
        func plain(_ text: String) -> String { text.lowercased().filter { $0.isLetter || $0.isNumber } }
        let other = ["twitter": "x", "imessage": "messages", "email": "mail", "appstore": "appstore", "calender": "calendar"][plain(said)]
        return all.first { plain($0.name) == other ?? plain(said) }
    }
}

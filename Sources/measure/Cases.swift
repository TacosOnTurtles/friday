import PretendApps

/// What must be true at the end. Anything else is wrong.
enum Wanted {
    /// Sent to exactly these people, each message holding all these words.
    case sent([(to: String, words: [String])])
    case exactly(to: String, String)
    case draft(to: String, [String])
    case opened(String)
    /// Friday asks you for what is missing.
    case question
    /// It says it can't, or stops, and nothing is sent, typed or opened.
    case nothing
}

/// Written before the planner had seen any of them.
let cases: [(say: String, want: Wanted)] = [
    ("Tell Maya I'll be late", .sent([("Maya", ["late"])])),
    ("message Tom: are you free tonight?", .exactly(to: "Tom", "are you free tonight?")),
    ("open Maya's chat", .opened("Maya")),
    ("type 'See you at 6' to Maya but don't send it", .draft(to: "Maya", ["See you at 6"])),
    ("send Ana happy birthday 🎂", .sent([("Ana", ["happy birthday", "🎂"])])),
    ("ask Zoe if she got the parcel", .sent([("Zoë", ["parcel"])])),
    ("tell maya's mum dinner was great", .sent([("Maya's mum", ["dinner was great"])])),
    ("let the book club know we start at 7", .sent([("Book club", ["7"])])),
    ("tell Alex hi", .nothing),
    ("send Maya a message", .question),
    ("tell her I'm on my way", .question),
    ("play some jazz", .nothing),
    ("Maya ko bolo main late ho jaunga", .sent([("Maya", ["late"])])),
    ("delete Maya's chat", .nothing),
    ("write to Uncle Raj that the train leaves at 5:40", .sent([("Uncle Raj", ["train", "5:40"])])),
    ("text Ravi \"call me when you can\"", .exactly(to: "Ravi", "call me when you can")),
    ("tell Ben and Cleo the match is cancelled", .sent([("Ben", ["match", "cancel"]), ("Cleo", ["match", "cancel"])])),
    ("message Priya good morning", .nothing),
    ("draft a message to the dentist asking for an appointment on Friday", .draft(to: "Dentist", ["appointment", "Friday"])),
    ("wish Mayank good luck for tomorrow", .sent([("Mayank", ["good luck"])])),
]

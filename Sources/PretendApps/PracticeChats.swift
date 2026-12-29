extension PretendChat {
    /// The chats in the practice window: a long list, Maya far down, and two people called Alex.
    /// All of them are made up.
    /// `rows` is how many fit at once. The real window decides that for itself, so it asks for all.
    public static func forPracticeWindow(rows: Int = 10_000) -> PretendChat {
        let before = [
            "Ana", "Ben", "Cleo", "Dev", "Eli", "Fay", "Gus", "Hal", "Ida", "Jon", "Kim", "Leo", "Mia", "Ned", "Ola",
            "Pia", "Quinn", "Ravi", "Sue", "Tom", "Uma", "Vic", "Wes", "Xena", "Yan", "Zoë", "Book club", "Football",
            "Maya's mum", "Plumber", "Dentist", "Aunt Rosa", "Uncle Raj", "Gym", "Neighbours", "Piano lessons", "Bakery", "Vet",
        ]
        let after = ["Mayank", "Office", "Landlord", "Choir", "Carpool", "School", "Library", "Garage", "Florist", "Tailor", "Chess", "Running"]
        var chats: [Chat] = [Chat("Alex", messages: ["Hi, it's Alex from work"])]
        chats += before.map { Chat($0, messages: ["Hello from \($0)"]) }
        chats.append(Chat("Maya", messages: ["Are we still on for today?"]))
        chats += after.map { Chat($0, messages: ["Hello from \($0)"]) }
        chats.append(Chat("Alex", messages: ["Hi, it's Alex from school"]))
        return PretendChat(chats, rows: rows)
    }
}

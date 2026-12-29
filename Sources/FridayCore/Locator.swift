/// Brings a row into view when it may be off the screen, and makes sure it is the only one.
///
/// It searches first, because that covers the whole list quickly. If there is no
/// search box, or search doesn't find it, it scrolls through the list from top to bottom.
public struct Locator: Sendable {
    public enum Outcome: Equatable, Sendable {
        /// It is on the screen now, and nothing else has its name.
        case inView
        case notThere(String)
        case stopped(String)
    }

    public var limit: Duration
    public var pause: Duration
    /// Stop after this many windowfuls, in case a list never ends.
    public var mostWindows = 100

    public init(limit: Duration = .seconds(5), pause: Duration = .milliseconds(200)) {
        self.limit = limit
        self.pause = pause
    }

    /// May leave words in the search box, because the row shows only while they are there.
    /// Call `clearSearch` once it has been pressed.
    public func bringIntoView(_ target: Target, in app: some TargetApp) async throws -> Outcome {
        do {
            if case .many(let why) = try await screen(app).find(target) { return .stopped(why) }
            if try await searchNarrowed(to: target, in: app) {
                let found = try await walk(target, in: app)
                if case .notThere = found {} else { return found }
            }
            try await emptySearch(in: app)
            return try await walk(target, in: app)
        } catch let gaveUp as GaveUp {
            return .stopped(gaveUp.why)
        }
    }

    /// Tidies up. If it can't, nothing is lost: the words are only in the search box.
    public func clearSearch(in app: some TargetApp) async throws {
        do { try await emptySearch(in: app) } catch is GaveUp {}
    }

    /// The names in the list that have this word in them, or every name if none has.
    /// `nil` if the list couldn't be read to its end.
    func names(with word: String, in app: some TargetApp) async throws -> [String]? {
        do {
            var found: [Item] = []
            if try await searchNarrowed(to: Target(.row, word), in: app) { found = try await everyRow(in: app) }
            try await emptySearch(in: app)
            if found.isEmpty { found = try await everyRow(in: app) }
            return found.map(\.name)
        } catch is GaveUp {
            try await clearSearch(in: app)
            return nil
        }
    }

    private func everyRow(in app: some TargetApp) async throws -> [Item] {
        var windows = 0
        func move(_ direction: ScrollDirection) async throws -> Bool {
            windows += 1
            guard windows <= mostWindows else { throw GaveUp(why: "the list is too long to check all of it") }
            return try await scrolled(direction, in: app)
        }
        while try await move(.up) {}
        windows = 0
        var seen: [Item] = []
        repeat {
            for row in rows(try await screen(app)) where !seen.contains(where: { $0.id == row.id }) { seen.append(row) }
        } while try await move(.down)
        return seen
    }

    private struct GaveUp: Error { let why: String }

    // MARK: Searching

    /// Types the name in the search box. True once every row left has something to do with it.
    private func searchNarrowed(to target: Target, in app: some TargetApp) async throws -> Bool {
        let wanted = folded(target.name)
        guard !wanted.isEmpty, let box = searchBox(try await screen(app)), let id = box.id else { return false }
        try await emptySearch(in: app)
        try await act("searching") { try await app.type(target.name, into: id) }

        var last: [Item]?
        return try await Patience(limit: limit, pause: pause).keepTrying(in: app) {
            let rows = try await screen(app).items.filter { $0.kind == target.kind }
            // The old list stays for a moment in a slow app, so the result must fit and hold still.
            let fits = rows.allSatisfy { folded($0.name).contains(wanted) }
            defer { last = rows }
            return fits && rows == last ? .settled(true) : .notYet(false)
        }
    }

    private func emptySearch(in app: some TargetApp) async throws {
        let before = try await screen(app)
        guard let box = searchBox(before), let id = box.id, box.value != "" else { return }
        try await act("clearing the search box") { try await app.clear(id) }
        // Wait for the full list to come back.
        try await Patience(limit: limit, pause: pause).keepTrying(in: app) {
            rows(try await screen(app)) == rows(before) ? .notYet(()) : .settled(())
        }
    }

    private func searchBox(_ screen: Screen) -> Item? {
        let boxes = screen.items.filter { $0.kind == .field && mightBe($0.name, "Search") }
        // One that can't be read can't be searched with, or proven empty after.
        return boxes.count == 1 && boxes[0].value != nil ? boxes[0] : nil
    }

    // MARK: Scrolling

    /// Goes through the whole list, so that a second match can't hide.
    private func walk(_ target: Target, in app: some TargetApp) async throws -> Outcome {
        var windows = 0
        func move(_ direction: ScrollDirection) async throws -> Bool {
            windows += 1
            guard windows <= mostWindows else { throw GaveUp(why: "the list is too long to check all of it") }
            return try await scrolled(direction, in: app)
        }
        while try await move(.up) {}

        windows = 0
        var seen: [Item] = []
        var why = ""
        repeat {
            let now = try await screen(app)
            switch now.find(target) {
            case .many(let two): return .stopped(two)
            case .none(let reason): if reason.count > why.count { why = reason }
            case .one(let item): if item.id == nil { return .stopped("\(target) can't be pressed") }
            }
            for item in now.items where item.kind == target.kind && !seen.contains(where: { $0.id == item.id }) {
                seen.append(item)
            }
            let places = seen.indices.filter { sameName(seen[$0].name, target.name) }
            if places.count > 1 { return .stopped(describeMany(target, places: places)) }
        } while try await move(.down)

        guard seen.contains(where: { sameName($0.name, target.name) }) else {
            return .notThere("\(why); I looked through the whole list")
        }
        windows = 0
        while true {
            if case .one = try await screen(app).find(target) { return .inView }
            guard try await move(.up) else { throw GaveUp(why: "\(target) was there a moment ago, but now it's gone") }
        }
    }

    /// False if the list didn't move, which means it is at the end.
    private func scrolled(_ direction: ScrollDirection, in app: some TargetApp) async throws -> Bool {
        let before = rows(try await screen(app))
        try await act("scrolling") { try await app.scroll(direction) }
        return try await Patience(limit: pause * 2, pause: pause).keepTrying(in: app) {
            rows(try await screen(app)) == before ? .notYet(false) : .settled(true)
        }
    }

    private func rows(_ screen: Screen) -> [Item] { screen.items.filter { $0.kind == .row } }

    // MARK: Looking and acting

    private func screen(_ app: some TargetApp) async throws -> Screen {
        let look: Look = try await Patience(limit: limit, pause: pause).keepTrying(in: app) {
            let look = try await app.carefulLook()
            if case .screen = look { return .settled(look) }
            return .notYet(look)
        }
        switch look {
        case .screen(let screen): return screen
        case .unreadable(let why): throw GaveUp(why: why)
        }
    }

    private func act(_ what: String, _ action: () async throws -> Void) async throws {
        do { try await action() } catch let stop as CancellationError { throw stop } catch {
            throw GaveUp(why: "\(what) went wrong: \(error)")
        }
    }
}

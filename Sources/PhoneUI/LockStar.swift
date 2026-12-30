#if os(iOS)
import ActivityKit
import Observation
import PhoneKit
import StarUI
import UIKit

/// Keeps the star on the Lock Screen while Friday listens for "Hey Friday" there. iOS shows it; Friday only says what changed.
@MainActor
public final class LockStar {
    private let phone: Phone
    /// iOS keeps the star itself; this is its name.
    private var one: String?
    private var shown: StarGlance?, turns = 0
    private var work: Task<Void, Never>?, beat: Task<Void, Never>?
    /// Without a sign of life for this long, it says that it can't hear you.
    private static let alive = 180.0

    public init(_ phone: Phone) {
        self.phone = phone
        // From an earlier run of the app: go on with it.
        let all = Activity<StarActivity>.activities.map(\.id)
        one = all.first
        for old in all.dropFirst() { Task { await Self.end(old) } }
        let center = NotificationCenter.default
        center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.update(again: true) } }
        center.addObserver(forName: UIApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.sayGoodbye() } }
        follow()
    }

    private func follow() {
        withObservationTracking { _ = phone.glance } onChange: { [weak self] in Task { @MainActor in self?.follow() } }
        update()
    }

    private func update(again: Bool = false) {
        if again { shown = nil }
        guard work == nil else { return }
        work = Task {
            while phone.glance != shown { let next = phone.glance; await show(next); shown = next }
            work = nil
        }
    }

    private nonisolated static func end(_ id: String) async { for one in Activity<StarActivity>.activities where one.id == id { await one.end(nil, dismissalPolicy: .immediate) } }
    /// False if it isn't there any more.
    @discardableResult private nonisolated static func update(_ id: String, _ content: ActivityContent<StarActivity.ContentState>) async -> Bool {
        for one in Activity<StarActivity>.activities where one.id == id && (one.activityState == .active || one.activityState == .stale) { await one.update(content); return true }
        return false
    }

    private func content(_ glance: StarGlance) -> ActivityContent<StarActivity.ContentState> {
        ActivityContent(state: .init(glance, turns: turns), staleDate: .now.addingTimeInterval(Self.alive), relevanceScore: 50)
    }

    private func show(_ glance: StarGlance?) async {
        guard let glance else {
            beat?.cancel(); beat = nil
            if let one { await Self.end(one) }
            return one = nil
        }
        turns += 1
        var isThere = false
        if let one { isThere = await Self.update(one, content(glance)) }
        if !isThere {
            // iOS lets an app begin this only while you look at it.
            guard UIApplication.shared.applicationState == .active, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
            one = try? Activity.request(attributes: StarActivity(), content: content(glance)).id
        }
        guard one != nil, beat == nil else { return }
        beat = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                guard !Task.isCancelled, let one, let shown else { continue }
                await Self.update(one, content(shown))
            }
        }
    }

    /// Swiped away: the star says so at once, and doesn't pretend to listen.
    private func sayGoodbye() {
        guard let id = one else { return }
        turns += 1
        let last = ActivityContent(state: StarActivity.ContentState(.deaf, turns: turns), staleDate: nil)
        let told = DispatchSemaphore(value: 0)
        Task.detached {
            await Self.update(id, last)
            told.signal()
        }
        _ = told.wait(timeout: .now() + 1)
    }
}
#endif

import Contacts
import EventKit
import PhoneKit
import SwiftUI
import UserNotifications
#if os(iOS)
import UIKit
#endif
#if canImport(AlarmKit)
import AlarmKit
#endif

/// The iPhone's reminders, calendar, alarms and contacts. Each permission is asked for when you first need it, not before.
@MainActor
public final class Hands: PhoneHands {
    private let events = EKEventStore()
    private let opens: (URL) async -> Bool

    public init(open: @escaping (URL) async -> Bool) { opens = open }

    public func open(_ url: URL) async -> Bool { await opens(url) }
    #if os(iOS)
    public var isInFront: Bool { UIApplication.shared.applicationState != .background }
    public var isLocked: Bool { !UIApplication.shared.isProtectedDataAvailable }
    #else
    public var isInFront: Bool { true }
    public var isLocked: Bool { false }
    #endif

    // MARK: One tap from another app

    #if os(iOS)
    private static let note = "go-on"

    public func offer(_ words: String) async -> Bool {
        let center = UNUserNotificationCenter.current()
        guard await center.notificationSettings().authorizationStatus == .authorized else { return false }
        let content = UNMutableNotificationContent()
        content.title = words
        do { try await center.add(UNNotificationRequest(identifier: Self.note, content: content, trigger: nil)); return true } catch { return false }
    }
    public func takeBackOffer() { UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [Self.note]) }
    public func mayOffer() async { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) }
    #else
    public func offer(_ words: String) async -> Bool { false }
    public func takeBackOffer() {}
    public func mayOffer() async {}
    #endif

    // MARK: Reminders and calendar

    public func remind(_ what: String, at date: Date?) async throws -> Did {
        guard (try? await events.requestFullAccessToReminders()) == true else { throw PhoneTrouble(refused("Reminders")) }
        guard let list = events.defaultCalendarForNewReminders() else { throw PhoneTrouble("There is no list in Reminders to put it in") }
        let new = EKReminder(eventStore: events)
        (new.title, new.calendar) = (what, list)
        if let date {
            new.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            new.addAlarm(EKAlarm(absoluteDate: date))
        }
        try events.save(new, commit: true)
        // It is there only if it can be found again.
        let id = new.calendarItemIdentifier
        guard events.calendarItem(withIdentifier: id) != nil else { throw PhoneTrouble("Reminders didn't keep it") }
        return Did(date.map { "I'll remind you \(Said.when($0)): \(what)" } ?? "It's on your list: \(what)") { [events] in
            if let old = events.calendarItem(withIdentifier: id) as? EKReminder { try? events.remove(old, commit: true) }
        }
    }

    public func event(_ title: String, at date: Date, minutes: Int) async throws -> Did {
        guard (try? await events.requestFullAccessToEvents()) == true else { throw PhoneTrouble(refused("Calendars")) }
        guard let calendar = events.defaultCalendarForNewEvents else { throw PhoneTrouble("There is no calendar to put it in") }
        let new = EKEvent(eventStore: events)
        (new.title, new.startDate, new.endDate, new.calendar) = (title, date, date.addingTimeInterval(Double(minutes) * 60), calendar)
        let clash = events.events(matching: events.predicateForEvents(withStart: new.startDate, end: new.endDate, calendars: nil)).first { !$0.isAllDay }
        try events.save(new, span: .thisEvent, commit: true)
        guard let id = new.eventIdentifier, events.event(withIdentifier: id) != nil else { throw PhoneTrouble("The calendar didn't keep it") }
        let words = "\(title) is in your calendar \(Said.when(date))" + (clash.map { ". \($0.title ?? "Something else") is at the same time" } ?? "")
        return Did(words) { [events] in if let old = events.event(withIdentifier: id) { try? events.remove(old, span: .thisEvent, commit: true) } }
    }

    public func agenda(_ day: Order.Day) async throws -> String {
        guard (try? await events.requestFullAccessToEvents()) == true else { throw PhoneTrouble(refused("Calendars")) }
        let calendar = Calendar.current, today = calendar.startOfDay(for: .now)
        let start = day == .tomorrow ? calendar.date(byAdding: .day, value: 1, to: today)! : .now
        let end = calendar.date(byAdding: .day, value: day == .week ? 7 : day == .tomorrow ? 2 : 1, to: today)!
        let found = events.events(matching: events.predicateForEvents(withStart: start, end: end, calendars: nil)).sorted { $0.startDate < $1.startDate }
        return Said.agenda(found.map { ($0.title ?? "Something", $0.startDate, $0.isAllDay) }, day)
    }

    // MARK: Timers and alarms

    public func timer(_ seconds: Int) async throws -> Did { try await ring("Timer: \(Said.length(seconds))", at: .now.addingTimeInterval(Double(seconds)), "The timer rings in \(Said.length(seconds))", image: "timer") }
    public func alarm(_ date: Date) async throws -> Did { try await ring("Alarm", at: date, "The alarm rings \(Said.when(date))", image: "alarm") }

    #if canImport(AlarmKit)
    /// Rings like the Clock app, also when the phone is silent.
    private func ring(_ title: String, at date: Date, _ words: String, image: String) async throws -> Did {
        guard #available(iOS 26, *) else { throw PhoneTrouble("Timers and alarms need iOS 26. I can set a reminder instead") }
        let manager = AlarmManager.shared
        guard (try? await manager.requestAuthorization()) == .authorized else { throw PhoneTrouble(refused("Alarms")) }
        let alert = AlarmPresentation.Alert(title: "\(title)", stopButton: AlarmButton(text: "Stop", textColor: .white, systemImageName: "stop.fill"))
        let look = AlarmAttributes<Nothing>(presentation: AlarmPresentation(alert: alert), tintColor: Color(red: 0.55, green: 0.8, blue: 1))
        let id = UUID()
        do { _ = try await manager.schedule(id: id, configuration: .alarm(schedule: .fixed(date), attributes: look)) } catch { throw PhoneTrouble("The iPhone didn't take the alarm") }
        guard try manager.alarms.contains(where: { $0.id == id }) else { throw PhoneTrouble("The iPhone didn't keep the alarm") }
        return Did(words) { try? AlarmManager.shared.cancel(id: id) }
    }
    @available(iOS 26, *)
    private struct Nothing: AlarmMetadata {}
    #else
    private func ring(_ title: String, at date: Date, _ words: String, image: String) async throws -> Did { throw PhoneTrouble("Timers and alarms only work on the iPhone") }
    #endif

    // MARK: People

    public func number(of who: String) async -> (name: String, number: String)? {
        let store = CNContactStore()
        guard (try? await store.requestAccess(for: .contacts)) == true else { return nil }
        let keys = [CNContactPhoneNumbersKey, CNContactGivenNameKey, CNContactFamilyNameKey, CNContactNicknameKey].map { $0 as CNKeyDescriptor } + [CNContactFormatter.descriptorForRequiredKeys(for: .fullName)]
        guard let found = try? store.unifiedContacts(matching: CNContact.predicateForContacts(matchingName: who), keysToFetch: keys) else { return nil }
        let people = found.compactMap { one -> (name: String, exact: Bool, number: String)? in
            let numbers = one.phoneNumbers
            let mobile = numbers.first { [CNLabelPhoneNumberMobile, CNLabelPhoneNumberiPhone].contains($0.label) } ?? (numbers.count == 1 ? numbers.first : nil)
            guard let number = mobile?.value.stringValue else { return nil }
            let full = CNContactFormatter.string(from: one, style: .fullName) ?? who, wanted = who.lowercased()
            return (full, [full, one.givenName, one.nickname].contains { $0.lowercased() == wanted }, number)
        }
        // Two people called Sam: then you choose, not Friday.
        let exact = people.filter(\.exact), best = exact.isEmpty ? people : exact
        return best.count == 1 ? (best[0].name, best[0].number) : nil
    }

    private func refused(_ what: String) -> String { "I'm not allowed to use \(what) yet. You can turn it on in the Settings app, under Friday" }
}

/// Times and lists the way people say them.
enum Said {
    static func when(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        let time = date.formatted(date: .omitted, time: .shortened)
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
        switch days {
        case 0: return "today at \(time)"
        case 1: return "tomorrow at \(time)"
        case 2..<7: return "on \(date.formatted(.dateTime.weekday(.wide))) at \(time)"
        default: return "on \(date.formatted(.dateTime.day().month(.wide))) at \(time)"
        }
    }

    static func length(_ seconds: Int) -> String {
        [(seconds / 3600, "hour"), (seconds % 3600 / 60, "minute"), (seconds % 60, "second")].filter { $0.0 > 0 }.map { "\($0.0) \($0.1)\($0.0 == 1 ? "" : "s")" }.joined(separator: " and ")
    }

    static func agenda(_ all: [(title: String, date: Date, isAllDay: Bool)], _ day: Order.Day) -> String {
        let name = switch day { case .today: "today"; case .tomorrow: "tomorrow"; case .week: "this week" }
        guard !all.isEmpty else { return day == .today ? "Nothing more in your calendar today." : "Nothing in your calendar \(name)." }
        let parts = all.prefix(6).map { one in
            let time = one.isAllDay ? "all day" : "at \(one.date.formatted(date: .omitted, time: .shortened))"
            return "\(one.title) \(day == .week ? "on \(one.date.formatted(.dateTime.weekday(.wide))) " : "")\(time)"
        }
        let list = parts.count == 1 ? parts[0] : parts.dropLast().joined(separator: ", ") + " and " + parts.last!
        return "\(name.prefix(1).uppercased() + name.dropFirst()): \(list)" + (all.count > 6 ? ", and \(all.count - 6) more." : ".")
    }
}

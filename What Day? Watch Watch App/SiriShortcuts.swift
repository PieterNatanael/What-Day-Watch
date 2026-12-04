//
//  SiriShortcuts.swift
//  What Day? Watch Watch App
//
//  Siri and Shortcuts actions (watchOS 10 or later): find the weekday of a date,
//  the date a number of days from today, and the countdown to a saved date.
//

import AppIntents
import Foundation

// Spoken dates, e.g. "Friday, 25 December 2026" in the user's language
@available(watchOS 10.0, *)
private enum SpokenDate {
    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = DateHelper.calendar
        formatter.dateStyle = .full
        formatter.timeStyle = .none
        return formatter
    }()

    static func full(_ date: Date?) -> String {
        guard let date = date else { return "" }
        return formatter.string(from: date)
    }

    // "today", "tomorrow", "in 21 days", "3 years ago", for use mid-sentence
    static func distance(_ date: Date?) -> String {
        let text = DateHelper.distanceFromToday(date)
        return ["Today", "Tomorrow", "Yesterday"].contains(text) ? text.lowercased() : text
    }
}

// MARK: - What day is a date?

@available(watchOS 10.0, *)
struct WhatDayIsIntent: AppIntent {
    static var title: LocalizedStringResource = "What Day Is It On"
    static var description = IntentDescription("Tells you the day of the week for any date.")

    @Parameter(title: "Date", kind: .date, requestValueDialog: "Which date?")
    var date: Date

    static var parameterSummary: some ParameterSummary {
        Summary("What day is \(\.$date)")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<String> {
        let day = DayMonthYear(date).date ?? date
        let answer = "\(SpokenDate.full(day)). That's \(SpokenDate.distance(day))."
        return .result(value: SpokenDate.full(day), dialog: "\(answer)")
    }
}

// MARK: - What date is it in a number of days?

@available(watchOS 10.0, *)
struct DateInDaysIntent: AppIntent {
    static var title: LocalizedStringResource = "Date In a Number of Days"
    static var description = IntentDescription("Tells you the date a number of days from today. Use a negative number to count back.")

    @Parameter(title: "Days", requestValueDialog: "How many days from today?")
    var days: Int

    static var parameterSummary: some ParameterSummary {
        Summary("Date in \(\.$days) days")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<String> {
        let today = DateHelper.calendar.startOfDay(for: Date())
        let target = DateHelper.calendar.date(byAdding: .day, value: days, to: today) ?? today
        let full = SpokenDate.full(target)
        let count = DateHelper.dayCount(days)
        let answer: String
        switch days {
        case 0: answer = "Today is \(full)."
        case 1...: answer = "In \(count) it will be \(full)."
        default: answer = "\(count.prefix(1).uppercased() + count.dropFirst()) ago it was \(full)."
        }
        return .result(value: full, dialog: "\(answer)")
    }
}

// MARK: - Countdown to a saved date

@available(watchOS 10.0, *)
struct SavedDateEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Saved Date"
    static var defaultQuery = SavedDateQuery()

    var id: UUID
    var name: String
    var date: DayMonthYear

    init(_ item: SavedDate) {
        id = item.id
        name = item.name
        date = item.date
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(SpokenDate.full(date.date))")
    }
}

@available(watchOS 10.0, *)
struct SavedDateQuery: EntityQuery {
    private var all: [SavedDateEntity] {
        SavedDatesStore.sorted(SharedStore.savedDates).map(SavedDateEntity.init)
    }

    func entities(for identifiers: [UUID]) async throws -> [SavedDateEntity] {
        all.filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [SavedDateEntity] {
        all
    }
}

@available(watchOS 10.0, *)
struct CountdownIntent: AppIntent {
    static var title: LocalizedStringResource = "Countdown to a Saved Date"
    static var description = IntentDescription("Tells you how many days are left until a saved date. Without a date, it uses the next one coming up.")

    @Parameter(title: "Saved Date")
    var savedDate: SavedDateEntity?

    static var parameterSummary: some ParameterSummary {
        Summary("Countdown to \(\.$savedDate)")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let chosen = savedDate.map { SavedDate(id: $0.id, name: $0.name, date: $0.date) }
            ?? SavedDatesStore.next(SharedStore.savedDates)
        guard let item = chosen, let date = item.date.date else {
            return .result(dialog: "You have no saved dates coming up. Open What Day? and tap the bookmark to save one.")
        }
        let full = SpokenDate.full(date)
        let days = DateHelper.days(from: Date(), to: date)
        let answer: String
        switch days {
        case 0: answer = "\(item.name) is today, \(full)."
        case 1...: answer = "\(item.name) is \(SpokenDate.distance(date)), on \(full)."
        default: answer = "\(item.name) was \(SpokenDate.distance(date)), on \(full)."
        }
        return .result(dialog: "\(answer)")
    }
}

// MARK: - Siri phrases

@available(watchOS 10.0, *)
struct WhatDayShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: CountdownIntent(), phrases: [
            "Countdown in \(.applicationName)",
            "How long until \(\.$savedDate) in \(.applicationName)",
            "Next saved date in \(.applicationName)",
        ], shortTitle: "Countdown", systemImageName: "bookmark.fill")

        AppShortcut(intent: WhatDayIsIntent(), phrases: [
            "Find a day in \(.applicationName)",
            "What day is a date in \(.applicationName)",
        ], shortTitle: "Find a Day", systemImageName: "calendar")

        AppShortcut(intent: DateInDaysIntent(), phrases: [
            "Count days ahead in \(.applicationName)",
            "Date in a number of days in \(.applicationName)",
        ], shortTitle: "Date in Days", systemImageName: "plusminus")
    }
}

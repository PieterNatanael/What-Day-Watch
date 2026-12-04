//
//  SharedModel.swift
//  What Day? Watch
//
//  Dates, themes and saved dates, shared by the app and its complication.
//

import SwiftUI

// MARK: - Look settings

// Color themes the user can pick in Settings
enum AppTheme: String, CaseIterable, Identifiable {
    case blue, sunset, forest, lavender, graphite

    var id: String { rawValue }

    var name: String {
        switch self {
        case .blue: return "Blue"
        case .sunset: return "Sunset"
        case .forest: return "Forest"
        case .lavender: return "Lavender"
        case .graphite: return "Graphite"
        }
    }

    var color: Color {
        switch self {
        case .blue: return .blue
        case .sunset: return .orange
        case .forest: return .green
        case .lavender: return .purple
        case .graphite: return .gray
        }
    }

    // Color for result text: graphite is too dark on black, so it uses white
    var textColor: Color { self == .graphite ? .white : color }
}

// Keys for values saved on the watch
enum SettingsKey {
    static let theme = "theme"
    static let monthFirst = "monthFirst"
    static let savedDates = "savedDates"
}

// Settings and saved dates live in an App Group, so the complication can read them too
enum SharedStore {
    static let appGroup = "group.PieterNatanael.What-Day--Watch"
    static let defaults = UserDefaults(suiteName: appGroup) ?? .standard

    // Earlier versions saved to the app's own defaults: copy those over once
    static func migrateIfNeeded() {
        let movedKey = "movedToAppGroup"
        guard defaults !== UserDefaults.standard, !defaults.bool(forKey: movedKey) else { return }
        for key in [SettingsKey.theme, SettingsKey.monthFirst, SettingsKey.savedDates] {
            if defaults.object(forKey: key) == nil, let value = UserDefaults.standard.object(forKey: key) {
                defaults.set(value, forKey: key)
            }
        }
        defaults.set(true, forKey: movedKey)
    }

    static var theme: AppTheme {
        AppTheme(rawValue: defaults.string(forKey: SettingsKey.theme) ?? "") ?? .blue
    }

    static var monthFirst: Bool { defaults.bool(forKey: SettingsKey.monthFirst) }

    static var savedDates: [SavedDate] {
        SavedDatesStore.decode(defaults.string(forKey: SettingsKey.savedDates) ?? "")
    }
}

// MARK: - Dates

// A calendar day chosen on the wheels, always in the Gregorian calendar
struct DayMonthYear: Codable, Equatable {
    var year: Int
    var month: Int
    var day: Int

    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    init(_ date: Date) {
        let parts = DateHelper.calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: parts.year ?? 2000, month: parts.month ?? 1, day: parts.day ?? 1)
    }

    static var today: DayMonthYear { DayMonthYear(Date()) }

    // Links like whatday://date/2026-12-16, used by the complication
    init?(url: URL) {
        guard url.scheme == "whatday", url.host == "date" else { return nil }
        let parts = url.lastPathComponent.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]) else { return nil }
        self.init(year: parts[0], month: parts[1], day: max(1, parts[2]))
        clampDay()
    }

    var url: URL? {
        URL(string: String(format: "whatday://date/%04d-%02d-%02d", year, month, day))
    }

    var date: Date? {
        DateHelper.calendar.date(from: DateComponents(year: year, month: month, day: day))
    }

    // Keeps the day valid after the month or year changes (e.g. 31 → 28 in February),
    // so an impossible date like 31 Feb never rolls over into March.
    mutating func clampDay() {
        day = min(day, DateHelper.daysInMonth(year: year, month: month))
    }
}

enum DateHelper {
    // Always use the Gregorian calendar: the wheels show Gregorian years (1800–2300),
    // so a watch set to e.g. the Buddhist or Japanese calendar must not change the answer.
    static let calendar = Calendar(identifier: .gregorian)

    private static func makeFormatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.dateFormat = format
        return formatter
    }
    private static let dayFirstLong = makeFormatter("dd-MM-yyyy EEEE")
    private static let monthFirstLong = makeFormatter("MM-dd-yyyy EEEE")
    private static let dayFirstShort = makeFormatter("EEE dd-MM-yyyy")
    private static let monthFirstShort = makeFormatter("EEE MM-dd-yyyy")

    private static func makeSpanFormatter(_ units: NSCalendar.Unit) -> DateComponentsFormatter {
        let formatter = DateComponentsFormatter()
        var calendar = DateHelper.calendar
        calendar.locale = Locale.current
        formatter.calendar = calendar
        formatter.allowedUnits = units
        formatter.unitsStyle = .full
        formatter.maximumUnitCount = 2
        return formatter
    }
    // e.g. "26 days" or "2 years, 3 months"
    private static let distanceFormatter = makeSpanFormatter([.year, .month, .day])
    // e.g. "2 weeks, 3 days" or "1 month, 1 week"
    private static let spanFormatter = makeSpanFormatter([.year, .month, .weekOfMonth, .day])

    static func daysInMonth(year: Int, month: Int) -> Int {
        if let date = calendar.date(from: DateComponents(year: year, month: month)),
           let range = calendar.range(of: .day, in: .month, for: date) {
            return range.count
        }
        return 30
    }

    // "04-12-2026 Friday" (or month first)
    static func long(_ date: Date?, monthFirst: Bool) -> String {
        guard let date = date else { return "Invalid date" }
        return (monthFirst ? monthFirstLong : dayFirstLong).string(from: date)
    }

    // "Fri 04-12-2026" (or month first)
    static func short(_ date: Date?, monthFirst: Bool) -> String {
        guard let date = date else { return "Invalid date" }
        return (monthFirst ? monthFirstShort : dayFirstShort).string(from: date)
    }

    // Whole days from one date to another (negative if the second is earlier)
    static func days(from start: Date, to end: Date) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: end)).day ?? 0
    }

    static func dayCount(_ days: Int) -> String {
        let count = abs(days)
        return count == 1 ? "1 day" : "\(count.formatted) days"
    }

    // "Today", "Tomorrow", "in 26 days", "3 years, 2 months ago"
    static func distanceFromToday(_ date: Date?, now: Date = Date()) -> String {
        guard let date = date else { return "" }
        let today = calendar.startOfDay(for: now)
        let days = self.days(from: today, to: date)
        switch days {
        case 0: return "Today"
        case 1: return "Tomorrow"
        case -1: return "Yesterday"
        default:
            let (start, end) = days > 0 ? (today, date) : (date, today)
            let distance = distanceFormatter.string(from: start, to: end) ?? dayCount(days)
            return days > 0 ? "in \(distance)" : "\(distance) ago"
        }
    }

    // A rounder way to say a span of 7 days or more, e.g. "1 month, 2 weeks"
    static func span(from start: Date, to end: Date) -> String? {
        let (from, to) = start <= end ? (start, end) : (end, start)
        guard days(from: from, to: to) >= 7 else { return nil }
        return spanFormatter.string(from: from, to: to)
    }
}

private extension Int {
    // 1234 → "1,234" in the user's number style
    var formatted: String {
        NumberFormatter.localizedString(from: NSNumber(value: self), number: .decimal)
    }
}

// Units for date maths
enum DateUnit: String, CaseIterable, Identifiable {
    case days, weeks, months, years

    var id: String { rawValue }
    var label: String { rawValue.capitalized }

    func add(_ amount: Int, to date: Date) -> Date? {
        switch self {
        case .days: return DateHelper.calendar.date(byAdding: .day, value: amount, to: date)
        case .weeks: return DateHelper.calendar.date(byAdding: .day, value: amount * 7, to: date)
        case .months: return DateHelper.calendar.date(byAdding: .month, value: amount, to: date)
        case .years: return DateHelper.calendar.date(byAdding: .year, value: amount, to: date)
        }
    }
}

// MARK: - Saved dates

struct SavedDate: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var date: DayMonthYear
}

enum SavedDatesStore {
    static func decode(_ json: String) -> [SavedDate] {
        guard let data = json.data(using: .utf8),
              let items = try? JSONDecoder().decode([SavedDate].self, from: data) else { return [] }
        return items
    }

    static func encode(_ items: [SavedDate]) -> String {
        guard let data = try? JSONEncoder().encode(items) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    // Upcoming dates first (soonest at the top), then past dates (most recent first)
    static func sorted(_ items: [SavedDate], now: Date = Date()) -> [SavedDate] {
        let today = DateHelper.calendar.startOfDay(for: now)
        let withDates = items.map { ($0, $0.date.date ?? today) }
        let upcoming = withDates.filter { $0.1 >= today }.sorted { $0.1 < $1.1 }
        let past = withDates.filter { $0.1 < today }.sorted { $0.1 > $1.1 }
        return (upcoming + past).map { $0.0 }
    }

    // The soonest date that is today or later, for the complication
    static func next(_ items: [SavedDate], now: Date = Date()) -> SavedDate? {
        let today = DateHelper.calendar.startOfDay(for: now)
        return sorted(items, now: now).first { ($0.date.date ?? today) >= today }
    }
}

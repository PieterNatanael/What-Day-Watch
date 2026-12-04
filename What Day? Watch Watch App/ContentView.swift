//
//  ContentView.swift
//  What Day? Watch Watch App
//
//  Created by Pieter Yoshua Natanael on 14/05/24.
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
    static func distanceFromToday(_ date: Date?) -> String {
        guard let date = date else { return "" }
        let today = calendar.startOfDay(for: Date())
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
    static func sorted(_ items: [SavedDate]) -> [SavedDate] {
        let today = DateHelper.calendar.startOfDay(for: Date())
        let withDates = items.map { ($0, $0.date.date ?? today) }
        let upcoming = withDates.filter { $0.1 >= today }.sorted { $0.1 < $1.1 }
        let past = withDates.filter { $0.1 < today }.sorted { $0.1 > $1.1 }
        return (upcoming + past).map { $0.0 }
    }
}

// MARK: - Date wheels

// Day, month and year pickers, in the order chosen in Settings
struct DateWheels: View {
    @Binding var value: DayMonthYear
    var monthFirst: Bool

    private var dayBinding: Binding<Int> {
        Binding(get: { value.day }, set: { value.day = $0 })
    }

    private var monthBinding: Binding<Int> {
        Binding(get: { value.month }, set: { value.month = $0; value.clampDay() })
    }

    private var yearBinding: Binding<Int> {
        Binding(get: { value.year }, set: { value.year = $0; value.clampDay() })
    }

    var body: some View {
        HStack {
            if monthFirst {
                monthPicker
                dayPicker
            } else {
                dayPicker
                monthPicker
            }
            yearPicker
        }
    }

    private var dayPicker: some View {
        Picker("Day", selection: dayBinding) {
            ForEach(1...DateHelper.daysInMonth(year: value.year, month: value.month), id: \.self) { day in
                Text(String(format: "%02d", day)).tag(day)
            }
        }
        .frame(width: 40)
        .clipped()
    }

    private var monthPicker: some View {
        Picker("Month", selection: monthBinding) {
            ForEach(1...12, id: \.self) { month in
                Text(String(format: "%02d", month)).tag(month)
            }
        }
        .frame(width: 50)
        .clipped()
    }

    private var yearPicker: some View {
        Picker("Year", selection: yearBinding) {
            ForEach(1800...2300, id: \.self) { year in
                Text(String(year))
                    .font(.footnote)
                    .tag(year)
            }
        }
        .frame(width: 60)
        .clipped()
    }
}

// MARK: - Main view

// The day finder, with links to date maths and saved dates in its header
struct ContentView: View {
    @AppStorage(SettingsKey.theme) private var themeRaw = AppTheme.blue.rawValue

    @State private var selected = DayMonthYear.today

    private var theme: AppTheme { AppTheme(rawValue: themeRaw) ?? .blue }

    var body: some View {
        NavigationView {
            DayFinderPage(selected: $selected)
                .modifier(InlineTitle(title: "What Day?"))
        }
        .accentColor(theme.color)
    }
}

// Shows a small title next to the clock, leaving the screen for the wheels.
// Inline titles need watchOS 8; on watchOS 7 the page has no title.
struct InlineTitle: ViewModifier {
    var title: String

    func body(content: Content) -> some View {
        if #available(watchOS 8.0, *) {
            content
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
        } else {
            content
        }
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}

// MARK: - Day finder

struct DayFinderPage: View {
    @Binding var selected: DayMonthYear

    @AppStorage(SettingsKey.theme) private var themeRaw = AppTheme.blue.rawValue
    @AppStorage(SettingsKey.monthFirst) private var monthFirst = false
    @State private var showSettings = false
    @State private var showMaths = false
    @State private var showSaved = false

    private var theme: AppTheme { AppTheme(rawValue: themeRaw) ?? .blue }
    private var isShowingToday: Bool { selected == .today }

    var body: some View {
        VStack(spacing: 4) {
            header
            DateWheels(value: $selected, monthFirst: monthFirst)
            Text(DateHelper.long(selected.date, monthFirst: monthFirst))
                .font(.headline)
                .foregroundColor(theme.textColor)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(DateHelper.distanceFromToday(selected.date))
                .font(.footnote)
                .foregroundColor(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal)
        .edgesIgnoringSafeArea(.bottom) // use the space under the result line so the wheels keep their height
        .sheet(isPresented: $showSettings) {
            SettingsView(onClose: { showSettings = false })
        }
    }

    // Date maths and saved dates on the left, Today and Settings on the right
    private var header: some View {
        HStack(spacing: 8) {
            NavigationLink(
                destination: DateMathsPage(start: $selected, onEditStart: { showMaths = false })
                    .modifier(InlineTitle(title: "Date maths")),
                isActive: $showMaths
            ) {
                headerIcon("plusminus.circle.fill")
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityLabel("Date maths")

            NavigationLink(
                destination: SavedDatesPage(dateForNewItem: selected, onOpen: { date in
                    selected = date
                    showSaved = false
                })
                .navigationTitle("Saved"),
                isActive: $showSaved
            ) {
                headerIcon("bookmark.circle.fill")
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityLabel("Saved dates")

            Spacer(minLength: 2)

            Button(action: { selected = .today }) {
                CapsuleLabel(text: "Today", color: theme.color, filled: true)
            }
            .buttonStyle(PlainButtonStyle())
            .opacity(isShowingToday ? 0.35 : 1)
            .disabled(isShowingToday)
            .accessibilityLabel("Go to today")

            Button(action: { showSettings = true }) {
                headerIcon("gearshape.fill")
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityLabel("Settings")
        }
    }

    private func headerIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 20))
            .foregroundColor(theme.color)
    }
}

// Small rounded label used for buttons in page headers
struct CapsuleLabel: View {
    var text: String
    var color: Color
    var filled: Bool

    var body: some View {
        Text(text)
            .font(.caption2.bold())
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .foregroundColor(filled ? .white : color)
            .background(Capsule().fill(filled ? color : Color.clear))
            .overlay(Capsule().stroke(color, lineWidth: filled ? 0 : 1))
            .lineLimit(1)
            .fixedSize()
    }
}

// MARK: - Date maths page

// Add or subtract days from a date, or count the days between two dates.
// The start date is the one chosen on the day finder page.
struct DateMathsPage: View {
    @Binding var start: DayMonthYear
    var onEditStart: () -> Void

    private enum Mode { case add, between }

    @AppStorage(SettingsKey.theme) private var themeRaw = AppTheme.blue.rawValue
    @AppStorage(SettingsKey.monthFirst) private var monthFirst = false

    @State private var mode = Mode.add
    @State private var amount = 30
    @State private var unit = DateUnit.days
    @State private var subtract = false
    @State private var end = DayMonthYear(Date().addingTimeInterval(7 * 24 * 60 * 60))

    private var theme: AppTheme { AppTheme(rawValue: themeRaw) ?? .blue }

    var body: some View {
        VStack(spacing: 4) {
            header
            Button(action: onEditStart) {
                Text("From \(DateHelper.short(start.date, monthFirst: monthFirst))")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityHint("Opens the day finder to change the start date")

            if mode == .add {
                addControls
            } else {
                DateWheels(value: $end, monthFirst: monthFirst)
            }

            Text(resultText)
                .font(.headline)
                .foregroundColor(theme.textColor)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(detailText)
                .font(.footnote)
                .foregroundColor(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(.horizontal)
        .edgesIgnoringSafeArea(.bottom)
    }

    private var header: some View {
        HStack(spacing: 4) {
            Button(action: { mode = .add }) {
                CapsuleLabel(text: "Add days", color: theme.color, filled: mode == .add)
            }
            .buttonStyle(PlainButtonStyle())
            Button(action: { mode = .between }) {
                CapsuleLabel(text: "Between", color: theme.color, filled: mode == .between)
            }
            .buttonStyle(PlainButtonStyle())
            Spacer(minLength: 0)
        }
    }

    private var addControls: some View {
        HStack {
            Button(action: { subtract.toggle() }) {
                Image(systemName: subtract ? "minus" : "plus")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(theme.color))
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityLabel(subtract ? "Subtracting, tap to add" : "Adding, tap to subtract")

            Picker("Amount", selection: $amount) {
                ForEach(0...999, id: \.self) { number in
                    Text("\(number)").tag(number)
                }
            }
            .frame(width: 50)
            .clipped()

            Picker("Unit", selection: $unit) {
                ForEach(DateUnit.allCases) { unit in
                    Text(unit.label)
                        .font(.footnote)
                        .tag(unit)
                }
            }
            .frame(width: 68)
            .clipped()
        }
    }

    private var addResult: Date? {
        guard let startDate = start.date else { return nil }
        return unit.add(subtract ? -amount : amount, to: startDate)
    }

    private var daysBetween: Int? {
        guard let startDate = start.date, let endDate = end.date else { return nil }
        return DateHelper.days(from: startDate, to: endDate)
    }

    private var resultText: String {
        switch mode {
        case .add:
            return DateHelper.long(addResult, monthFirst: monthFirst)
        case .between:
            guard let days = daysBetween else { return "Invalid date" }
            return DateHelper.dayCount(days)
        }
    }

    private var detailText: String {
        switch mode {
        case .add:
            return DateHelper.distanceFromToday(addResult)
        case .between:
            guard let startDate = start.date, let endDate = end.date else { return "" }
            return DateHelper.span(from: startDate, to: endDate) ?? ""
        }
    }
}

// MARK: - Saved dates page

// Dates the user saved, like a flight or a birthday, with a countdown to each
struct SavedDatesPage: View {
    var dateForNewItem: DayMonthYear
    var onOpen: (DayMonthYear) -> Void

    @AppStorage(SettingsKey.savedDates) private var savedJSON = ""
    @AppStorage(SettingsKey.theme) private var themeRaw = AppTheme.blue.rawValue
    @AppStorage(SettingsKey.monthFirst) private var monthFirst = false
    @State private var showAdd = false

    private var theme: AppTheme { AppTheme(rawValue: themeRaw) ?? .blue }
    private var items: [SavedDate] { SavedDatesStore.decode(savedJSON) }
    private var sortedItems: [SavedDate] { SavedDatesStore.sorted(items) }

    var body: some View {
        List {
            Button(action: { showAdd = true }) {
                HStack {
                    Image(systemName: "plus.circle.fill")
                        .foregroundColor(theme.color)
                    Text("Save a date")
                }
            }

            if items.isEmpty {
                Text("Save a flight, a birthday or a trip to see how many days are left.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .listRowBackground(Color.clear)
            }

            ForEach(sortedItems) { item in
                Button(action: { onOpen(item.date) }) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.name)
                            .font(.headline)
                            .lineLimit(1)
                        Text(DateHelper.short(item.date.date, monthFirst: monthFirst))
                            .font(.footnote)
                            .foregroundColor(.secondary)
                        Text(DateHelper.distanceFromToday(item.date.date))
                            .font(.footnote)
                            .foregroundColor(theme.textColor)
                    }
                }
            }
            .onDelete(perform: delete)
        }
        .sheet(isPresented: $showAdd) {
            AddSavedDateView(initialDate: dateForNewItem, onSave: { item in
                savedJSON = SavedDatesStore.encode(items + [item])
                showAdd = false
            })
        }
    }

    private func delete(at offsets: IndexSet) {
        let sorted = sortedItems
        let removedIDs = Set(offsets.map { sorted[$0].id })
        savedJSON = SavedDatesStore.encode(items.filter { !removedIDs.contains($0.id) })
    }
}

// Name a date and pick it on the wheels
struct AddSavedDateView: View {
    var onSave: (SavedDate) -> Void

    @AppStorage(SettingsKey.theme) private var themeRaw = AppTheme.blue.rawValue
    @AppStorage(SettingsKey.monthFirst) private var monthFirst = false
    @State private var name = ""
    @State private var date: DayMonthYear

    init(initialDate: DayMonthYear, onSave: @escaping (SavedDate) -> Void) {
        self.onSave = onSave
        _date = State(initialValue: initialDate)
    }

    private var theme: AppTheme { AppTheme(rawValue: themeRaw) ?? .blue }

    var body: some View {
        VStack(spacing: 4) {
            TextField("Name, e.g. Flight", text: $name)
            DateWheels(value: $date, monthFirst: monthFirst)
            Button(action: save) {
                Text("Save")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(theme.color))
            }
            .buttonStyle(PlainButtonStyle())
        }
        .edgesIgnoringSafeArea(.bottom) // gives the wheels room on small watches
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        onSave(SavedDate(name: trimmed.isEmpty ? "Saved date" : trimmed, date: date))
    }
}

// MARK: - Settings

// Lets the user change the look and read about the app
struct SettingsView: View {
    var onClose: () -> Void

    @AppStorage(SettingsKey.theme) private var themeRaw = AppTheme.blue.rawValue
    @AppStorage(SettingsKey.monthFirst) private var monthFirst = false

    private var theme: AppTheme { AppTheme(rawValue: themeRaw) ?? .blue }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "–"
        let build = info?["CFBundleVersion"] as? String ?? "–"
        return version == build ? version : "\(version) (\(build))"
    }

    var body: some View {
        List {
            Section(header: Text("Theme")) {
                ForEach(AppTheme.allCases) { option in
                    Button(action: { themeRaw = option.rawValue }) {
                        HStack {
                            Circle()
                                .fill(option.color)
                                .frame(width: 16, height: 16)
                            Text(option.name)
                            Spacer()
                            if option == theme {
                                Image(systemName: "checkmark")
                                    .foregroundColor(option.color)
                            }
                        }
                    }
                }
            }

            Section(header: Text("Date order")) {
                dateOrderRow(title: "Day first", example: "31-12-2026", isMonthFirst: false)
                dateOrderRow(title: "Month first", example: "12-31-2026", isMonthFirst: true)
            }

            Section(header: Text("How to use")) {
                Text("Turn the Digital Crown or swipe the day, month and year to choose a date. The app shows its day of the week, and how far it is from today.")
                    .font(.footnote)
                Text("Tap Today to jump back to today's date.")
                    .font(.footnote)
                Text("Tap ± for date maths: add days to the chosen date, or count the days between two dates.")
                    .font(.footnote)
                Text("Tap the bookmark to save dates like a flight or a birthday and see how many days are left. Tap a saved date to open it.")
                    .font(.footnote)
            }

            Section(header: Text("About")) {
                infoRow("Dates", "1800 – 2300")
                infoRow("Version", appVersion)
                infoRow("Privacy", "No data collected")
            }

            Button(action: onClose) {
                Text("Done")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .listRowBackground(Capsule().fill(theme.color))
        }
    }

    private func dateOrderRow(title: String, example: String, isMonthFirst: Bool) -> some View {
        Button(action: { monthFirst = isMonthFirst }) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                    Text(example)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                Spacer()
                if monthFirst == isMonthFirst {
                    Image(systemName: "checkmark")
                        .foregroundColor(theme.color)
                }
            }
        }
    }

    private func infoRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(.footnote)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .font(.footnote)
                .multilineTextAlignment(.trailing)
        }
    }
}

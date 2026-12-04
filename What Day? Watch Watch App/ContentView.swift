//
//  ContentView.swift
//  What Day? Watch Watch App
//
//  Created by Pieter Yoshua Natanael on 14/05/24.
//

import SwiftUI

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
    @AppStorage(SettingsKey.theme, store: SharedStore.defaults) private var themeRaw = AppTheme.blue.rawValue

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

    @AppStorage(SettingsKey.theme, store: SharedStore.defaults) private var themeRaw = AppTheme.blue.rawValue
    @AppStorage(SettingsKey.monthFirst, store: SharedStore.defaults) private var monthFirst = false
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
        // Tapping the complication opens the app on its date, back on this page
        .onOpenURL { url in
            guard let date = DayMonthYear(url: url) else { return }
            selected = date
            showSettings = false
            showMaths = false
            showSaved = false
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

    @AppStorage(SettingsKey.theme, store: SharedStore.defaults) private var themeRaw = AppTheme.blue.rawValue
    @AppStorage(SettingsKey.monthFirst, store: SharedStore.defaults) private var monthFirst = false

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

    @AppStorage(SettingsKey.savedDates, store: SharedStore.defaults) private var savedJSON = ""
    @AppStorage(SettingsKey.theme, store: SharedStore.defaults) private var themeRaw = AppTheme.blue.rawValue
    @AppStorage(SettingsKey.monthFirst, store: SharedStore.defaults) private var monthFirst = false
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

    @AppStorage(SettingsKey.theme, store: SharedStore.defaults) private var themeRaw = AppTheme.blue.rawValue
    @AppStorage(SettingsKey.monthFirst, store: SharedStore.defaults) private var monthFirst = false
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

    @AppStorage(SettingsKey.theme, store: SharedStore.defaults) private var themeRaw = AppTheme.blue.rawValue
    @AppStorage(SettingsKey.monthFirst, store: SharedStore.defaults) private var monthFirst = false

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
                Text("Ask Siri: \"Countdown in What Day? Watch\", \"Find a day in What Day? Watch\" or \"Count days ahead in What Day? Watch\". These are also in the Shortcuts app.")
                    .font(.footnote)
            }

            Section(header: Text("Watch face"), footer: Text("Needs watchOS 10 or later.")) {
                Text("Show the days left to your next saved date on your watch face. With nothing saved, it shows today's day.")
                    .font(.footnote)
                Text("1. Save a date with the bookmark button.")
                    .font(.footnote)
                Text("2. Touch and hold the watch face, then tap Edit.")
                    .font(.footnote)
                Text("3. Swipe to the complications, tap a spot and choose What Day? Watch.")
                    .font(.footnote)
                Text("Smart Stack: turn the Digital Crown up, tap Edit, tap + and choose What Day? Watch.")
                    .font(.footnote)
                Text("Tap it on your watch face to open the app on that date.")
                    .font(.footnote)
            }

            Section(header: Text("About"), footer: Text("Also at gogoodmood.com/apps")) {
                infoRow("Dates", "1800 – 2300")
                infoRow("Version", appVersion)
                infoRow("Privacy", "No data collected")
                linkRow("Privacy Policy", url: "https://gogoodmood.com/apps/en/what-day-watch/privacy/")
                linkRow("Terms of Use", url: "https://gogoodmood.com/apps/en/what-day-watch/terms/")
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

    // Opens a page from gogoodmood.com in the watch's web viewer
    @ViewBuilder
    private func linkRow(_ title: String, url: String) -> some View {
        if let destination = URL(string: url) {
            Link(destination: destination) {
                HStack {
                    Text(title)
                        .font(.footnote)
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.footnote)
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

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
}

// Keys for values saved on the watch
enum SettingsKey {
    static let theme = "theme"
    static let monthFirst = "monthFirst"
}

// MARK: - Main view

struct ContentView: View {
    // Always use the Gregorian calendar: the pickers show Gregorian years (1800–2300),
    // so a watch set to e.g. the Buddhist or Japanese calendar must not change the answer.
    private static let calendar = Calendar(identifier: .gregorian)

    private static func makeDateFormatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.dateFormat = format
        return formatter
    }
    private static let dayFirstFormatter = makeDateFormatter("dd-MM-yyyy EEEE")
    private static let monthFirstFormatter = makeDateFormatter("MM-dd-yyyy EEEE")

    // Formats the distance from today, e.g. "26 days" or "2 years, 3 months".
    private static let distanceFormatter: DateComponentsFormatter = {
        let formatter = DateComponentsFormatter()
        var calendar = ContentView.calendar
        calendar.locale = Locale.current
        formatter.calendar = calendar
        formatter.allowedUnits = [.year, .month, .day]
        formatter.unitsStyle = .full
        formatter.maximumUnitCount = 2
        return formatter
    }()

    @AppStorage(SettingsKey.theme) private var themeRaw = AppTheme.blue.rawValue
    @AppStorage(SettingsKey.monthFirst) private var monthFirst = false

    @State private var selectedYear = ContentView.calendar.component(.year, from: Date())
    @State private var selectedMonth = ContentView.calendar.component(.month, from: Date())
    @State private var selectedDay = ContentView.calendar.component(.day, from: Date())
    @State private var showSettings = false

    private var theme: AppTheme { AppTheme(rawValue: themeRaw) ?? .blue }

    // Changing the month or year keeps the day valid (e.g. 31 → 28 when switching to February),
    // so the app never rolls an impossible date like 31 Feb over into March.
    private var monthBinding: Binding<Int> {
        Binding(get: { selectedMonth }, set: { selectedMonth = $0; clampDay() })
    }

    private var yearBinding: Binding<Int> {
        Binding(get: { selectedYear }, set: { selectedYear = $0; clampDay() })
    }

    private func clampDay() {
        selectedDay = min(selectedDay, daysInMonth(year: selectedYear, month: selectedMonth))
    }

    private var selectedDate: Date? {
        ContentView.calendar.date(from: DateComponents(year: selectedYear, month: selectedMonth, day: selectedDay))
    }

    private var isShowingToday: Bool {
        guard let date = selectedDate else { return false }
        return ContentView.calendar.isDateInToday(date)
    }

    var body: some View {
        VStack(spacing: 4) {
            header // Header section
            datePickers // Date pickers section
            formattedDateText // Formatted date display
            distanceFromTodayText // How far the date is from today
        }
        .padding(.horizontal)
        .edgesIgnoringSafeArea(.bottom) // use the space under the result line so the pickers keep their height
        .accentColor(theme.color)
        .sheet(isPresented: $showSettings) {
            SettingsView(onClose: { showSettings = false })
        }
    }

    // Header section with title, Today button and Settings button
    private var header: some View {
        HStack {
            Text("What Day?")
                .font(.title3)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Spacer(minLength: 2)
            Button(action: goToToday) {
                Text("Today")
                    .font(.caption2.bold())
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .foregroundColor(.white)
                    .background(Capsule().fill(theme.color))
                    .lineLimit(1)
                    .fixedSize()
            }
            .buttonStyle(PlainButtonStyle())
            .opacity(isShowingToday ? 0.35 : 1)
            .disabled(isShowingToday)
            .accessibilityLabel("Go to today")
            Button(action: { showSettings = true }) {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 18))
                    .foregroundColor(theme.color)
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityLabel("Settings")
        }
    }

    // Date pickers for day, month, and year selection, in the order chosen in Settings
    private var datePickers: some View {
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
        Picker("Day", selection: $selectedDay) {
            ForEach(1...daysInMonth(year: selectedYear, month: selectedMonth), id: \.self) { day in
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

    // Display the formatted date based on user selection
    private var formattedDateText: some View {
        Text(formattedDate())
            .font(.headline)
            .foregroundColor(theme == .graphite ? .white : theme.color)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    // Shows how far the selected date is from today, e.g. "in 26 days" or "3 years, 2 months ago"
    private var distanceFromTodayText: some View {
        Text(distanceFromToday())
            .font(.footnote)
            .foregroundColor(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    private func distanceFromToday() -> String {
        let calendar = ContentView.calendar
        guard let date = selectedDate else { return "" }
        let today = calendar.startOfDay(for: Date())
        let days = calendar.dateComponents([.day], from: today, to: date).day ?? 0
        switch days {
        case 0: return "Today"
        case 1: return "Tomorrow"
        case -1: return "Yesterday"
        default:
            let (start, end) = days > 0 ? (today, date) : (date, today)
            let distance = ContentView.distanceFormatter.string(from: start, to: end) ?? "\(abs(days)) days"
            return days > 0 ? "in \(distance)" : "\(distance) ago"
        }
    }

    // Jump all three pickers back to today's date
    private func goToToday() {
        let today = ContentView.calendar.dateComponents([.year, .month, .day], from: Date())
        selectedYear = today.year ?? selectedYear
        selectedMonth = today.month ?? selectedMonth
        selectedDay = today.day ?? selectedDay
    }

    // Helper function to calculate the number of days in a given month and year
    private func daysInMonth(year: Int, month: Int) -> Int {
        let dateComponents = DateComponents(year: year, month: month)
        let calendar = ContentView.calendar
        if let date = calendar.date(from: dateComponents), let range = calendar.range(of: .day, in: .month, for: date) {
            return range.count
        }
        return 30 // Default to 30 if date calculation fails
    }

    // Formats the selected date in the order chosen in Settings
    private func formattedDate() -> String {
        guard let date = selectedDate else { return "Invalid date" }
        let formatter = monthFirst ? ContentView.monthFirstFormatter : ContentView.dayFirstFormatter
        return formatter.string(from: date)
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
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
            }

            Section(header: Text("About")) {
                infoRow("Dates", "1800 – 2300")
                infoRow("Version", appVersion)
                infoRow("Privacy", "No data collected")
                VStack(alignment: .leading, spacing: 2) {
                    Text("Made by")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                    Text("Pieter Yoshua Natanael")
                        .font(.footnote)
                }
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

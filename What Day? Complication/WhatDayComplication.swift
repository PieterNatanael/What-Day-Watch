//
//  WhatDayComplication.swift
//  What Day? Complication
//
//  A watch face complication and Smart Stack widget: counts down to the next
//  saved date, or shows today's day when nothing is coming up.
//

import SwiftUI
import WidgetKit

// MARK: - Timeline

struct WhatDayEntry: TimelineEntry {
    let date: Date
    let next: SavedDate?
    let theme: AppTheme
    let monthFirst: Bool

    // Whole days from this entry's day to the next saved date
    var daysLeft: Int? {
        guard let target = next?.date.date else { return nil }
        return DateHelper.days(from: date, to: target)
    }

    var countdown: String {
        DateHelper.distanceFromToday(next?.date.date, now: date)
    }

    static func current(at date: Date) -> WhatDayEntry {
        WhatDayEntry(date: date,
                     next: SavedDatesStore.next(SharedStore.savedDates, now: date),
                     theme: SharedStore.theme,
                     monthFirst: SharedStore.monthFirst)
    }

    // Shown while the face loads and in the complication picker
    static var sample: WhatDayEntry {
        let flight = DateHelper.calendar.date(byAdding: .day, value: 12, to: Date()) ?? Date()
        return WhatDayEntry(date: Date(),
                            next: SavedDate(name: "Flight", date: DayMonthYear(flight)),
                            theme: SharedStore.theme,
                            monthFirst: SharedStore.monthFirst)
    }
}

struct WhatDayProvider: TimelineProvider {
    func placeholder(in context: Context) -> WhatDayEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (WhatDayEntry) -> Void) {
        let entry = WhatDayEntry.current(at: Date())
        completion(context.isPreview && entry.next == nil ? .sample : entry)
    }

    // One entry now and one at each of the next 7 midnights, so the countdown
    // ticks over each day without the app being opened
    func getTimeline(in context: Context, completion: @escaping (Timeline<WhatDayEntry>) -> Void) {
        let now = Date()
        let calendar = DateHelper.calendar
        let today = calendar.startOfDay(for: now)
        let midnights = (1...7).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        let entries = [WhatDayEntry.current(at: now)] + midnights.map { WhatDayEntry.current(at: $0) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

// MARK: - Views

struct WhatDayComplicationView: View {
    @Environment(\.widgetFamily) private var family
    var entry: WhatDayEntry

    private static func makeFormatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = DateHelper.calendar
        formatter.dateFormat = format
        return formatter
    }
    private static let weekdayShort = makeFormatter("EEE")
    private static let weekdayLong = makeFormatter("EEEE")

    private var dayOfMonth: String {
        String(DateHelper.calendar.component(.day, from: entry.date))
    }

    var body: some View {
        content
            .widgetURL((entry.next?.date ?? DayMonthYear(entry.date)).url)
            .containerBackground(.fill.tertiary, for: .widget)
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .accessoryCircular: circular
        case .accessoryCorner: corner
        case .accessoryInline: inline
        default: rectangular
        }
    }

    // Days left in the middle of a small circle, or today's weekday and day
    private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            if let days = entry.daysLeft {
                VStack(spacing: -2) {
                    if days == 0 {
                        Image(systemName: "bookmark.fill")
                            .font(.system(size: 16))
                            .widgetAccentable()
                        Text("TODAY")
                            .font(.system(size: 9, weight: .semibold))
                    } else {
                        Text(String(days))
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .minimumScaleFactor(0.5)
                            .widgetAccentable()
                        Text(days == 1 ? "DAY" : "DAYS")
                            .font(.system(size: 9, weight: .semibold))
                    }
                }
                .padding(4)
            } else {
                VStack(spacing: -2) {
                    Text(Self.weekdayShort.string(from: entry.date).uppercased())
                        .font(.system(size: 10, weight: .semibold))
                        .widgetAccentable()
                    Text(dayOfMonth)
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                }
            }
        }
    }

    // Name, date and countdown, or today's full date
    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 1) {
            if let next = entry.next {
                Text(next.name)
                    .font(.headline)
                    .foregroundColor(entry.theme.textColor)
                    .widgetAccentable()
                    .lineLimit(1)
                Text(DateHelper.short(next.date.date, monthFirst: entry.monthFirst))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(entry.countdown)
                    .font(.caption)
                    .lineLimit(1)
            } else {
                Text("What Day?")
                    .font(.headline)
                    .foregroundColor(entry.theme.textColor)
                    .widgetAccentable()
                Text(Self.weekdayLong.string(from: entry.date))
                    .font(.caption)
                Text(DateHelper.short(entry.date, monthFirst: entry.monthFirst))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // One line of text above or below the time
    private var inline: some View {
        if let next = entry.next {
            return Text("\(next.name) · \(entry.countdown)")
        }
        return Text(DateHelper.short(entry.date, monthFirst: entry.monthFirst))
    }

    // Days left in the corner, with the name curved along the edge
    private var corner: some View {
        Group {
            if let next = entry.next, let days = entry.daysLeft {
                Text(days == 0 ? "Now" : "\(days)d")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.5)
                    .widgetAccentable()
                    .widgetLabel {
                        Text("\(next.name) · \(entry.countdown)")
                    }
            } else {
                Text(dayOfMonth)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .widgetAccentable()
                    .widgetLabel {
                        Text(Self.weekdayLong.string(from: entry.date))
                    }
            }
        }
    }
}

// MARK: - Widget

@main
struct WhatDayComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WhatDayNextDate", provider: WhatDayProvider()) { entry in
            WhatDayComplicationView(entry: entry)
        }
        .configurationDisplayName("Next saved date")
        .description("Counts down to your next saved date, or shows today's day.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

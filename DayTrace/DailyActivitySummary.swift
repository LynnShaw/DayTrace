//
//  DailyActivitySummary.swift
//  DayTrace
//
//  Created by Codex on 2026/8/16.
//

import Foundation
import Observation
import SQLite3

enum ActivitySummaryPeriod: String, CaseIterable, Identifiable {
    case day
    case week
    case month
    case year

    var id: Self { self }

    fileprivate var calendarComponent: Calendar.Component {
        switch self {
        case .day:
            .day
        case .week:
            .weekOfYear
        case .month:
            .month
        case .year:
            .year
        }
    }

    fileprivate func dateInterval(
        containing date: Date,
        calendar: Calendar
    ) -> DateInterval? {
        calendar.dateInterval(of: calendarComponent, for: date)
    }
}

struct ApplicationActivity: Identifiable {
    let applicationName: String
    let bundleIdentifier: String?
    let duration: TimeInterval

    var id: String {
        bundleIdentifier ?? "name:\(applicationName)"
    }
}

struct ChromeTitleActivity: Identifiable {
    let title: String
    let duration: TimeInterval

    var id: String { title }
}

struct ActivityChartLegendItem: Identifiable {
    let id: String
    let name: String
    let duration: TimeInterval
}

struct ActivityPieSlice: Identifiable {
    let id: String
    let name: String
    let duration: TimeInterval
}

struct ActivityTimelineSegment: Identifiable {
    let start: Date
    let end: Date
    let categoryID: String
    let categoryName: String

    var id: String {
        "\(start.timeIntervalSince1970)-\(categoryID)"
    }
}

@MainActor
@Observable
final class DailyActivitySummary {
    static let inactiveCategoryID = "__inactive__"
    static let otherCategoryID = "__other__"

    private(set) var selectedPeriod: ActivitySummaryPeriod = .day
    private(set) var selectedDate = Date()
    private(set) var displayedInterval: DateInterval
    private(set) var applicationActivities: [ApplicationActivity] = []
    private(set) var chromeTitleActivities: [ChromeTitleActivity] = []
    private(set) var legendItems: [ActivityChartLegendItem] = []
    private(set) var pieSlices: [ActivityPieSlice] = []
    private(set) var timelineSegments: [ActivityTimelineSegment] = []
    private(set) var isLoading = false
    private(set) var errorMessage: String?

    private let calendar: Calendar
    private let databaseURL: URL

    init(
        calendar: Calendar = .autoupdatingCurrent,
        databaseURL: URL? = nil
    ) {
        self.calendar = calendar
        self.databaseURL = databaseURL ?? Self.defaultDatabaseURL()
        displayedInterval = calendar.dateInterval(of: .day, for: Date())
            ?? DateInterval(start: Date(), duration: 86_400)
    }

    var totalActiveDuration: TimeInterval {
        applicationActivities.reduce(0) { $0 + $1.duration }
    }

    var canMoveForward: Bool {
        guard let selectedInterval = selectedPeriod.dateInterval(
            containing: selectedDate,
            calendar: calendar
        ), let currentInterval = selectedPeriod.dateInterval(
            containing: Date(),
            calendar: calendar
        ) else {
            return false
        }

        return selectedInterval.start < currentInterval.start
    }

    func select(period: ActivitySummaryPeriod) {
        guard selectedPeriod != period else {
            return
        }

        selectedPeriod = period
        reload()
    }

    func select(date: Date) {
        selectedDate = min(date, Date())
        reload()
    }

    func moveSelection(by value: Int) {
        guard value != 0,
              value < 0 || canMoveForward,
              let date = calendar.date(
                byAdding: selectedPeriod.calendarComponent,
                value: value,
                to: selectedDate
              )
        else {
            return
        }

        selectedDate = min(date, Date())
        reload()
    }

    func reload() {
        guard let interval = selectedPeriod.dateInterval(
            containing: selectedDate,
            calendar: calendar
        ) else {
            errorMessage = "Unable to calculate the selected date range."
            return
        }

        isLoading = true
        errorMessage = nil
        displayedInterval = interval

        do {
            var database: OpaquePointer?
            let openResult = sqlite3_open_v2(
                databaseURL.path,
                &database,
                SQLITE_OPEN_READONLY | SQLITE_OPEN_FULLMUTEX,
                nil
            )

            guard openResult == SQLITE_OK, let database else {
                if let database {
                    sqlite3_close(database)
                }
                throw SummaryError.databaseUnavailable
            }
            defer {
                sqlite3_close(database)
            }

            sqlite3_busy_timeout(database, 2_000)

            let activities = try loadApplicationActivities(
                from: database,
                interval: interval
            )
            let chromeTitles = try loadChromeTitleActivities(
                from: database,
                interval: interval
            )
            let categoryMap = makeCategoryMap(from: activities)
            let inactiveDuration = max(
                0,
                interval.duration - activities.reduce(0) { $0 + $1.duration }
            )

            applicationActivities = activities
            chromeTitleActivities = chromeTitles
            legendItems = makeLegendItems(
                activities: activities,
                categoryMap: categoryMap,
                inactiveDuration: inactiveDuration
            )
            pieSlices = makePieSlices(
                activities: activities,
                categoryMap: categoryMap,
                inactiveDuration: inactiveDuration
            )

            if selectedPeriod == .day {
                let samples = try loadTimelineSamples(
                    from: database,
                    interval: interval
                )
                timelineSegments = makeTimelineSegments(
                    samples: samples,
                    interval: interval,
                    categoryMap: categoryMap
                )
            } else {
                timelineSegments = []
            }
        } catch {
            applicationActivities = []
            chromeTitleActivities = []
            legendItems = []
            pieSlices = []
            timelineSegments = []
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }

    private func loadApplicationActivities(
        from database: OpaquePointer,
        interval: DateInterval
    ) throws -> [ApplicationActivity] {
        let sql = """
            SELECT
                applicationName,
                bundleIdentifier,
                COUNT(*) AS durationSeconds
            FROM activity_samples
            WHERE timestamp >= ?
              AND timestamp < ?
              AND isIdle = 0
            GROUP BY applicationName, bundleIdentifier
            ORDER BY durationSeconds DESC, applicationName COLLATE NOCASE;
            """
        var statement: OpaquePointer?

        guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK,
              let statement
        else {
            throw databaseError(database)
        }
        defer {
            sqlite3_finalize(statement)
        }

        bind(interval: interval, to: statement)

        var activities: [ApplicationActivity] = []
        var stepResult = sqlite3_step(statement)
        while stepResult == SQLITE_ROW {
            activities.append(
                ApplicationActivity(
                    applicationName: string(from: statement, column: 0) ?? "Unavailable",
                    bundleIdentifier: string(from: statement, column: 1),
                    duration: TimeInterval(sqlite3_column_int64(statement, 2))
                )
            )
            stepResult = sqlite3_step(statement)
        }

        guard stepResult == SQLITE_DONE else {
            throw databaseError(database)
        }

        return activities
    }

    private func loadChromeTitleActivities(
        from database: OpaquePointer,
        interval: DateInterval
    ) throws -> [ChromeTitleActivity] {
        let sql = """
            SELECT chromeTitle, COUNT(*) AS durationSeconds
            FROM activity_samples
            WHERE timestamp >= ?
              AND timestamp < ?
              AND bundleIdentifier = ?
              AND isIdle = 0
              AND chromeTitle IS NOT NULL
              AND TRIM(chromeTitle) <> ''
            GROUP BY chromeTitle
            ORDER BY durationSeconds DESC, chromeTitle COLLATE NOCASE
            LIMIT 5;
            """
        var statement: OpaquePointer?

        guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK,
              let statement
        else {
            throw databaseError(database)
        }
        defer {
            sqlite3_finalize(statement)
        }

        bind(interval: interval, to: statement)
        let bundleIdentifierResult = ChromeTitleMonitor.chromeBundleIdentifier.withCString {
            sqlite3_bind_text(statement, 3, $0, -1, Self.sqliteTransient)
        }
        guard bundleIdentifierResult == SQLITE_OK else {
            throw databaseError(database)
        }

        var activities: [ChromeTitleActivity] = []
        var stepResult = sqlite3_step(statement)
        while stepResult == SQLITE_ROW {
            if let title = string(from: statement, column: 0) {
                activities.append(
                    ChromeTitleActivity(
                        title: title,
                        duration: TimeInterval(sqlite3_column_int64(statement, 1))
                    )
                )
            }
            stepResult = sqlite3_step(statement)
        }

        guard stepResult == SQLITE_DONE else {
            throw databaseError(database)
        }

        return activities
    }

    private func loadTimelineSamples(
        from database: OpaquePointer,
        interval: DateInterval
    ) throws -> [TimelineSample] {
        let sql = """
            SELECT timestamp, applicationName, bundleIdentifier, isIdle
            FROM activity_samples
            WHERE timestamp >= ?
              AND timestamp < ?
            ORDER BY timestamp;
            """
        var statement: OpaquePointer?

        guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK,
              let statement
        else {
            throw databaseError(database)
        }
        defer {
            sqlite3_finalize(statement)
        }

        bind(interval: interval, to: statement)

        var samples: [TimelineSample] = []
        var stepResult = sqlite3_step(statement)
        while stepResult == SQLITE_ROW {
            samples.append(
                TimelineSample(
                    timestamp: Date(
                        timeIntervalSince1970: sqlite3_column_double(statement, 0)
                    ),
                    applicationName: string(from: statement, column: 1) ?? "Unavailable",
                    bundleIdentifier: string(from: statement, column: 2),
                    isIdle: sqlite3_column_int(statement, 3) != 0
                )
            )
            stepResult = sqlite3_step(statement)
        }

        guard stepResult == SQLITE_DONE else {
            throw databaseError(database)
        }

        return samples
    }

    private func makeTimelineSegments(
        samples: [TimelineSample],
        interval: DateInterval,
        categoryMap: [String: ChartCategory]
    ) -> [ActivityTimelineSegment] {
        var segments: [ActivityTimelineSegment] = []
        var cursor = interval.start

        for sample in samples {
            let secondOffset = floor(sample.timestamp.timeIntervalSince(interval.start))
            let sampleStart = interval.start.addingTimeInterval(secondOffset)
            let sampleEnd = min(sampleStart.addingTimeInterval(1), interval.end)

            guard sampleEnd > interval.start,
                  sampleStart < interval.end
            else {
                continue
            }

            if sampleStart > cursor {
                appendTimelineSegment(
                    start: cursor,
                    end: sampleStart,
                    category: .inactive,
                    to: &segments
                )
            }

            let category: ChartCategory
            if sample.isIdle {
                category = .inactive
            } else {
                let applicationID = sample.bundleIdentifier
                    ?? "name:\(sample.applicationName)"
                category = categoryMap[applicationID]
                    ?? ChartCategory(id: Self.otherCategoryID, name: "Other")
            }

            let effectiveStart = max(sampleStart, cursor, interval.start)
            guard sampleEnd > effectiveStart else {
                continue
            }

            appendTimelineSegment(
                start: effectiveStart,
                end: sampleEnd,
                category: category,
                to: &segments
            )
            cursor = max(cursor, sampleEnd)
        }

        if cursor < interval.end {
            appendTimelineSegment(
                start: cursor,
                end: interval.end,
                category: .inactive,
                to: &segments
            )
        }

        return segments
    }

    private func appendTimelineSegment(
        start: Date,
        end: Date,
        category: ChartCategory,
        to segments: inout [ActivityTimelineSegment]
    ) {
        guard end > start else {
            return
        }

        if let previous = segments.last,
           previous.categoryID == category.id,
           previous.end >= start {
            segments[segments.count - 1] = ActivityTimelineSegment(
                start: previous.start,
                end: max(previous.end, end),
                categoryID: category.id,
                categoryName: category.name
            )
        } else {
            segments.append(
                ActivityTimelineSegment(
                    start: start,
                    end: end,
                    categoryID: category.id,
                    categoryName: category.name
                )
            )
        }
    }

    private func makeCategoryMap(
        from activities: [ApplicationActivity]
    ) -> [String: ChartCategory] {
        let primaryActivities = activities.prefix(5)
        return Dictionary(
            uniqueKeysWithValues: primaryActivities.map { activity in
                (
                    activity.id,
                    ChartCategory(id: activity.id, name: activity.applicationName)
                )
            }
        )
    }

    private func makeLegendItems(
        activities: [ApplicationActivity],
        categoryMap: [String: ChartCategory],
        inactiveDuration: TimeInterval
    ) -> [ActivityChartLegendItem] {
        var durationByCategory: [String: TimeInterval] = [:]
        var nameByCategory: [String: String] = [:]

        for activity in activities {
            let category = categoryMap[activity.id]
                ?? ChartCategory(id: Self.otherCategoryID, name: "Other")
            durationByCategory[category.id, default: 0] += activity.duration
            nameByCategory[category.id] = category.name
        }

        var items = durationByCategory.map { categoryID, duration in
            ActivityChartLegendItem(
                id: categoryID,
                name: nameByCategory[categoryID] ?? "Other",
                duration: duration
            )
        }
        .sorted { $0.duration > $1.duration }

        items.append(
            ActivityChartLegendItem(
                id: Self.inactiveCategoryID,
                name: "Inactive / No data",
                duration: inactiveDuration
            )
        )
        return items
    }

    private func makePieSlices(
        activities: [ApplicationActivity],
        categoryMap: [String: ChartCategory],
        inactiveDuration: TimeInterval
    ) -> [ActivityPieSlice] {
        makeLegendItems(
            activities: activities,
            categoryMap: categoryMap,
            inactiveDuration: inactiveDuration
        )
        .filter { $0.duration > 0 }
        .map {
            ActivityPieSlice(id: $0.id, name: $0.name, duration: $0.duration)
        }
    }

    private func bind(interval: DateInterval, to statement: OpaquePointer) {
        sqlite3_bind_double(statement, 1, interval.start.timeIntervalSince1970)
        sqlite3_bind_double(statement, 2, interval.end.timeIntervalSince1970)
    }

    private func string(
        from statement: OpaquePointer,
        column: Int32
    ) -> String? {
        guard sqlite3_column_type(statement, column) != SQLITE_NULL,
              let characters = sqlite3_column_text(statement, column)
        else {
            return nil
        }

        return String(cString: characters)
    }

    private func databaseError(_ database: OpaquePointer) -> SummaryError {
        SummaryError.sqlite(String(cString: sqlite3_errmsg(database)))
    }

    private static func defaultDatabaseURL() -> URL {
        let applicationSupportURL = try? FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: false
        )
        return (applicationSupportURL ?? FileManager.default.homeDirectoryForCurrentUser)
            .appendingPathComponent("DayTrace", isDirectory: true)
            .appendingPathComponent("activity.sqlite3", isDirectory: false)
    }

    private static let sqliteTransient = unsafeBitCast(
        -1,
        to: sqlite3_destructor_type.self
    )
}

private struct TimelineSample {
    let timestamp: Date
    let applicationName: String
    let bundleIdentifier: String?
    let isIdle: Bool
}

private struct ChartCategory {
    let id: String
    let name: String

    static let inactive = ChartCategory(
        id: DailyActivitySummary.inactiveCategoryID,
        name: "Inactive / No data"
    )
}

private enum SummaryError: LocalizedError {
    case databaseUnavailable
    case sqlite(String)

    var errorDescription: String? {
        switch self {
        case .databaseUnavailable:
            "Activity database is not available yet."
        case .sqlite(let message):
            "Unable to read activity data: \(message)"
        }
    }
}

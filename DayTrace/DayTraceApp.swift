//
//  DayTraceApp.swift
//  DayTrace
//
//  Created by 肖宁宁 on 2026/8/16.
//

import SwiftUI

@main
struct DayTraceApp: App {
    @State private var activitySummary: DailyActivitySummary
    @State private var settings: DayTraceSettings
    private let activityRecorder: ActivityRecorder

    init() {
        let activityMonitor = ActivityMonitor()
        let chromeTitleMonitor = ChromeTitleMonitor()

        activityMonitor.observeForegroundApplicationChanges {
            [weak chromeTitleMonitor] bundleIdentifier, processIdentifier in
            chromeTitleMonitor?.foregroundApplicationDidChange(
                bundleIdentifier: bundleIdentifier,
                processIdentifier: processIdentifier
            )
        }

        activityRecorder = ActivityRecorder(
            activityMonitor: activityMonitor,
            chromeTitleMonitor: chromeTitleMonitor,
            // IdleMonitor will replace this provider when it is implemented.
            isIdleProvider: { false }
        )
        _activitySummary = State(initialValue: DailyActivitySummary())
        _settings = State(initialValue: DayTraceSettings())
    }

    var body: some Scene {
        MenuBarExtra("DayTrace", systemImage: "timer") {
            ContentView(
                activitySummary: activitySummary,
                settings: settings
            )
        }
        .menuBarExtraStyle(.window)
    }
}

//
//  ActivityMonitor.swift
//  DayTrace
//
//  Created by Codex on 2026/8/16.
//

import AppKit
import Observation

@MainActor
@Observable
final class ActivityMonitor {
    private(set) var applicationName: String
    private(set) var bundleIdentifier: String?
    private(set) var processIdentifier: pid_t?
    private(set) var startTime: Date

    @ObservationIgnored private let workspace: NSWorkspace
    @ObservationIgnored private var activationObserver: NSObjectProtocol?
    @ObservationIgnored private var currentInterval: ActivityInterval
    @ObservationIgnored private var mostRecentClosedInterval: ActivityInterval?
    @ObservationIgnored private var foregroundApplicationChangeHandler: ((String?, pid_t?) -> Void)?

    init(workspace: NSWorkspace = .shared) {
        self.workspace = workspace

        let interval = ActivityInterval(
            application: workspace.frontmostApplication,
            startTime: Date()
        )
        applicationName = interval.applicationName
        bundleIdentifier = interval.bundleIdentifier
        processIdentifier = interval.processIdentifier
        startTime = interval.startTime
        currentInterval = interval

        activationObserver = workspace.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: workspace,
            queue: .main
        ) { [weak self] notification in
            guard let application = notification.userInfo?[NSWorkspace.applicationUserInfoKey]
                as? NSRunningApplication
            else {
                return
            }

            Task { @MainActor [weak self] in
                self?.activeApplicationDidChange(to: application)
            }
        }
    }

    deinit {
        if let activationObserver {
            workspace.notificationCenter.removeObserver(activationObserver)
        }
    }

    func observeForegroundApplicationChanges(
        _ handler: @escaping (String?, pid_t?) -> Void
    ) {
        foregroundApplicationChangeHandler = handler
        handler(bundleIdentifier, processIdentifier)
    }

    private func activeApplicationDidChange(to application: NSRunningApplication) {
        guard application.processIdentifier != currentInterval.processIdentifier else {
            return
        }

        let transitionTime = Date()
        closeCurrentInterval(at: transitionTime)
        startNewInterval(for: application, at: transitionTime)
    }

    private func closeCurrentInterval(at endTime: Date) {
        currentInterval.endTime = endTime
        mostRecentClosedInterval = currentInterval
    }

    private func startNewInterval(
        for application: NSRunningApplication,
        at startTime: Date
    ) {
        let interval = ActivityInterval(
            application: application,
            startTime: startTime
        )

        currentInterval = interval
        applicationName = interval.applicationName
        bundleIdentifier = interval.bundleIdentifier
        processIdentifier = interval.processIdentifier
        self.startTime = interval.startTime
        foregroundApplicationChangeHandler?(bundleIdentifier, processIdentifier)
    }
}

private struct ActivityInterval {
    let applicationName: String
    let bundleIdentifier: String?
    let processIdentifier: pid_t?
    let startTime: Date
    var endTime: Date?

    init(application: NSRunningApplication?, startTime: Date) {
        applicationName = application?.localizedName ?? "Unavailable"
        bundleIdentifier = application?.bundleIdentifier
        processIdentifier = application?.processIdentifier
        self.startTime = startTime
    }
}

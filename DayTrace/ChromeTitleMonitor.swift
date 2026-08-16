//
//  ChromeTitleMonitor.swift
//  DayTrace
//
//  Created by Codex on 2026/8/16.
//

import ApplicationServices
import Foundation
import Observation

@MainActor
@Observable
final class ChromeTitleMonitor {
    static let chromeBundleIdentifier = "com.google.Chrome"

    private(set) var currentChromeTitle: String?
    private(set) var isAccessibilityAuthorized: Bool

    @ObservationIgnored private let shouldPromptForAccessibilityPermission: Bool
    @ObservationIgnored private var hasRequestedAccessibilityPermission = false
    @ObservationIgnored private var chromeProcessIdentifier: pid_t?
    @ObservationIgnored private var monitoringTimer: Timer?

    init(shouldPromptForAccessibilityPermission: Bool = true) {
        self.shouldPromptForAccessibilityPermission = shouldPromptForAccessibilityPermission
        isAccessibilityAuthorized = AXIsProcessTrusted()
    }

    deinit {
        monitoringTimer?.invalidate()
    }

    func foregroundApplicationDidChange(
        bundleIdentifier: String?,
        processIdentifier: pid_t?
    ) {
        guard bundleIdentifier == Self.chromeBundleIdentifier,
              let processIdentifier
        else {
            stopMonitoring()
            return
        }

        guard chromeProcessIdentifier != processIdentifier || monitoringTimer == nil else {
            return
        }

        stopMonitoring()
        chromeProcessIdentifier = processIdentifier

        refreshAccessibilityAuthorization(promptIfNeeded: true)
        refreshChromeTitle()
        startMonitoringTimer()
    }

    private func startMonitoringTimer() {
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshChromeTitle()
            }
        }

        monitoringTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func stopMonitoring() {
        monitoringTimer?.invalidate()
        monitoringTimer = nil
        chromeProcessIdentifier = nil
        updateChromeTitleIfNeeded(nil)
    }

    private func refreshChromeTitle() {
        guard let chromeProcessIdentifier else {
            return
        }

        guard refreshAccessibilityAuthorization(promptIfNeeded: false) else {
            updateChromeTitleIfNeeded(nil)
            return
        }

        updateChromeTitleIfNeeded(readFocusedChromeWindowTitle(pid: chromeProcessIdentifier))
    }

    @discardableResult
    private func refreshAccessibilityAuthorization(promptIfNeeded: Bool) -> Bool {
        let isAuthorized: Bool

        if promptIfNeeded,
           shouldPromptForAccessibilityPermission,
           !hasRequestedAccessibilityPermission,
           !AXIsProcessTrusted() {
            hasRequestedAccessibilityPermission = true
            let options = [
                kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true
            ] as CFDictionary
            isAuthorized = AXIsProcessTrustedWithOptions(options)
        } else {
            isAuthorized = AXIsProcessTrusted()
        }

        if isAccessibilityAuthorized != isAuthorized {
            isAccessibilityAuthorized = isAuthorized
        }

        return isAuthorized
    }

    private func readFocusedChromeWindowTitle(pid: pid_t) -> String? {
        let chromeApplication = AXUIElementCreateApplication(pid)
        var focusedWindowValue: CFTypeRef?

        let focusedWindowResult = AXUIElementCopyAttributeValue(
            chromeApplication,
            kAXFocusedWindowAttribute as CFString,
            &focusedWindowValue
        )

        guard focusedWindowResult == .success,
              let focusedWindowValue,
              CFGetTypeID(focusedWindowValue) == AXUIElementGetTypeID()
        else {
            return nil
        }

        let focusedWindow = focusedWindowValue as! AXUIElement
        var titleValue: CFTypeRef?
        let titleResult = AXUIElementCopyAttributeValue(
            focusedWindow,
            kAXTitleAttribute as CFString,
            &titleValue
        )

        guard titleResult == .success else {
            return nil
        }

        return titleValue as? String
    }

    private func updateChromeTitleIfNeeded(_ title: String?) {
        let trimmedTitle = title?.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedTitle = trimmedTitle?.isEmpty == false ? trimmedTitle : nil

        guard currentChromeTitle != normalizedTitle else {
            return
        }

        currentChromeTitle = normalizedTitle
    }
}

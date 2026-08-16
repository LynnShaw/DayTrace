//
//  DayTraceSettings.swift
//  DayTrace
//
//  Created by Codex on 2026/8/17.
//

import Foundation
import Observation
import ServiceManagement

@MainActor
@Observable
final class DayTraceSettings {
    private enum Key {
        static let language = "language"
        static let panelTheme = "panelTheme"
        static let chartPalette = "chartPalette"
    }

    var language: AppLanguage {
        didSet {
            defaults.set(language.rawValue, forKey: Key.language)
        }
    }

    var panelTheme: PanelTheme {
        didSet {
            defaults.set(panelTheme.rawValue, forKey: Key.panelTheme)
        }
    }

    var chartPalette: ChartPalette {
        didSet {
            defaults.set(chartPalette.rawValue, forKey: Key.chartPalette)
        }
    }

    private(set) var loginItemStatus: SMAppService.Status
    private(set) var loginItemErrorMessage: String?

    private let defaults: UserDefaults
    private let loginItemService: SMAppService

    init(
        defaults: UserDefaults = .standard,
        loginItemService: SMAppService = .mainApp
    ) {
        self.defaults = defaults
        self.loginItemService = loginItemService
        language = AppLanguage(
            rawValue: defaults.string(forKey: Key.language) ?? ""
        ) ?? .defaultLanguage
        panelTheme = PanelTheme(
            rawValue: defaults.string(forKey: Key.panelTheme) ?? ""
        ) ?? .system
        chartPalette = ChartPalette(
            rawValue: defaults.string(forKey: Key.chartPalette) ?? ""
        ) ?? .macaron
        loginItemStatus = loginItemService.status
    }

    var isLaunchAtLoginEnabled: Bool {
        loginItemStatus == .enabled || loginItemStatus == .requiresApproval
    }

    var requiresLoginItemApproval: Bool {
        loginItemStatus == .requiresApproval
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        loginItemErrorMessage = nil

        do {
            if enabled {
                if loginItemService.status == .requiresApproval {
                    SMAppService.openSystemSettingsLoginItems()
                } else if loginItemService.status != .enabled {
                    try loginItemService.register()
                }
            } else if loginItemService.status != .notRegistered {
                try loginItemService.unregister()
            }
        } catch {
            loginItemErrorMessage = error.localizedDescription
        }

        refreshLoginItemStatus()
    }

    func refreshLoginItemStatus() {
        loginItemStatus = loginItemService.status
    }

    func openLoginItemsSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}

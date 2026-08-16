//
//  AppColorSystem.swift
//  DayTrace
//
//  Created by Codex on 2026/8/17.
//

import AppKit
import SwiftUI

enum ChartPalette: String, CaseIterable, Identifiable {
    case macaron
    case dunhuang
    case dopamine
    case mondrian
    case memphis
    case highSaturation

    var id: Self { self }

    var colors: [Color] {
        switch self {
        case .macaron:
            return [
                Color(red: 0.96, green: 0.55, blue: 0.64),
                Color(red: 0.43, green: 0.73, blue: 0.92),
                Color(red: 0.48, green: 0.82, blue: 0.69),
                Color(red: 0.98, green: 0.78, blue: 0.43),
                Color(red: 0.69, green: 0.58, blue: 0.88),
                Color(red: 0.96, green: 0.65, blue: 0.49),
                Color(red: 0.49, green: 0.80, blue: 0.82),
                Color(red: 0.84, green: 0.63, blue: 0.76)
            ]
        case .dunhuang:
            return [
                Color(red: 0.74, green: 0.20, blue: 0.13),
                Color(red: 0.06, green: 0.45, blue: 0.47),
                Color(red: 0.83, green: 0.55, blue: 0.16),
                Color(red: 0.22, green: 0.39, blue: 0.32),
                Color(red: 0.20, green: 0.29, blue: 0.45),
                Color(red: 0.63, green: 0.38, blue: 0.22),
                Color(red: 0.42, green: 0.20, blue: 0.27),
                Color(red: 0.75, green: 0.65, blue: 0.42)
            ]
        case .dopamine:
            return [
                Color(red: 1.00, green: 0.13, blue: 0.52),
                Color(red: 0.58, green: 0.91, blue: 0.10),
                Color(red: 0.00, green: 0.75, blue: 0.95),
                Color(red: 1.00, green: 0.48, blue: 0.04),
                Color(red: 0.56, green: 0.20, blue: 0.94),
                Color(red: 1.00, green: 0.84, blue: 0.00),
                Color(red: 0.05, green: 0.84, blue: 0.57),
                Color(red: 0.95, green: 0.20, blue: 0.20)
            ]
        case .mondrian:
            return [
                Color(red: 0.86, green: 0.07, blue: 0.09),
                Color(red: 0.02, green: 0.25, blue: 0.68),
                Color(red: 0.98, green: 0.77, blue: 0.02),
                Color(red: 0.08, green: 0.08, blue: 0.08),
                Color(red: 0.15, green: 0.58, blue: 0.55),
                Color(red: 0.93, green: 0.38, blue: 0.12),
                Color(red: 0.50, green: 0.19, blue: 0.61),
                Color(red: 0.18, green: 0.52, blue: 0.25)
            ]
        case .memphis:
            return [
                Color(red: 0.96, green: 0.35, blue: 0.35),
                Color(red: 0.06, green: 0.69, blue: 0.68),
                Color(red: 0.50, green: 0.38, blue: 0.78),
                Color(red: 0.95, green: 0.72, blue: 0.20),
                Color(red: 0.10, green: 0.25, blue: 0.45),
                Color(red: 0.95, green: 0.43, blue: 0.67),
                Color(red: 0.28, green: 0.67, blue: 0.36),
                Color(red: 0.95, green: 0.51, blue: 0.24)
            ]
        case .highSaturation:
            return [
                Color(red: 0.95, green: 0.05, blue: 0.10),
                Color(red: 1.00, green: 0.38, blue: 0.00),
                Color(red: 0.98, green: 0.78, blue: 0.00),
                Color(red: 0.00, green: 0.72, blue: 0.22),
                Color(red: 0.00, green: 0.65, blue: 0.95),
                Color(red: 0.12, green: 0.24, blue: 0.95),
                Color(red: 0.58, green: 0.08, blue: 0.94),
                Color(red: 0.95, green: 0.00, blue: 0.62)
            ]
        }
    }
}

enum PanelTheme: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: Self { self }

    var tintColor: Color {
        .accentColor
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system:
            nil
        case .light:
            .light
        case .dark:
            .dark
        }
    }
}

enum AppColorSystem {
    static let inactiveColor = Color.gray.opacity(0.42)
    static let otherColor = Color.secondary.opacity(0.72)

    static func activityColor(
        for categoryID: String,
        orderedApplicationIDs: [String],
        palette: ChartPalette
    ) -> Color {
        switch categoryID {
        case DailyActivitySummary.inactiveCategoryID:
            return inactiveColor
        case DailyActivitySummary.otherCategoryID:
            return otherColor
        default:
            let uniqueIDs = orderedApplicationIDs.reduce(into: [String]()) {
                if !$0.contains($1) {
                    $0.append($1)
                }
            }
            if let index = uniqueIDs.firstIndex(of: categoryID) {
                return palette.colors[index % palette.colors.count]
            }
            return palette.colors[0]
        }
    }

    @ViewBuilder
    static func panelBackground(for theme: PanelTheme) -> some View {
        switch theme {
        case .system:
            Color(nsColor: .windowBackgroundColor)
        case .light:
            Color.white
        case .dark:
            Color.black
        }
    }
}

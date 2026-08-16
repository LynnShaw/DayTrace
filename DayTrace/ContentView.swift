//
//  ContentView.swift
//  DayTrace
//
//  Created by 肖宁宁 on 2026/8/16.
//

import AppKit
import SwiftUI

struct ContentView: View {
    @Environment(\.colorScheme) private var systemColorScheme

    let activitySummary: DailyActivitySummary
    let settings: DayTraceSettings

    @State private var page: PanelPage = .activity

    private var strings: AppStrings {
        AppStrings(language: settings.language)
    }

    var body: some View {
        ZStack {
            switch page {
            case .activity:
                activityPanel
            case .settings:
                DayTraceSettingsView(settings: settings) {
                    page = .activity
                }
            }
        }
        .frame(width: 560, height: 720)
        .background {
            AppColorSystem.panelBackground(for: settings.panelTheme)
        }
        .tint(settings.panelTheme.tintColor)
        .environment(
            \.colorScheme,
            settings.panelTheme.colorScheme ?? systemColorScheme
        )
        .environment(\.locale, settings.language.locale)
        .onDisappear {
            page = .activity
        }
    }

    private var activityPanel: some View {
        VStack(spacing: 0) {
            HStack {
                Text("DayTrace")
                    .font(.title3.bold())

                Spacer()

                Button {
                    page = .settings
                } label: {
                    Image(systemName: "gearshape")
                }
                .buttonStyle(.plain)
                .help(strings.settings)
                .accessibilityLabel(strings.openSettings)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            Divider()

            ScrollView {
                ActivitySummaryView(
                    summary: activitySummary,
                    settings: settings
                )
                .padding(16)
            }

            Divider()

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Label(strings.quitDayTrace, systemImage: "power")
            }
            .keyboardShortcut("q")
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }
}

#Preview {
    ContentView(
        activitySummary: DailyActivitySummary(),
        settings: DayTraceSettings()
    )
}

private enum PanelPage {
    case activity
    case settings
}

//
//  DayTraceSettingsView.swift
//  DayTrace
//
//  Created by Codex on 2026/8/17.
//

import SwiftUI

struct DayTraceSettingsView: View {
    let settings: DayTraceSettings
    let onDone: () -> Void

    private var strings: AppStrings {
        AppStrings(language: settings.language)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(strings.settings)
                    .font(.title3.bold())

                Spacer()

                Button(strings.done) {
                    onDone()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding(16)

            Divider()

            Form {
                Section(strings.general) {
                    Picker(strings.languageLabel, selection: languageBinding) {
                        ForEach(AppLanguage.allCases) { language in
                            Text(strings.languageTitle(language)).tag(language)
                        }
                    }

                    Toggle(
                        strings.launchAtLogin,
                        isOn: Binding(
                            get: { settings.isLaunchAtLoginEnabled },
                            set: { settings.setLaunchAtLogin($0) }
                        )
                    )

                    if settings.requiresLoginItemApproval {
                        HStack {
                            Text(strings.loginItemApprovalRequired)
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            Spacer()

                            Button(strings.openLoginItems) {
                                settings.openLoginItemsSettings()
                            }
                        }
                    }

                    if settings.loginItemErrorMessage != nil {
                        Text(strings.loginItemUpdateFailed)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }

                Section(strings.appearance) {
                    Picker(strings.panelColor, selection: panelThemeBinding) {
                        ForEach(PanelTheme.allCases) { theme in
                            Text(strings.panelThemeTitle(theme)).tag(theme)
                        }
                    }

                    Picker(strings.chartPalette, selection: chartPaletteBinding) {
                        ForEach(ChartPalette.allCases) { palette in
                            Text(strings.chartPaletteTitle(palette)).tag(palette)
                        }
                    }

                    HStack(spacing: 7) {
                        Text(strings.preview)

                        Spacer()

                        ForEach(
                            Array(settings.chartPalette.colors.enumerated()),
                            id: \.offset
                        ) { _, color in
                            Circle()
                                .fill(color)
                                .frame(width: 18, height: 18)
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            settings.refreshLoginItemStatus()
        }
    }

    private var languageBinding: Binding<AppLanguage> {
        Binding(
            get: { settings.language },
            set: { settings.language = $0 }
        )
    }

    private var panelThemeBinding: Binding<PanelTheme> {
        Binding(
            get: { settings.panelTheme },
            set: { settings.panelTheme = $0 }
        )
    }

    private var chartPaletteBinding: Binding<ChartPalette> {
        Binding(
            get: { settings.chartPalette },
            set: { settings.chartPalette = $0 }
        )
    }
}

//
//  ActivitySummaryView.swift
//  DayTrace
//
//  Created by Codex on 2026/8/16.
//

import Charts
import SwiftUI

struct ActivitySummaryView: View {
    let summary: DailyActivitySummary
    let settings: DayTraceSettings

    @State private var chartKind: SummaryChartKind = .pie
    @State private var isChromeTitlesExpanded = false

    private var strings: AppStrings {
        AppStrings(language: settings.language)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            periodPicker
            dateNavigation

            if summary.errorMessage != nil {
                ContentUnavailableView(
                    strings.activityDataUnavailable,
                    systemImage: "externaldrive.badge.exclamationmark",
                    description: Text(strings.activityDataUnavailableDescription)
                )
                .frame(height: 230)
            } else {
                if summary.selectedPeriod == .day {
                    chartPicker
                }
                chart
                chartLegend
                applicationRanking
            }
        }
        .onAppear {
            summary.reload()
        }
        .onReceive(
            NotificationCenter.default.publisher(for: .activitySamplesDidFlush)
        ) { _ in
            summary.reload()
        }
        .onDisappear {
            isChromeTitlesExpanded = false
        }
    }

    private var periodPicker: some View {
        Picker(
            strings.period,
            selection: Binding(
                get: { summary.selectedPeriod },
                set: { summary.select(period: $0) }
            )
        ) {
            ForEach(ActivitySummaryPeriod.allCases) { period in
                Text(strings.periodTitle(period)).tag(period)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }

    private var dateNavigation: some View {
        HStack(spacing: 10) {
            Button {
                summary.moveSelection(by: -1)
            } label: {
                Image(systemName: "chevron.left")
            }
            .buttonStyle(.plain)
            .accessibilityLabel(strings.previousPeriod(summary.selectedPeriod))

            VStack(spacing: 2) {
                Text(rangeTitle)
                    .font(.headline)

                Text(strings.activeSummary(summary.totalActiveDuration))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)

            DatePicker(
                strings.selectDate,
                selection: Binding(
                    get: { summary.selectedDate },
                    set: { summary.select(date: $0) }
                ),
                in: ...Date(),
                displayedComponents: .date
            )
            .labelsHidden()
            .fixedSize()

            Button {
                summary.moveSelection(by: 1)
            } label: {
                Image(systemName: "chevron.right")
            }
            .buttonStyle(.plain)
            .disabled(!summary.canMoveForward)
            .accessibilityLabel(strings.nextPeriod(summary.selectedPeriod))

            Button {
                summary.reload()
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(.plain)
            .accessibilityLabel(strings.refreshActivitySummary)
        }
    }

    private var chartPicker: some View {
        Picker(strings.chart, selection: $chartKind) {
            ForEach(SummaryChartKind.allCases) { kind in
                Label(chartTitle(kind), systemImage: kind.systemImage)
                    .tag(kind)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }

    @ViewBuilder
    private var chart: some View {
        ZStack {
            if summary.selectedPeriod != .day {
                pieChart
            } else {
                switch chartKind {
                case .pie:
                    pieChart
                case .bar:
                    timelineChart
                }
            }

            if summary.isLoading {
                ProgressView()
                    .controlSize(.small)
            }
        }
        .animation(.default, value: chartKind)
    }

    private var pieChart: some View {
        HStack(spacing: 22) {
            ZStack(alignment: .top) {
                if summary.selectedPeriod == .day {
                    Chart(summary.timelineSegments) { segment in
                        SectorMark(
                            angle: .value(
                                strings.duration,
                                segment.end.timeIntervalSince(segment.start)
                            ),
                            innerRadius: .ratio(0.58)
                        )
                        .foregroundStyle(activityColor(for: segment.categoryID))
                    }
                    .accessibilityLabel(strings.activityClockAccessibility)
                } else {
                    Chart(summary.pieSlices) { slice in
                        SectorMark(
                            angle: .value(strings.duration, slice.duration),
                            innerRadius: .ratio(0.58),
                            angularInset: 1
                        )
                        .cornerRadius(2)
                        .foregroundStyle(activityColor(for: slice.id))
                    }
                    .accessibilityLabel(strings.activityShareAccessibility)
                }

            }
            .frame(width: 190, height: 190)

            VStack(alignment: .leading, spacing: 5) {
                Text(
                    summary.selectedPeriod == .day
                        ? strings.twentyFourHourClock
                        : strings.periodShare
                )
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(strings.durationText(summary.totalActiveDuration))
                    .font(.title3.bold().monospacedDigit())

                Text(strings.activeTime)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: 200)
    }

    private var timelineChart: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(strings.activityTimeline)
                .font(.caption)
                .foregroundStyle(.secondary)

            Chart(summary.timelineSegments) { segment in
                RectangleMark(
                    xStart: .value(strings.start, segment.start),
                    xEnd: .value(strings.end, segment.end)
                )
                .foregroundStyle(activityColor(for: segment.categoryID))
                .accessibilityLabel(
                    strings.categoryName(
                        categoryID: segment.categoryID,
                        fallback: segment.categoryName
                    )
                )
                .accessibilityValue(
                    strings.timeRange(from: segment.start, to: segment.end)
                )
            }
            .chartXScale(
                domain: summary.displayedInterval.start...summary.displayedInterval.end,
                range: .plotDimension(startPadding: 0, endPadding: 0)
            )
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .chartPlotStyle { plotArea in
                plotArea
                    .frame(height: 52)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay {
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(.separator.opacity(0.55), lineWidth: 1)
                    }
            }
            .frame(height: 52)

            HStack {
                ForEach([0, 6, 12, 18, 24], id: \.self) { hour in
                    Text("\(hour)")
                        .font(.caption2.monospacedDigit())

                    if hour != 24 {
                        Spacer()
                    }
                }
            }
            .foregroundStyle(.secondary)
        }
        .frame(height: 200, alignment: .center)
        .accessibilityLabel(strings.timelineAccessibility)
    }

    private var chartLegend: some View {
        LazyVGrid(
            columns: [GridItem(.flexible()), GridItem(.flexible())],
            alignment: .leading,
            spacing: 7
        ) {
            ForEach(summary.legendItems) { item in
                HStack(spacing: 6) {
                    Circle()
                        .fill(activityColor(for: item.id))
                        .frame(width: 8, height: 8)

                    Text(
                        strings.categoryName(
                            categoryID: item.id,
                            fallback: item.name
                        )
                    )
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    Text(strings.durationText(item.duration))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .font(.caption)
            }
        }
    }

    private var applicationRanking: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(strings.applications)
                    .font(.headline)

                Spacer()

                Text(strings.activeDuration)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if summary.applicationActivities.isEmpty {
                Text(strings.noRecordedActivity)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 14)
            } else {
                ForEach(
                    Array(summary.applicationActivities.enumerated()),
                    id: \.element.id
                ) { index, activity in
                    applicationRankingRow(index: index, activity: activity)
                }
            }
        }
    }

    @ViewBuilder
    private func applicationRankingRow(
        index: Int,
        activity: ApplicationActivity
    ) -> some View {
        if activity.bundleIdentifier == ChromeTitleMonitor.chromeBundleIdentifier {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isChromeTitlesExpanded.toggle()
                }
            } label: {
                applicationRow(
                    index: index,
                    activity: activity,
                    showsDisclosureIndicator: true
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(strings.chromeTitleStatistics)
            .accessibilityValue(
                isChromeTitlesExpanded ? strings.expanded : strings.collapsed
            )

            if isChromeTitlesExpanded {
                chromeTitleRanking
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        } else {
            applicationRow(
                index: index,
                activity: activity,
                showsDisclosureIndicator: false
            )
        }
    }

    private func applicationRow(
        index: Int,
        activity: ApplicationActivity,
        showsDisclosureIndicator: Bool
    ) -> some View {
        HStack(spacing: 10) {
            Text("\(index + 1)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 20, alignment: .trailing)

            Circle()
                .fill(activityColor(for: activity.id))
                .frame(width: 9, height: 9)

            VStack(alignment: .leading, spacing: 1) {
                Text(strings.applicationName(activity.applicationName))
                    .lineLimit(1)

                if let bundleIdentifier = activity.bundleIdentifier {
                    Text(bundleIdentifier)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
            }

            if showsDisclosureIndicator {
                Image(
                    systemName: isChromeTitlesExpanded
                        ? "chevron.down"
                        : "chevron.right"
                )
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            }

            Spacer()

            Text(strings.durationText(activity.duration))
                .monospacedDigit()
        }
        .font(.callout)
        .contentShape(Rectangle())
    }

    private var chromeTitleRanking: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(strings.webTitlesTopFive)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            if summary.chromeTitleActivities.isEmpty {
                Text(strings.noChromeTitles)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 4)
            } else {
                ForEach(
                    Array(summary.chromeTitleActivities.enumerated()),
                    id: \.element.id
                ) { index, activity in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(index + 1)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.tertiary)
                            .frame(width: 12, alignment: .trailing)

                        Text(activity.title)
                            .font(.caption)
                            .lineLimit(2)

                        Spacer(minLength: 8)

                        Text(strings.durationText(activity.duration))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(.leading, 49)
        .padding(.trailing, 4)
        .padding(.vertical, 6)
    }

    private var rangeTitle: String {
        strings.rangeTitle(
            period: summary.selectedPeriod,
            interval: summary.displayedInterval
        )
    }

    private var orderedApplicationIDs: [String] {
        summary.applicationActivities.map(\.id)
    }

    private func activityColor(for categoryID: String) -> Color {
        AppColorSystem.activityColor(
            for: categoryID,
            orderedApplicationIDs: orderedApplicationIDs,
            palette: settings.chartPalette
        )
    }

    private func chartTitle(_ kind: SummaryChartKind) -> String {
        switch kind {
        case .pie:
            strings.pie
        case .bar:
            strings.bar
        }
    }
}

private enum SummaryChartKind: String, CaseIterable, Identifiable {
    case pie
    case bar

    var id: Self { self }

    var systemImage: String {
        switch self {
        case .pie:
            "chart.pie"
        case .bar:
            "chart.bar"
        }
    }
}

//
//  AppLocalization.swift
//  DayTrace
//
//  Created by Codex on 2026/8/17.
//

import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case english
    case simplifiedChinese

    var id: Self { self }

    var locale: Locale {
        switch self {
        case .english:
            Locale(identifier: "en")
        case .simplifiedChinese:
            Locale(identifier: "zh-Hans")
        }
    }

    static var defaultLanguage: AppLanguage {
        let preferredLanguage = Locale.preferredLanguages.first ?? "en"
        return preferredLanguage.hasPrefix("zh") ? .simplifiedChinese : .english
    }
}

struct AppStrings {
    let language: AppLanguage

    private func text(_ english: String, _ chinese: String) -> String {
        language == .simplifiedChinese ? chinese : english
    }

    var settings: String { text("Settings", "设置") }
    var openSettings: String { text("Open settings", "打开设置") }
    var quitDayTrace: String { text("Quit DayTrace", "退出 DayTrace") }
    var done: String { text("Done", "完成") }
    var general: String { text("General", "通用") }
    var languageLabel: String { text("Language", "语言") }
    var launchAtLogin: String {
        text("Launch DayTrace at login", "登录时启动 DayTrace")
    }
    var loginItemApprovalRequired: String {
        text(
            "Approval is required in System Settings.",
            "需要在系统设置中批准。"
        )
    }
    var openLoginItems: String { text("Open Login Items", "打开登录项") }
    var loginItemUpdateFailed: String {
        text(
            "Unable to update the login item setting.",
            "无法更新登录项设置。"
        )
    }
    var appearance: String { text("Appearance", "外观") }
    var panelColor: String { text("Panel color", "面板颜色") }
    var chartPalette: String { text("Chart palette", "图表配色") }
    var preview: String { text("Preview", "预览") }

    var period: String { text("Period", "统计周期") }
    var selectDate: String { text("Select date", "选择日期") }
    var refreshActivitySummary: String {
        text("Refresh activity summary", "刷新活动统计")
    }
    var activityDataUnavailable: String {
        text("Activity Data Unavailable", "活动数据不可用")
    }
    var activityDataUnavailableDescription: String {
        text(
            "The local activity database could not be read.",
            "无法读取本地活动数据库。"
        )
    }
    var chart: String { text("Chart", "图表") }
    var pie: String { text("Pie", "饼图") }
    var bar: String { text("Bar", "时间条") }
    var duration: String { text("Duration", "时长") }
    var start: String { text("Start", "开始") }
    var end: String { text("End", "结束") }
    var twentyFourHourClock: String { text("24-hour clock", "24 小时时钟") }
    var periodShare: String { text("Period share", "周期占比") }
    var activeTime: String { text("Active time", "活跃时长") }
    var activityTimeline: String { text("Activity timeline", "活动时间线") }
    var activityClockAccessibility: String {
        text("24-hour activity clock", "24 小时活动时钟")
    }
    var activityShareAccessibility: String {
        text("Activity share chart", "活动占比图")
    }
    var timelineAccessibility: String {
        text(
            "Activity timeline from 0 to 24 hours",
            "从 0 点到 24 点的活动时间线"
        )
    }
    var applications: String { text("Applications", "应用") }
    var activeDuration: String { text("Active duration", "活跃时长") }
    var noRecordedActivity: String {
        text(
            "No recorded activity in this period.",
            "该时间范围内没有活动记录。"
        )
    }
    var chromeTitleStatistics: String {
        text("Google Chrome web title statistics", "Google Chrome 网页标题统计")
    }
    var expanded: String { text("Expanded", "已展开") }
    var collapsed: String { text("Collapsed", "已折叠") }
    var webTitlesTopFive: String { text("Web titles · Top 5", "网页标题 · 前 5 名") }
    var noChromeTitles: String {
        text(
            "No Chrome titles recorded in this period.",
            "该时间范围内没有 Chrome 标题记录。"
        )
    }
    var unavailable: String { text("Unavailable", "不可用") }
    var other: String { text("Other", "其他") }
    var inactive: String { text("Inactive / No data", "未活动 / 无数据") }

    func languageTitle(_ option: AppLanguage) -> String {
        switch option {
        case .english:
            text("English", "英文")
        case .simplifiedChinese:
            text("Chinese (Simplified)", "简体中文")
        }
    }

    func periodTitle(_ period: ActivitySummaryPeriod) -> String {
        switch period {
        case .day:
            text("Day", "日")
        case .week:
            text("Week", "周")
        case .month:
            text("Month", "月")
        case .year:
            text("Year", "年")
        }
    }

    func previousPeriod(_ period: ActivitySummaryPeriod) -> String {
        text(
            "Previous \(periodTitle(period))",
            "上一个\(periodTitle(period))"
        )
    }

    func nextPeriod(_ period: ActivitySummaryPeriod) -> String {
        text(
            "Next \(periodTitle(period))",
            "下一个\(periodTitle(period))"
        )
    }

    func panelThemeTitle(_ theme: PanelTheme) -> String {
        switch theme {
        case .system:
            text("Follow System", "跟随系统")
        case .light:
            text("White", "白色")
        case .dark:
            text("Black", "黑色")
        }
    }

    func chartPaletteTitle(_ palette: ChartPalette) -> String {
        switch palette {
        case .macaron:
            text("Macaron", "马卡龙")
        case .dunhuang:
            text("Dunhuang", "敦煌")
        case .dopamine:
            text("Dopamine", "多巴胺")
        case .mondrian:
            text("Mondrian", "蒙德里安")
        case .memphis:
            text("Memphis", "孟菲斯")
        case .highSaturation:
            text("High Saturation", "高饱和")
        }
    }

    func activeSummary(_ duration: TimeInterval) -> String {
        text(
            "\(durationText(duration)) active",
            "活跃 \(durationText(duration))"
        )
    }

    func durationText(_ duration: TimeInterval) -> String {
        let totalSeconds = max(0, Int(duration.rounded()))
        let hours = totalSeconds / 3_600
        let minutes = (totalSeconds % 3_600) / 60
        let seconds = totalSeconds % 60

        if hours > 0 {
            return text(
                "\(hours)h \(minutes)m",
                "\(hours)小时 \(minutes)分钟"
            )
        }
        if minutes > 0 {
            return text(
                "\(minutes)m \(seconds)s",
                "\(minutes)分钟 \(seconds)秒"
            )
        }
        return text("\(seconds)s", "\(seconds)秒")
    }

    func rangeTitle(
        period: ActivitySummaryPeriod,
        interval: DateInterval
    ) -> String {
        switch period {
        case .day:
            formattedDate(interval.start, template: "yMMMMd")
        case .week:
            formattedDate(interval.start, template: "MMMd")
                + " – "
                + formattedDate(
                    interval.end.addingTimeInterval(-1),
                    template: "yMMMd"
                )
        case .month:
            formattedDate(interval.start, template: "yMMMM")
        case .year:
            formattedDate(interval.start, template: "y")
        }
    }

    func timeRange(from start: Date, to end: Date) -> String {
        text(
            "\(formattedTime(start)) to \(formattedTime(end))",
            "\(formattedTime(start)) 至 \(formattedTime(end))"
        )
    }

    func categoryName(categoryID: String, fallback: String) -> String {
        switch categoryID {
        case DailyActivitySummary.inactiveCategoryID:
            inactive
        case DailyActivitySummary.otherCategoryID:
            other
        default:
            applicationName(fallback)
        }
    }

    func applicationName(_ name: String) -> String {
        name == "Unavailable" ? unavailable : name
    }

    private func formattedDate(_ date: Date, template: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = language.locale
        formatter.calendar = .autoupdatingCurrent
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: date)
    }

    private func formattedTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = language.locale
        formatter.calendar = .autoupdatingCurrent
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter.string(from: date)
    }
}

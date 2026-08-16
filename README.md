# DayTrace

English | [简体中文](README_CN.md)

DayTrace is a lightweight, native macOS menu-bar activity tracker. It records the current foreground application once per second and uses a local SQLite database to generate daily, weekly, monthly, and yearly activity summaries.

The project is built with SwiftUI and system frameworks. It has no third-party dependencies and does not upload activity data.

## Features

- Switch between English and Simplified Chinese instantly in Settings.
- Use SwiftUI `MenuBarExtra` for a menu-bar entry and a window-style panel.
- Monitor foreground application changes with `NSWorkspace.didActivateApplicationNotification` instead of continuously polling application state.
- Create one activity sample per second and keep samples in an in-memory buffer.
- Flush buffered samples to SQLite every 30 seconds in a single transaction.
- Flush immediately when DayTrace quits or the Mac goes to sleep.
- Read the current Chrome window title through the macOS Accessibility API while Chrome is in the foreground.
- View application activity summaries by day, week, month, or year.
- View a 24-hour pie chart or continuous activity timeline for a selected day.
- Expand Chrome in the application ranking to view the five most active web titles in the selected period.
- Configure launch at login, panel appearance, and chart palettes.

## Requirements

- macOS 14.0 or later
- Xcode
- Swift 5

## Running the Project

Open `DayTrace.xcodeproj` in Xcode, select the `DayTrace` scheme, and run the app.

You can also build it from the project root:

```bash
xcodebuild \
  -project DayTrace.xcodeproj \
  -scheme DayTrace \
  -configuration Debug \
  -sdk macosx \
  CODE_SIGNING_ALLOWED=NO \
  build
```

When running, DayTrace appears in the macOS menu bar and does not open a conventional main window.

## Accessibility Permission

Accessibility permission is required only for reading Chrome's current tab title. Foreground application monitoring and regular activity recording do not require this permission.

If Chrome titles are not being recorded, open:

`System Settings → Privacy & Security → Accessibility`

Make sure DayTrace is allowed to control your computer. DayTrace does not use AppleScript or a Chrome extension, and it does not read URLs, background tabs, or window titles from other applications.

## SQLite Database

The database is stored at:

```text
~/Library/Application Support/DayTrace/activity.sqlite3
```

You can inspect it with the `sqlite3` command included with macOS:

```bash
sqlite3 "$HOME/Library/Application Support/DayTrace/activity.sqlite3"
```

Enable column headers and tabular output in the SQLite shell:

```sql
.headers on
.mode column
```

View the 20 most recent samples:

```sql
SELECT
    datetime(timestamp, 'unixepoch', 'localtime') AS recordedAt,
    applicationName,
    bundleIdentifier,
    chromeTitle,
    isIdle
FROM activity_samples
ORDER BY timestamp DESC
LIMIT 20;
```

View today's active duration by application:

```sql
SELECT
    applicationName,
    bundleIdentifier,
    COUNT(*) AS activeSeconds
FROM activity_samples
WHERE date(timestamp, 'unixepoch', 'localtime') = date('now', 'localtime')
  AND isIdle = 0
GROUP BY applicationName, bundleIdentifier
ORDER BY activeSeconds DESC;
```

View today's most active Chrome web titles:

```sql
SELECT
    chromeTitle,
    COUNT(*) AS activeSeconds
FROM activity_samples
WHERE date(timestamp, 'unixepoch', 'localtime') = date('now', 'localtime')
  AND bundleIdentifier = 'com.google.Chrome'
  AND isIdle = 0
  AND chromeTitle IS NOT NULL
GROUP BY chromeTitle
ORDER BY activeSeconds DESC
LIMIT 5;
```

Each row represents exactly one second, and `timestamp` is stored as a Unix timestamp. `chromeTitle` is written only when Google Chrome is in the foreground and Accessibility permission is available.

## Project Structure

- `DayTraceApp.swift`: Application entry point, service lifecycle, and `MenuBarExtra`.
- `ActivityMonitor.swift`: Monitors the current foreground application.
- `ChromeTitleMonitor.swift`: Reads Chrome's current window title.
- `ActivityRecorder.swift`: Handles sampling, buffering, and SQLite writes.
- `DailyActivitySummary.swift`: Reads and aggregates activity data from SQLite.
- `ActivitySummaryView.swift`: Displays charts and application rankings.
- `DayTraceSettings.swift`: Manages settings, persistence, and launch at login.
- `AppColorSystem.swift`: Centralizes panel themes and chart palettes.
- `AppLocalization.swift`: Centralizes English and Simplified Chinese interface text.

## Current Limitations

- `IdleMonitor` has not been implemented yet, so recorded `isIdle` values are always `false`.
- Activity summaries are calculated when read and are not stored separately.
- If the app crashes, the most recent samples still in memory may be lost.
- Chrome titles come from the focused window's AX Title and do not include URLs.

## Privacy

All activity data remains in the local SQLite database. DayTrace does not include uploads, activity classification, AI analysis, or remote analytics.

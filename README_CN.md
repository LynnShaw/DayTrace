# DayTrace

[English](README.md) | 简体中文

DayTrace 是一个轻量、原生的 macOS 菜单栏活动记录应用。它按秒记录当前前台应用，并使用本地 SQLite 数据生成日、周、月和年维度的活动统计。

项目使用 SwiftUI 和系统框架实现，不包含第三方依赖，也不会上传活动数据。

## 功能

- 支持简体中文和英文界面，可在设置中即时切换
- 使用 SwiftUI `MenuBarExtra` 提供菜单栏入口和窗口式面板。
- 使用 `NSWorkspace.didActivateApplicationNotification` 监听前台应用变化，不持续轮询应用状态。
- 每秒生成一条活动样本，并在内存中缓冲。
- 每 30 秒使用单个事务批量写入 SQLite。
- 应用退出或 Mac 进入睡眠时立即刷新缓冲区。
- Chrome 位于前台时，通过 macOS Accessibility API 读取当前窗口标题。
- 支持日、周、月、年维度的应用活跃时长统计。
- 日维度支持 24 小时饼图和连续时间条。
- 点击 Chrome 排名可以展开当前时间范围内时长最高的 5 个网页标题。
- 支持开机启动、面板明暗模式和统计图配色设置。

## 系统要求

- macOS 14.0 或更高版本
- Xcode
- Swift 5

## 运行项目

使用 Xcode 打开 `DayTrace.xcodeproj`，选择 `DayTrace` Scheme 后运行。

也可以在项目根目录执行命令行构建：

```bash
xcodebuild \
  -project DayTrace.xcodeproj \
  -scheme DayTrace \
  -configuration Debug \
  -sdk macosx \
  CODE_SIGNING_ALLOWED=NO \
  build
```

运行后，DayTrace 会显示在 macOS 菜单栏中，不提供常规主窗口。

## Accessibility 权限

只有读取 Chrome 当前标签标题需要 Accessibility 权限。前台应用监听和普通活动记录不依赖此权限。

如果 Chrome 标题没有被记录，请前往：

`系统设置 → 隐私与安全性 → 辅助功能`

确认 DayTrace 已被允许控制电脑。应用不会使用 AppleScript、Chrome 扩展，也不会读取 URL、后台标签页或其他应用的窗口标题。

## SQLite 数据库

数据库保存在：

```text
~/Library/Application Support/DayTrace/activity.sqlite3
```

可以使用 macOS 自带的 `sqlite3` 查看：

```bash
sqlite3 "$HOME/Library/Application Support/DayTrace/activity.sqlite3"
```

进入 SQLite 命令行后，可以启用表格显示：

```sql
.headers on
.mode column
```

查看最近 20 条样本：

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

查看今天各应用的活跃时长：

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

查看今天使用时间最高的 Chrome 网页标题：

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

每行代表一秒，时间列存储 Unix timestamp。`chromeTitle` 只会在 Google Chrome 位于前台并且 Accessibility 权限可用时写入。

## 代码结构

- `DayTraceApp.swift`：应用入口、服务生命周期和 `MenuBarExtra`。
- `ActivityMonitor.swift`：监听当前前台应用。
- `ChromeTitleMonitor.swift`：读取 Chrome 当前窗口标题。
- `ActivityRecorder.swift`：采样、内存缓冲和 SQLite 写入。
- `DailyActivitySummary.swift`：从 SQLite 读取并聚合统计数据。
- `ActivitySummaryView.swift`：统计图表和应用排名界面。
- `DayTraceSettings.swift`：设置状态、持久化和开机启动管理。
- `AppColorSystem.swift`：面板主题和统计图配色。

## 当前限制

- `IdleMonitor` 尚未实现，目前写入的 `isIdle` 始终为 `false`。
- 活动统计在读取时计算，没有额外保存汇总数据。
- 如果应用崩溃，尚未写入 SQLite 的最近一批缓冲样本可能丢失。
- Chrome 标题来自当前聚焦窗口的 AX Title，不包含 URL。

## 隐私

所有活动数据仅保存在本机 SQLite 数据库中。项目不包含上传、活动分类、AI 分析或远程统计功能。

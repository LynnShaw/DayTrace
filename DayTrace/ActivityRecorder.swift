//
//  ActivityRecorder.swift
//  DayTrace
//
//  Created by Codex on 2026/8/16.
//

import AppKit
import Foundation
import SQLite3

extension Notification.Name {
    static let activitySamplesDidFlush = Notification.Name(
        "DayTrace.activitySamplesDidFlush"
    )
}

struct ActivitySample {
    let timestamp: Date
    let applicationName: String
    let bundleIdentifier: String?
    let chromeTitle: String?
    let isIdle: Bool
}

@MainActor
final class ActivityRecorder: NSObject {
    private static let sqliteTransient = unsafeBitCast(
        -1,
        to: sqlite3_destructor_type.self
    )

    private let activityMonitor: ActivityMonitor
    private let chromeTitleMonitor: ChromeTitleMonitor
    private let isIdleProvider: () -> Bool
    private let workspace: NSWorkspace

    private var sampleBuffer: [ActivitySample] = []
    private var samplingTimer: Timer?
    private var flushTimer: Timer?
    private var database: OpaquePointer?

    init(
        activityMonitor: ActivityMonitor,
        chromeTitleMonitor: ChromeTitleMonitor,
        workspace: NSWorkspace = .shared,
        isIdleProvider: @escaping () -> Bool
    ) {
        self.activityMonitor = activityMonitor
        self.chromeTitleMonitor = chromeTitleMonitor
        self.workspace = workspace
        self.isIdleProvider = isIdleProvider

        super.init()

        openDatabase()
        registerLifecycleNotifications()
        startTimers()
    }

    deinit {
        samplingTimer?.invalidate()
        flushTimer?.invalidate()
        NotificationCenter.default.removeObserver(self)
        workspace.notificationCenter.removeObserver(self)

        if let database {
            sqlite3_close(database)
        }
    }

    private func openDatabase() {
        do {
            let applicationSupportURL = try FileManager.default.url(
                for: .applicationSupportDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )
            let dayTraceDirectory = applicationSupportURL.appendingPathComponent(
                "DayTrace",
                isDirectory: true
            )
            try FileManager.default.createDirectory(
                at: dayTraceDirectory,
                withIntermediateDirectories: true
            )

            let databaseURL = dayTraceDirectory.appendingPathComponent(
                "activity.sqlite3",
                isDirectory: false
            )
            var openedDatabase: OpaquePointer?
            let openResult = sqlite3_open_v2(
                databaseURL.path,
                &openedDatabase,
                SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX,
                nil
            )

            guard openResult == SQLITE_OK, let openedDatabase else {
                if let openedDatabase {
                    sqlite3_close(openedDatabase)
                }
                NSLog("ActivityRecorder: unable to open the SQLite database")
                return
            }

            database = openedDatabase
            sqlite3_busy_timeout(openedDatabase, 2_000)

            let createTableSQL = """
                CREATE TABLE IF NOT EXISTS activity_samples (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    timestamp REAL NOT NULL,
                    applicationName TEXT NOT NULL,
                    bundleIdentifier TEXT,
                    chromeTitle TEXT,
                    isIdle INTEGER NOT NULL
                );
                """

            guard execute(createTableSQL) else {
                sqlite3_close(openedDatabase)
                database = nil
                return
            }

            execute(
                "CREATE INDEX IF NOT EXISTS activity_samples_timestamp "
                    + "ON activity_samples(timestamp);"
            )
        } catch {
            NSLog("ActivityRecorder: unable to prepare database directory: \(error)")
        }
    }

    private func registerLifecycleNotifications() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(flushForLifecycleEvent(_:)),
            name: NSApplication.willTerminateNotification,
            object: nil
        )
        workspace.notificationCenter.addObserver(
            self,
            selector: #selector(flushForLifecycleEvent(_:)),
            name: NSWorkspace.willSleepNotification,
            object: workspace
        )
    }

    private func startTimers() {
        let samplingTimer = Timer(
            timeInterval: 1,
            target: self,
            selector: #selector(recordSample(_:)),
            userInfo: nil,
            repeats: true
        )
        let flushTimer = Timer(
            timeInterval: 30,
            target: self,
            selector: #selector(flushOnSchedule(_:)),
            userInfo: nil,
            repeats: true
        )

        self.samplingTimer = samplingTimer
        self.flushTimer = flushTimer
        RunLoop.main.add(samplingTimer, forMode: .common)
        RunLoop.main.add(flushTimer, forMode: .common)
    }

    @objc private func recordSample(_ timer: Timer) {
        let isChromeForeground = activityMonitor.bundleIdentifier
            == ChromeTitleMonitor.chromeBundleIdentifier
        let sample = ActivitySample(
            timestamp: Date(),
            applicationName: activityMonitor.applicationName,
            bundleIdentifier: activityMonitor.bundleIdentifier,
            chromeTitle: isChromeForeground ? chromeTitleMonitor.currentChromeTitle : nil,
            isIdle: isIdleProvider()
        )

        sampleBuffer.append(sample)
    }

    @objc private func flushOnSchedule(_ timer: Timer) {
        if flushBuffer() {
            NotificationCenter.default.post(name: .activitySamplesDidFlush, object: self)
        }
    }

    @objc private func flushForLifecycleEvent(_ notification: Notification) {
        let didFlush = flushBuffer()
        if didFlush, notification.name != NSApplication.willTerminateNotification {
            NotificationCenter.default.post(name: .activitySamplesDidFlush, object: self)
        }
    }

    @discardableResult
    private func flushBuffer() -> Bool {
        guard let database, !sampleBuffer.isEmpty else {
            return false
        }

        let samplesToFlush = sampleBuffer
        guard execute("BEGIN IMMEDIATE TRANSACTION;") else {
            return false
        }

        let insertSQL = """
            INSERT INTO activity_samples (
                timestamp,
                applicationName,
                bundleIdentifier,
                chromeTitle,
                isIdle
            ) VALUES (?, ?, ?, ?, ?);
            """
        var statement: OpaquePointer?

        guard sqlite3_prepare_v2(database, insertSQL, -1, &statement, nil) == SQLITE_OK,
              let statement
        else {
            logDatabaseError("unable to prepare sample insert")
            execute("ROLLBACK;")
            return false
        }
        defer {
            sqlite3_finalize(statement)
        }

        for sample in samplesToFlush {
            sqlite3_reset(statement)
            sqlite3_clear_bindings(statement)

            guard sqlite3_bind_double(
                statement,
                1,
                sample.timestamp.timeIntervalSince1970
            ) == SQLITE_OK,
                bind(sample.applicationName, at: 2, in: statement),
                bind(sample.bundleIdentifier, at: 3, in: statement),
                bind(sample.chromeTitle, at: 4, in: statement),
                sqlite3_bind_int(statement, 5, sample.isIdle ? 1 : 0) == SQLITE_OK,
                sqlite3_step(statement) == SQLITE_DONE
            else {
                logDatabaseError("unable to insert activity sample")
                execute("ROLLBACK;")
                return false
            }
        }

        guard execute("COMMIT;") else {
            execute("ROLLBACK;")
            return false
        }

        sampleBuffer.removeFirst(samplesToFlush.count)
        return true
    }

    private func bind(
        _ value: String?,
        at index: Int32,
        in statement: OpaquePointer
    ) -> Bool {
        guard let value else {
            return sqlite3_bind_null(statement, index) == SQLITE_OK
        }

        return value.withCString { characters in
            sqlite3_bind_text(
                statement,
                index,
                characters,
                -1,
                Self.sqliteTransient
            ) == SQLITE_OK
        }
    }

    @discardableResult
    private func execute(_ sql: String) -> Bool {
        guard let database else {
            return false
        }

        let result = sqlite3_exec(database, sql, nil, nil, nil)
        guard result == SQLITE_OK else {
            logDatabaseError("unable to execute SQLite statement")
            return false
        }

        return true
    }

    private func logDatabaseError(_ context: String) {
        let message = database
            .flatMap(sqlite3_errmsg)
            .map(String.init(cString:))
            ?? "Unknown SQLite error"
        NSLog("ActivityRecorder: \(context): \(message)")
    }
}

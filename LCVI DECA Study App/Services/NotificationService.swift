//
//  NotificationService.swift
//  LCVI DECA Study App
//
//  Local reminders only; no server, no account, no network.
//

import Combine
import Foundation
import UserNotifications

enum NotificationAuthState: Equatable {
    case notDetermined
    case authorized
    case provisional
    case denied
}

@MainActor
final class NotificationService: ObservableObject {
    static let dailyReminderID = "deca.daily.reminder"

    @Published private(set) var authState: NotificationAuthState = .notDetermined

    private let center = UNUserNotificationCenter.current()

    func refreshAuthorization() async {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .ephemeral:  authState = .authorized
        case .provisional:             authState = .provisional
        case .denied:                  authState = .denied
        default:                       authState = .notDetermined
        }
    }

    /// Requests permission. Callers must explain the benefit first.
    @discardableResult
    func requestAuthorization() async -> Bool {
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            await refreshAuthorization()
            return granted
        } catch {
            await refreshAuthorization()
            return false
        }
    }

    // MARK: - The daily reminder
    //
    // A repeating trigger cannot skip one day, so "skipped on days you've
    // already met your goal" is one request per day instead: a window of
    // dated one-offs, re-planned on launch, on every return to the app, when
    // the day's goal is met and whenever a reminder setting changes. 1.0 used
    // a repeating request and, to skip a day, swapped it for a single one-off
    // that nothing ever swapped back, so reminders could stop for good.

    /// Days queued at a time. A student who stops opening the app is still
    /// reminded for four weeks; iOS keeps up to 64 per app.
    static let reminderWindowDays = 28

    /// Every identifier the reminder has used: 1.0's repeating request, its
    /// `.tomorrow` stand-in, and one per day of the window, with room for a
    /// longer window later. Removed by id so nothing else pending is touched.
    private static var reminderIDs: [String] {
        var ids = [dailyReminderID, dailyReminderID + ".tomorrow"]
        for index in 0..<64 { ids.append("\(dailyReminderID).\(index)") }
        return ids
    }

    /// The days and wording queued now, so a sync that would queue the same
    /// again does no work. Cleared whenever the queue is.
    private var scheduledPlan: String?
    /// Bumped by every plan and every cancel, so a plan still adding its
    /// requests stops as soon as a newer one has started.
    private var generation = 0

    /// Queues a reminder for each of the next `reminderWindowDays` days,
    /// starting today unless the goal is already met or the time has passed.
    func scheduleDailyReminders(hour: Int,
                                minute: Int,
                                goal: Int,
                                style: ReminderStyle,
                                skipToday: Bool,
                                competition: Date? = nil,
                                stage: CompetitionStage = .regionals,
                                now: Date = Date()) async {
        guard authState == .authorized || authState == .provisional else {
            cancelDailyReminder()
            return
        }

        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        let todayFire = cal.date(bySettingHour: hour, minute: minute, second: 0, of: today)
        let startsToday = !skipToday && (todayFire.map { $0 > now } ?? false)
        let offset = startsToday ? 0 : 1
        var days: [Date] = []
        for index in 0..<Self.reminderWindowDays {
            if let day = cal.date(byAdding: .day, value: index + offset, to: today) { days.append(day) }
        }
        let firstDay = days.first?.timeIntervalSinceReferenceDate ?? 0
        // The date is part of the plan: it is in the wording, so moving it has
        // to queue the reminders again.
        let competitionDay = competition.map { cal.startOfDay(for: $0) }
        let plan = "\(hour):\(minute)|\(goal)|\(style.rawValue)|\(firstDay)"
            + "|\(competitionDay?.timeIntervalSinceReferenceDate ?? 0)|\(stage.rawValue)"
        guard plan != scheduledPlan else { return }

        center.removePendingNotificationRequests(withIdentifiers: Self.reminderIDs)
        scheduledPlan = plan
        generation += 1
        let current = generation

        for (index, day) in days.enumerated() {
            let daysTo = competitionDay.flatMap { cal.dateComponents([.day], from: day, to: $0).day }
            // Nobody needs telling to practise on the day itself.
            if daysTo == 0 { continue }
            let content = UNMutableNotificationContent()
            content.title = "Daily practice"
            content.body = style.body(goal: goal, on: day, daysTo: daysTo, stage: stage)
            content.sound = .default
            content.threadIdentifier = "deca-daily"

            var components = cal.dateComponents([.year, .month, .day], from: day)
            components.hour = hour
            components.minute = minute
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(identifier: "\(Self.dailyReminderID).\(index)",
                                                content: content,
                                                trigger: trigger)
            try? await center.add(request)
            guard generation == current else { return }
        }
    }

    func cancelDailyReminder() {
        generation += 1
        scheduledPlan = nil
        center.removePendingNotificationRequests(withIdentifiers: Self.reminderIDs)
    }

    /// Every reminder, queued or already sitting in Notification Center. For
    /// Erase everything, which must leave nothing behind to fire.
    func cancelAll() {
        generation += 1
        scheduledPlan = nil
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }
}

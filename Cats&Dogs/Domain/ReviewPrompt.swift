import Foundation
@preconcurrency import SunnyMistyRules

/// When to ask for an App Store rating (RATINGS.md). Only the system prompt is used, and only at a
/// happy moment for someone who keeps coming back. The policy, its defaults and ranges are the shared
/// module's (`ReviewPrompt.kt`); the app keeps its saved history and the system prompt.

/// The happy moments that can ask. The raw values are the names in `review_prompt_moments`.
enum ReviewPromptMoment: String, CaseIterable, Sendable, SharedEnumMirror {
    /// The walk card says "Now is a great time".
    case greatWalk = "great_walk"
    /// The pets in their sunny or fair mood, by day: for people without a dog too.
    case pleasantWeather = "pleasant_weather"
}

/// The Remote Config values, validated by `RemoteConfigRepository`, with the shared defaults.
struct ReviewPromptSettings: Equatable, Sendable {
    private static let defaults = SunnyMistyRules.ReviewPromptSettings.companion.DEFAULT

    /// Off for the first release: turned on from the console once it's been tried on a phone.
    var enabled = defaults.enabled
    /// Days since install before asking; never on the day of install, whatever this says.
    var minDaysInstalled = Int(defaults.minDaysInstalled)
    /// Different days the weather screen was shown before asking.
    var minActiveDays = Int(defaults.minActiveDays)
    var moments: Set<ReviewPromptMoment> = Set(defaults.moments.map { ReviewPromptMoment(ordinal: $0.ordinal) })
    /// The wait after a moment, with the screen unchanged, before asking.
    var delaySeconds = Int(defaults.delaySeconds)
    var oncePerVersion = defaults.oncePerVersion
    var cooldownDays = Int(defaults.cooldownDays)
    /// Asks in all, ever; 0 means no limit.
    var maxRequests = Int(defaults.maxRequests)
    /// Whether a visit that started from a notification can ask.
    var onNotificationOpen = defaults.onNotificationOpen

    static let standard = ReviewPromptSettings()

    private static let ranges = SunnyMistyRules.ReviewPromptSettings.companion
    static let minDaysInstalledRange = range(ranges.MIN_DAYS_INSTALLED_RANGE)
    static let minActiveDaysRange = range(ranges.MIN_ACTIVE_DAYS_RANGE)
    static let delaySecondsRange = range(ranges.DELAY_SECONDS_RANGE)
    static let cooldownDaysRange = range(ranges.COOLDOWN_DAYS_RANGE)
    static let maxRequestsRange = range(ranges.MAX_REQUESTS_RANGE)

    private static func range(_ range: KotlinIntRange) -> ClosedRange<Int> { Int(range.first) ... Int(range.last) }

    /// `review_prompt_moments`: comma-separated names; unknown ones are ignored and an empty list
    /// never asks. Nil (not set) gives every moment. The shared `momentsFromList`.
    static func moments(fromList list: String?) -> Set<ReviewPromptMoment> {
        Set(ranges.momentsFromList(list: list).map { ReviewPromptMoment(ordinal: $0.ordinal) })
    }

    var shared: SunnyMistyRules.ReviewPromptSettings {
        SunnyMistyRules.ReviewPromptSettings(
            enabled: enabled,
            minDaysInstalled: Int32(clamping: minDaysInstalled),
            minActiveDays: Int32(clamping: minActiveDays),
            moments: Set(moments.map { SunnyMistyRules.ReviewPromptMoment.entries[$0.ordinal] }),
            delaySeconds: Int32(clamping: delaySeconds),
            oncePerVersion: oncePerVersion,
            cooldownDays: Int32(clamping: cooldownDays),
            maxRequests: Int32(clamping: maxRequests),
            onNotificationOpen: onNotificationOpen
        )
    }
}

/// What's saved on the phone between launches.
struct ReviewPromptHistory: Codable, Equatable, Sendable {
    /// Different days the weather screen was shown.
    var activeDays = 0
    /// The start of the last of those days, by the phone's calendar.
    var lastActiveDay: Date?
    /// Times the system prompt was asked for (the stores never say whether it showed).
    var requests = 0
    var lastRequestAt: Date?
    var lastRequestVersion: String?
}

/// This visit to the app: since it last came to the foreground.
struct ReviewPromptVisit: Equatable, Sendable {
    /// Opened by tapping one of the app's notifications.
    var fromNotification = false
    /// Something covered the app in this visit: a permission request or another system alert.
    var interrupted = false
}

/// The shared `ReviewPromptPolicy`, in the phone's calendar's time zone.
enum ReviewPromptPolicy {
    private static var policy: SunnyMistyRules.ReviewPromptPolicy { SunnyMistyRules.ReviewPromptPolicy.shared }

    /// `history` with today counted, if it wasn't already.
    static func recordingActiveDay(_ history: ReviewPromptHistory, now: Date, calendar: Calendar) -> ReviewPromptHistory {
        ReviewPromptHistory(policy.recordingActiveDay(history: history.shared, nowMillis: millis(now), zone: zone(calendar)))
    }

    /// `history` after asking now, in app version `version`.
    static func recordingRequest(_ history: ReviewPromptHistory, now: Date, version: String) -> ReviewPromptHistory {
        ReviewPromptHistory(policy.recordingRequest(history: history.shared, nowMillis: millis(now), version: version))
    }

    /// True when `moment`, on screen now, may ask for a rating.
    static func shouldAsk(
        moment: ReviewPromptMoment,
        history: ReviewPromptHistory,
        settings: ReviewPromptSettings,
        installedAt: Date,
        now: Date,
        version: String,
        visit: ReviewPromptVisit,
        calendar: Calendar
    ) -> Bool {
        policy.shouldAsk(
            moment: SunnyMistyRules.ReviewPromptMoment.entries[moment.ordinal],
            history: history.shared,
            settings: settings.shared,
            installedAtMillis: millis(installedAt),
            nowMillis: millis(now),
            version: version,
            visit: SunnyMistyRules.ReviewPromptVisit(fromNotification: visit.fromNotification, interrupted: visit.interrupted),
            zone: zone(calendar)
        )
    }

    /// Calendar days from `start` to `end`: 1 from any time yesterday.
    static func days(from start: Date, to end: Date, calendar: Calendar) -> Int {
        Int(policy.days(startMillis: millis(start), endMillis: millis(end), zone: zone(calendar)))
    }

    private static func millis(_ date: Date) -> Int64 { Int64((date.timeIntervalSince1970 * 1000).rounded(.down)) }

    /// The calendar's zone by its name, or a fixed offset ("+05:30") for a zone without one.
    private static func zone(_ calendar: Calendar) -> Kotlinx_datetimeTimeZone {
        let zone = calendar.timeZone
        guard TimeZone(identifier: zone.identifier) == nil || zone.identifier.hasPrefix("GMT") else {
            return policy.zone(id: zone.identifier)
        }
        let seconds = zone.secondsFromGMT()
        return policy.zone(id: String(format: "%@%02d:%02d", seconds < 0 ? "-" : "+", abs(seconds) / 3600, abs(seconds) % 3600 / 60))
    }
}

extension ReviewPromptHistory {
    init(_ history: SunnyMistyRules.ReviewPromptHistory) {
        func date(_ millis: KotlinLong?) -> Date? { millis.map { Date(timeIntervalSince1970: TimeInterval($0.int64Value) / 1000) } }
        self.init(
            activeDays: Int(history.activeDays),
            lastActiveDay: date(history.lastActiveDay),
            requests: Int(history.requests),
            lastRequestAt: date(history.lastRequestAt),
            lastRequestVersion: history.lastRequestVersion
        )
    }

    var shared: SunnyMistyRules.ReviewPromptHistory {
        func millis(_ date: Date?) -> KotlinLong? { date.map { KotlinLong(value: Int64(($0.timeIntervalSince1970 * 1000).rounded(.down))) } }
        return SunnyMistyRules.ReviewPromptHistory(
            activeDays: Int32(clamping: activeDays),
            lastActiveDay: millis(lastActiveDay),
            requests: Int32(clamping: requests),
            lastRequestAt: millis(lastRequestAt),
            lastRequestVersion: lastRequestVersion
        )
    }
}

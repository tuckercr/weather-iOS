import Foundation
@preconcurrency import SunnyMistyRules

// When to walk the dog is the shared module's rule (`WalkAdvisor.kt` in tuckercr/sunny-misty-shared):
// these are the app's Swift mirrors of its results, with times written as the app writes them, and
// thin calls into it.

/// The walk card's headline category: `WalkCheck`'s verdict on now, and whether there's a better
/// time. `windy` is a gale or worse, `stormy` thunderstorms now or likely, and `danger` hurricane
/// force wind now, which the card shows as a warning even without a dog.
enum WalkRating: SharedEnumMirror {
    case great, okay, poor, pawsHot, tooCold, badAir, windy, stormy, danger
}

/// What changes after a walk window that's open now, for the card's second line.
enum WalkOutlook: Equatable {
    /// Good until `time`, then `change`.
    case until(time: String, change: WalkChange)
    /// Sunset in about `hours` (0 is under half an hour).
    case darkIn(hours: Int)
    /// Air a band short of bad: fine for most dogs, not for older or flat-faced ones.
    case moderateAir
}

/// Why the walk window ends. The "maybe" kinds are a chance of rain at or above the walk limit but
/// under `WalkAdvisor.likelyRainChance`.
enum WalkChange: SharedEnumMirror {
    case storms, maybeStorms, rain, maybeRain, snow, maybeSnow, wind, heat, hotPavement, cold, badAir
}

/// Something on its way in the next few hours that the verdict on now doesn't cover: hurricane
/// force wind, or likely thunderstorms, from the hour labelled `from`.
enum WalkWarning: Equatable {
    case hurricane(from: String)
    case storms(from: String)
}

/// A spell of walkable hours: from `startLabel` to `endLabel`, the first hour after it that isn't
/// walkable (nil when the forecast ends first). `isTomorrow` when it starts on the city's next day.
struct WalkWindow: Equatable {
    let startLabel: String
    var endLabel: String? = nil
    var isTomorrow = false
}

/// The shared `WalkAdvice`. `bestTimeLabel` is nil when now is a good time, or when there is no
/// good window soon. `pavementNow` is the estimated pavement temperature for the current hour, in the
/// forecast's units. `bestTimeIsTomorrow` is set when the best time falls on the city's next day.
/// `outlook` is set only when now is a great time. `now` is the verdict on the hour under way, which
/// `rating` sums up and whose reason the card's caption gives. `warning` is about later.
/// `bestTimeEndLabel` is when the walkable spell from the best time ends, nil when the forecast ends
/// first. `nextWindow` is the spell after that one, within the day ahead: a second option.
struct WalkAdvice: Equatable {
    let rating: WalkRating
    let bestTimeLabel: String?
    var pavementNow: Double? = nil
    var bestTimeIsTomorrow = false
    var outlook: WalkOutlook? = nil
    var now = WalkCheck([])
    var warning: WalkWarning? = nil
    var bestTimeEndLabel: String? = nil
    var nextWindow: WalkWindow? = nil
    /// Dark now, by the clock: the walk card only looks to tomorrow then.
    var isNight = false
    /// Before noon in the city: with no time to give, the card says it's not a good day for walkies
    /// in the morning and that there are no more walkies today after.
    var isMorning = false

    /// What the walk card shows: today's walks only. Tomorrow's hours stay in only once it's night
    /// and nothing good is left today ("Tomorrow 7 to 10 AM"); by day the card gives no time instead,
    /// and a second option tomorrow is left out after a time today.
    var todayOnly: WalkAdvice { WalkAdvice(shared.todayOnly()) }

    /// Hurricane force wind now or on its way: the card is a danger warning, shown even without a dog.
    var isDanger: Bool { shared.isDanger }

    /// Whether the walk card shows: with a dog, when Remote Config allows the card; a danger warning
    /// (hurricane force wind now or ahead) shows for everyone.
    func showsCard(hasDog: Bool, cardEnabled: Bool) -> Bool {
        WalkAdvisorKt.walkCardShown(advice: shared, hasDog: hasDog, walkCardEnabled: cardEnabled)
    }
}

enum WalkAdvisor {
    /// A chance of rain at or above this is "rain"; from the walk limit up to it, "maybe rain". The
    /// rain outlook's "Rain likely" starts here too, so the two cards never disagree on what's likely.
    static let likelyRainChance = Int(WalkAdvisorKt.LIKELY_RAIN_CHANCE)

    /// Whether the current conditions are rain, drizzle, snow or a thunderstorm (as `PetMood` reads them).
    static func isPrecipitating(conditionMain: String) -> Bool {
        WalkAdvisorKt.isPrecipitating(conditionMain: conditionMain)
    }

    /// When to walk the dog from the current feels-like temperature and the upcoming hourly slots
    /// (the first stands in for now); nil without slots. The shared `walkAdviceFor`, whose
    /// parameters these are: the reading's condition, wind and gusts (Beaufort) for now, today's
    /// sunset, darkness by the clock, the dog, and the 15-minute forecast's next rain and when it
    /// stops again.
    static func advice(
        currentFeelsLikeC: Double,
        upcoming: [HourlySlot],
        now: Date = Date(),
        timeZone: TimeZone = .current,
        thresholds: PetWeatherThresholds = .standard,
        conditionNow: String? = nil,
        windForceNow: Int? = nil,
        gustForceNow: Int? = nil,
        sunsetEpoch: Int? = nil,
        darkNow: Bool = false,
        hasDog: Bool = true,
        rainStart: NextRain? = nil,
        rainEnd: Int? = nil
    ) -> WalkAdvice? {
        let starting: NextRainStarting? = if case let .starting(epoch, snow) = rainStart {
            NextRainStarting(epochSeconds: Int64(epoch), snow: snow)
        } else {
            nil
        }
        return WalkAdvisorKt.walkAdviceFor(
            currentFeelsLikeC: currentFeelsLikeC,
            upcoming: upcoming.map(\.shared),
            thresholds: thresholds.shared,
            utcOffsetSeconds: Shared.offset(timeZone, at: now),
            nowEpochSeconds: Shared.epoch(now),
            conditionNow: conditionNow,
            windForceNow: windForceNow.map { Shared.WindForce.entries[min(max($0, 0), WalkConditions.hurricaneForce)] },
            gustForceNow: gustForceNow.map { Shared.WindForce.entries[min(max($0, 0), WalkConditions.hurricaneForce)] },
            sunsetEpochSeconds: sunsetEpoch.kotlinLong,
            darkNow: darkNow,
            hasDog: hasDog,
            rainStart: starting,
            rainEnd: rainEnd.kotlinLong
        ).map(WalkAdvice.init)
    }

    /// The advice for `weather` (the reading on screen, or the forecast hour standing in for an old
    /// one) at `now`, from `forecast`'s hours: the shared `walkAdviceForReading`. What the weather
    /// view model gives the screen; nil when the forecast has no hours left.
    static func advice(
        for weather: CurrentWeather,
        forecast: [DayForecast],
        at now: Date,
        thresholds: PetWeatherThresholds,
        hasDog: Bool
    ) -> WalkAdvice? {
        WalkAdvisorKt.walkAdviceForReading(
            weather: weather.shared,
            forecast: forecast.map(\.shared),
            thresholds: thresholds.shared,
            nowEpochSeconds: Shared.epoch(now),
            hasDog: hasDog
        ).map(WalkAdvice.init)
    }

    /// The hour under way (`slots` from it on), when its forecast has hurricane force wind: that
    /// counts as now on the walk card and in the briefing.
    static func hurricaneUnderWay(_ slots: [HourlySlot], now: Date) -> HourlySlot? {
        let shared = slots.map(\.shared)
        let slot = WalkAdvisorKt.hurricaneUnderWay(slots: shared, nowEpochSeconds: Shared.epoch(now))
        return slot.flatMap { slots.matching([$0], in: shared).first }
    }

    /// Potty breaks only or worse says why; otherwise it's a walk now, a later walk, or no walk today.
    static func rating(_ check: WalkCheck, hasBetterTime: Bool) -> WalkRating {
        WalkRating(ordinal: WalkAdvisorKt.walkRating(check: check.shared, hasBetterTime: hasBetterTime).ordinal)
    }

    /// Bad air (potty breaks only or worse) in a walking hour. Unknown air counts as clean.
    static func hasBadAirForWalking(_ slot: HourlySlot, _ thresholds: PetWeatherThresholds) -> Bool {
        slot.shared.hasBadAirForWalking(t: thresholds.shared)
    }

    /// `WalkCheck`'s verdict on the hour: fine or better.
    static func isWalkable(_ slot: HourlySlot, _ thresholds: PetWeatherThresholds) -> Bool {
        WalkConditions.isWalkable(slot, thresholds)
    }
}

extension CurrentWeather {
    /// The reading with the hour under way's hurricane force wind (`WalkAdvisor.hurricaneUnderWay`)
    /// when the reading has less, so the Wind tile and the hero show the wind the walk card counts as
    /// now. The shared `withHurricaneNow`.
    func withHurricaneNow(_ forecast: [DayForecast], at now: Date) -> CurrentWeather {
        let shared = shared
        let result = shared.withHurricaneNow(forecast: forecast.map(\.shared), nowEpochSeconds: Shared.epoch(now))
        return result === shared ? self : CurrentWeather(result)
    }
}

// MARK: - To and from the shared types

extension WalkOutlook {
    init?(_ outlook: (any Shared.WalkOutlook)?) {
        switch outlook {
        case let until as WalkOutlookUntil: self = .until(time: until.time.text, change: WalkChange(ordinal: until.change.ordinal))
        case let dark as WalkOutlookDarkIn: self = .darkIn(hours: Int(dark.hours))
        case is WalkOutlookModerateAir: self = .moderateAir
        default: return nil
        }
    }

    var shared: any Shared.WalkOutlook {
        switch self {
        case let .until(time, change): WalkOutlookUntil(time: time.sharedTimeLabel, change: Shared.WalkChange.entries[change.ordinal])
        case let .darkIn(hours): WalkOutlookDarkIn(hours: Int32(hours))
        case .moderateAir: WalkOutlookModerateAir.shared
        }
    }
}

extension WalkWarning {
    init?(_ warning: (any Shared.WalkWarning)?) {
        switch warning {
        case let hurricane as WalkWarningHurricane: self = .hurricane(from: hurricane.timeLabel)
        case let storms as WalkWarningStorms: self = .storms(from: storms.timeLabel)
        default: return nil
        }
    }

    var shared: any Shared.WalkWarning {
        switch self {
        case let .hurricane(time): WalkWarningHurricane(timeLabel: time)
        case let .storms(time): WalkWarningStorms(timeLabel: time)
        }
    }
}

extension WalkWindow {
    init(_ window: Shared.WalkWindow) {
        self.init(startLabel: window.start.text, endLabel: window.endLabel, isTomorrow: window.isTomorrow)
    }

    var shared: Shared.WalkWindow {
        Shared.WalkWindow(start: startLabel.sharedTimeLabel, endLabel: endLabel, isTomorrow: isTomorrow)
    }
}

extension WalkAdvice {
    init(_ advice: Shared.WalkAdvice) {
        self.init(
            rating: WalkRating(ordinal: advice.rating.ordinal),
            bestTimeLabel: advice.bestTimeLabel,
            pavementNow: advice.pavementNow?.doubleValue,
            bestTimeIsTomorrow: advice.bestTimeIsTomorrow,
            outlook: WalkOutlook(advice.outlook),
            now: WalkCheck(advice.now),
            warning: WalkWarning(advice.warning),
            bestTimeEndLabel: advice.bestTimeEndLabel,
            nextWindow: advice.nextWindow.map(WalkWindow.init),
            isNight: advice.isNight,
            isMorning: advice.isMorning
        )
    }

    var shared: Shared.WalkAdvice {
        Shared.WalkAdvice(
            rating: Shared.WalkRating.entries[rating.ordinal],
            bestTimeLabel: bestTimeLabel,
            pavementNow: pavementNow.kotlin,
            bestTimeIsTomorrow: bestTimeIsTomorrow,
            bestTimeEpochSeconds: nil,
            outlook: outlook?.shared,
            now: now.shared,
            warning: warning?.shared,
            bestTimeEndLabel: bestTimeEndLabel,
            nextWindow: nextWindow?.shared,
            isNight: isNight,
            isMorning: isMorning
        )
    }
}

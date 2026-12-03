import Foundation

/// The walk card's headline category: `WalkCheck`'s verdict on now, and whether there's a better
/// time. `windy` is a gale or worse, `stormy` thunderstorms now or likely, and `danger` hurricane
/// force wind now, which the card shows as a warning even without a dog.
enum WalkRating: Equatable {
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
enum WalkChange: Equatable {
    case storms, maybeStorms, rain, maybeRain, snow, maybeSnow, wind, heat, hotPavement, cold, badAir
}

/// Something on its way in the next few hours that the verdict on now doesn't cover: hurricane
/// force wind, or likely thunderstorms, from the hour labelled `from`. Same as Android's
/// `WalkWarning`.
enum WalkWarning: Equatable {
    case hurricane(from: String)
    case storms(from: String)
}

/// A spell of walkable hours: from `startLabel` to `endLabel`, the first hour after it that isn't
/// walkable (nil when the forecast ends first). `isTomorrow` when it starts on the city's next day.
/// Same as Android's `WalkWindow`.
struct WalkWindow: Equatable {
    let startLabel: String
    var endLabel: String? = nil
    var isTomorrow = false
}

/// `bestTimeLabel` is nil when now is a good time, or when there is no good window soon.
/// `pavementNow` is the estimated pavement temperature for the current hour, in the forecast's
/// units, when the source provides it. `bestTimeIsTomorrow` is set when the best time falls on the
/// city's next day, since the label alone ("7 AM") doesn't say which morning. `outlook` is set only
/// when now is a great time. `now` is the verdict on the hour under way, which `rating` sums up and
/// whose reason the card's caption gives. `warning` is about later: hurricane force wind or likely
/// storms in the next few hours that now doesn't already have. `bestTimeEndLabel` is when the
/// walkable spell from the best time ends (the first hour after it that isn't walkable), nil when
/// the forecast ends first. `nextWindow` is the spell after that one (or after the one under way, for
/// a walk now), within the day ahead: a second option for people who can't go at the first.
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
    var todayOnly: WalkAdvice {
        var today = self
        if bestTimeIsTomorrow && !isNight {
            today = WalkAdvice(
                rating: rating,
                bestTimeLabel: nil,
                pavementNow: pavementNow,
                outlook: outlook,
                now: now,
                warning: warning,
                isNight: isNight,
                isMorning: isMorning
            )
        } else if nextWindow?.isTomorrow == true && !bestTimeIsTomorrow {
            today.nextWindow = nil
        }
        return today
    }

    /// Hurricane force wind now or on its way: the card is a danger warning, shown even without a dog.
    var isDanger: Bool {
        if rating == .danger { return true }
        if case .hurricane = warning { return true }
        return false
    }
}

enum WalkAdvisor {
    private static let lookaheadSlots = 24 // a day of hourly slots
    /// 24 three-hourly OpenWeatherMap slots would reach three days out, so the advice is also capped
    /// by time: the best time is always today or tomorrow.
    private static let lookaheadSeconds = 24 * 3600
    /// A walk window is only described when it closes within this long; further out it isn't news.
    private static let outlookSeconds = 6 * 3600
    /// Sunset this close is worth a mention.
    private static let darkSoonSeconds = 3 * 3600
    /// Hurricane force wind or likely storms forecast this soon is worth a warning.
    private static let dangerAheadSeconds = 6 * 3600
    /// A chance of rain at or above this is "rain"; from the walk limit up to it, "maybe rain". The
    /// rain outlook's "Rain likely" starts here too, so the two cards never disagree on what's likely.
    static let likelyRainChance = 60

    /// Whether the current conditions are rain, drizzle, snow or a thunderstorm (as `PetMood` reads them).
    static func isPrecipitating(conditionMain: String) -> Bool {
        ["thunderstorm", "snow", "rain", "drizzle"].contains(conditionMain.lowercased())
    }

    /// Works out when to walk the dog from the current feels-like temperature and the upcoming hourly slots
    /// (the first slot is the current or next forecast hour, so it stands in for "now"). Returns nil
    /// when there are no slots yet (forecast loading or failed), since there is nothing to advise on.
    ///
    /// `conditionNow` is the current observation's condition group ("Rain", "Thunderstorm"). The
    /// hourly forecast can say the hour in progress is dry while it's raining, so when it's raining
    /// now, now is never the walk time. `windForceNow` and `gustForceNow` are the current reading's
    /// wind and gusts (Beaufort), as the Wind tile shows them. Hurricane force wind or likely storms in
    /// the next few hours are a `warning`, not part of the verdict on now. Without a dog (`hasDog` false) the verdict on now leaves the
    /// pavement out. `sunsetEpoch` is today's sunset, for the "gets dark" line.
    /// `darkNow` is the clock's word on darkness: the hour in progress keeps its daytime icon for the
    /// whole hour the sun sets in, so without it now could be "a great time" for up to an hour after
    /// dark. Hurricane force wind in the hour under way's forecast counts as now, as the 8:30 briefing
    /// says, since the reading can lag a storm's arrival. `rainStart` is the 15-minute forecast's next
    /// rain: when it's rain or snow starting soon, a walk now is good until then, even when the hour
    /// it falls in is walkable. `rainEnd` is when the 15-minute forecast has that rain stopping again:
    /// the next window starts then ("Good again 2:45 to 5 PM"), and there's none without it.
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
        let nowEpoch = Int(now.timeIntervalSince1970)
        let horizon = nowEpoch + lookaheadSeconds
        let slots = upcoming.prefix(lookaheadSlots).filter { ($0.epochSeconds ?? 0) <= horizon }
        guard let first = slots.first else { return nil }
        let check = WalkConditions.check(
            first,
            thresholds: thresholds,
            feelsLikeC: currentFeelsLikeC,
            conditionNow: conditionNow,
            windForceNow: windForceNow,
            gustForceNow: hurricaneUnderWay(slots, now: now) != nil ? WalkConditions.hurricaneForce : gustForceNow,
            darkNow: darkNow,
            hasDog: hasDog
        )
        let firstGoodIndex = slots.indices.dropFirst().first { isWalkable(slots[$0], thresholds) }
        let rating = rating(check, hasBetterTime: firstGoodIndex != nil)
        let bestIndex = rating == .great ? nil : firstGoodIndex
        let bestSlot = bestIndex.map { slots[$0] }
        // The spell open now (a walk now) or the best time's spell ends at the first hour after it
        // that isn't walkable; the next spell is the walkable hour after that, if the day ahead has one.
        let spellStart = rating == .great ? 0 : bestIndex
        let all = Array(upcoming)
        let spellEnd = spellStart.flatMap { start in
            all.indices.dropFirst(start + 1).first { !isWalkable(all[$0], thresholds) }
        }
        // A walk now cut short by rain or snow the 15-minute forecast has starting before the hourly
        // spell ends: "Good until 2:30 PM, then rain".
        var rainCut: (epoch: Int, snow: Bool)?
        if rating == .great, case let .starting(start, snow) = rainStart,
           start > nowEpoch, start <= nowEpoch + outlookSeconds,
           start < (spellEnd.flatMap { all[$0].epochSeconds } ?? .max) {
            rainCut = (start, snow)
        }
        // A spell of walkable hours from slots[start], to the first hour after it that isn't walkable.
        func hourlyWindow(_ start: Int) -> WalkWindow {
            WalkWindow(
                startLabel: slots[start].timeLabel,
                endLabel: all.indices.dropFirst(start + 1).first { !isWalkable(all[$0], thresholds) }.map { all[$0].timeLabel },
                isTomorrow: isOnALaterDay(slots[start], than: now, in: timeZone)
            )
        }
        let nextWindow: WalkWindow? = if let rainCut {
            if let rainEnd {
                // Good again once the 15-minute forecast has the rain stopping, from the first
                // walkable hour on: "Good again 2:45 to 5 PM".
                windowAfterRain(slots, all: all, stop: rainEnd, now: now, timeZone: timeZone, thresholds)
            } else {
                // It doesn't stop within the 15-minute forecast's 2 hours: the hourly forecast's next
                // walkable hour after them ("Good again 7 to 9 PM"), so the two can't disagree.
                slots.indices.first { index in
                    (slots[index].epochSeconds ?? .min) >= rainCut.epoch + NextRain.lookaheadSeconds
                        && isWalkable(slots[index], thresholds)
                }.map(hourlyWindow)
            }
        } else {
            spellEnd.flatMap { end in
                slots.indices.dropFirst(end + 1).first { isWalkable(slots[$0], thresholds) }
            }.map(hourlyWindow)
        }
        let outlook: WalkOutlook? = if let rainCut {
            .until(time: WeatherFormatting.clockTime(rainCut.epoch, timeZone: timeZone), change: rainCut.snow ? .snow : .rain)
        } else if rating == .great {
            outlook(slots, check: check, sunsetEpoch: sunsetEpoch, now: now, thresholds)
        } else {
            nil
        }
        return WalkAdvice(
            rating: rating,
            bestTimeLabel: bestSlot?.timeLabel,
            pavementNow: first.pavementTemperature,
            bestTimeIsTomorrow: bestSlot.map { isOnALaterDay($0, than: now, in: timeZone) } ?? false,
            outlook: outlook,
            now: check,
            warning: warning(slots, check: check, now: now, timeZone: timeZone, thresholds),
            bestTimeEndLabel: bestIndex == nil ? nil : spellEnd.map { all[$0].timeLabel },
            nextWindow: nextWindow,
            isNight: darkNow,
            isMorning: isMorning(now, in: timeZone)
        )
    }

    /// Hurricane force wind, or else likely thunderstorms, in an hour after the one under way, when
    /// now doesn't already have it. Storms count within `dangerAheadSeconds`; hurricane force wind for
    /// the rest of the city's day too, as the morning briefing warns of it, so the card never stays
    /// quiet about a danger the 8:30 briefing named. Same as Android's `walkWarning`.
    private static func warning(
        _ slots: [HourlySlot],
        check: WalkCheck,
        now: Date,
        timeZone: TimeZone,
        _ thresholds: PetWeatherThresholds
    ) -> WalkWarning? {
        // Hurricane force now already says to stay inside; nothing later adds to that.
        guard check.level < .danger else { return nil }
        let soon = Int(now.timeIntervalSince1970) + dangerAheadSeconds
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        // An hour without a time (a forecast cached before they were kept) isn't counted as soon, or
        // as today.
        func isSoon(_ slot: HourlySlot) -> Bool { (slot.epochSeconds ?? .max) <= soon }
        func isToday(_ slot: HourlySlot) -> Bool { slot.date.map { calendar.isDate($0, inSameDayAs: now) } ?? false }
        let later = slots.dropFirst()
        if let slot = later.first(where: { (isSoon($0) || isToday($0)) && WalkConditions.isHurricaneForce($0) }) {
            return .hurricane(from: slot.timeLabel)
        }
        let ahead = later.filter(isSoon)
        let stormsNow = check.factors.contains { if case .storms = $0.reason { true } else { false } }
        if !stormsNow, let slot = ahead.first(where: { WalkConditions.hasLikelyStorms($0, thresholds) }) {
            return .storms(from: slot.timeLabel)
        }
        return nil
    }

    /// The advice for `weather` (the reading on screen, or the forecast hour standing in for an old
    /// one) at `now`: the reading for the hour under way (feels-like, condition, wind and gusts,
    /// darkness by today's sunset) and `forecast`'s hours from then on. What the weather view model
    /// gives the screen; nil when the forecast has no hours left.
    static func advice(
        for weather: CurrentWeather,
        forecast: [DayForecast],
        at now: Date,
        thresholds: PetWeatherThresholds,
        hasDog: Bool
    ) -> WalkAdvice? {
        let today = StaleWeather.withSunTimesToday(weather, at: now)
        let quarters = forecast.first?.quarterHours ?? []
        let rainStart = NextRain.from(quarters, now: now)
        // When that rain stops again, for "Good again …" after it.
        var rainEnd: Int?
        if case let .starting(start, _) = rainStart,
           case let .stopping(stop, _) = NextRain.from(quarters, now: Date(timeIntervalSince1970: TimeInterval(start))) {
            rainEnd = stop
        }
        return advice(
            currentFeelsLikeC: weather.units.toCelsius(weather.feelsLike),
            upcoming: slotsForWalk(forecast, at: now),
            now: now,
            timeZone: weather.timeZone,
            thresholds: thresholds,
            // Rain the 15-minute forecast has falling now counts as raining now, as the hero shows it.
            conditionNow: weather.withRainNow(forecast, at: now).conditionMain,
            windForceNow: TodayDetails.windForce(speed: weather.windSpeed, units: weather.units),
            gustForceNow: weather.windGust.map { TodayDetails.windForce(speed: $0, units: weather.units) },
            sunsetEpoch: today.sunsetEpoch,
            darkNow: StaleWeather.isDark(today, at: now),
            hasDog: hasDog,
            rainStart: rainStart,
            rainEnd: rainEnd
        )
    }

    /// The hour under way (`slots` from it on), when its forecast has hurricane force wind: that counts
    /// as now on the walk card and in the briefing, since the reading can lag a storm's arrival. Same
    /// as Android's `hurricaneUnderWay`.
    static func hurricaneUnderWay(_ slots: [HourlySlot], now: Date) -> HourlySlot? {
        guard let first = slots.first,
              (first.epochSeconds ?? .max) <= Int(now.timeIntervalSince1970),
              WalkConditions.isHurricaneForce(first) else { return nil }
        return first
    }

    /// The hourly slots from the hour under way, with that hour's rain chance left out when the
    /// 15-minute forecast says it's dry now: the chance covers the whole hour, so "Rain starting
    /// around 3:15 PM" would otherwise rule out a walk before it, while the rain alert says "Walk now
    /// or wait it out" and the hourly strip's 40% gets a "Chance of showers." with no rain line. A
    /// storm hour keeps its chance. Without a 15-minute forecast (OpenWeather cities) the hour's
    /// chance stands. Same as Android's `slotsForWalk`.
    static func slotsForWalk(_ forecast: [DayForecast], at now: Date) -> [HourlySlot] {
        var slots = forecast.flatMap(\.hourlySlots).upcoming(from: now)
        guard let first = slots.first,
              (first.epochSeconds ?? .max) <= Int(now.timeIntervalSince1970),
              !first.iconCode.hasPrefix("11"),
              NextRain.rainingNow(forecast, at: now) == false else { return slots }
        slots[0].precipitationChance = 0
        return slots
    }

    /// Potty breaks only or worse says why; otherwise it's a walk now, a later walk, or no walk today.
    static func rating(_ check: WalkCheck, hasBetterTime: Bool) -> WalkRating {
        if check.level == .danger { return .danger }
        if check.level >= .pottyOnly, let reason = check.reason {
            switch reason {
            case .pavement, .heat: return .pawsHot
            case .air: return .badAir
            case .cold: return .tooCold
            case .wind: return .windy
            case .storms: return .stormy
            case .rain, .snow, .dark: break
            }
        }
        if check.isWalkable { return .great }
        return hasBetterTime ? .okay : .poor
    }

    /// The shortest "Good again" worth offering: a shorter gap between showers is skipped.
    private static let minWindowSeconds = 3600

    /// The spell of walkable hours once rain the 15-minute forecast has stopping at `stop` is over:
    /// from the stop itself when its hour is walkable ("2:45 PM"), otherwise from the next walkable
    /// hour, to the first hour after that isn't. A spell under `minWindowSeconds` (a dry 15 minutes
    /// from 2:45 before a wet 3 PM) is skipped for the next walkable hour's spell, so it's "Good again
    /// 4 to 6 PM", not "2:45 to 3 PM". Nil when no walkable hour is left in the look-ahead. Same as
    /// Android's `windowAfterRain`.
    private static func windowAfterRain(
        _ slots: [HourlySlot],
        all: [HourlySlot],
        stop: Int,
        now: Date,
        timeZone: TimeZone,
        _ thresholds: PetWeatherThresholds
    ) -> WalkWindow? {
        guard var start = slots.indices.first(where: { i in
            slots[i].epochSeconds.map { $0 + 3600 > stop } == true && isWalkable(slots[i], thresholds)
        }) else { return nil }
        var from = max(slots[start].epochSeconds ?? stop, stop)
        func end(after start: Int) -> Int? { all.indices.dropFirst(start + 1).first { !isWalkable(all[$0], thresholds) } }
        var endIndex = end(after: start)
        if let endIndex0 = endIndex, let endEpoch = all[endIndex0].epochSeconds, endEpoch - from < minWindowSeconds {
            // Too short: the next walkable hour after it, which runs an hour or more.
            guard let next = slots.indices.dropFirst(endIndex0 + 1).first(where: { isWalkable(slots[$0], thresholds) }),
                  let nextStart = slots[next].epochSeconds else { return nil }
            start = next
            from = nextStart
            endIndex = end(after: next)
        }
        return WalkWindow(
            startLabel: from == stop ? WeatherFormatting.clockTime(stop, timeZone: timeZone) : slots[start].timeLabel,
            endLabel: endIndex.map { all[$0].timeLabel },
            isTomorrow: isOnALaterDay(epoch: from, than: now, in: timeZone)
        )
    }

    /// For a walk now: when the good spell ends and why, if that's within a few hours. Otherwise air
    /// that's not quite bad, or sunset coming up. (Rain the 15-minute forecast has starting sooner is
    /// `advice`'s, as it also decides when it's good again.)
    private static func outlook(
        _ slots: [HourlySlot],
        check: WalkCheck,
        sunsetEpoch: Int?,
        now: Date,
        _ thresholds: PetWeatherThresholds
    ) -> WalkOutlook? {
        let nowEpoch = Int(now.timeIntervalSince1970)
        let end = slots.dropFirst().first(where: { !isWalkable($0, thresholds) })
        if let end,
           let epoch = end.epochSeconds, epoch <= nowEpoch + outlookSeconds,
           let change = change(WalkConditions.check(end, thresholds: thresholds)) {
            return .until(time: end.timeLabel, change: change)
        }
        if check.air?.level == .fine { return .moderateAir }
        if let sunsetEpoch, sunsetEpoch > nowEpoch, sunsetEpoch - nowEpoch <= darkSoonSeconds {
            return .darkIn(hours: Int((Double(sunsetEpoch - nowEpoch) / 3600).rounded()))
        }
        return nil
    }

    /// Why an hour that isn't walkable isn't, as something worth saying. Nil after dark and outside
    /// the walking hours, which the sunset line covers.
    private static func change(_ check: WalkCheck) -> WalkChange? {
        guard !check.factors.contains(where: { $0.reason == .dark }), let reason = check.reason else { return nil }
        return switch reason {
        case let .storms(likely): likely ? .storms : .maybeStorms
        case let .rain(likely): likely ? .rain : .maybeRain
        case let .snow(likely): likely ? .snow : .maybeSnow
        case .wind: .wind
        case .pavement: .hotPavement
        case .heat: .heat
        case .air: .badAir
        case .cold: .cold
        case .dark: nil
        }
    }

    /// Before noon in the city's time zone.
    private static func isMorning(_ now: Date, in timeZone: TimeZone) -> Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.component(.hour, from: now) < 12
    }

    /// Compared as calendar days in the city's own time zone, not the device's.
    private static func isOnALaterDay(_ slot: HourlySlot, than now: Date, in timeZone: TimeZone) -> Bool {
        guard let epoch = slot.epochSeconds else { return false }
        return isOnALaterDay(epoch: epoch, than: now, in: timeZone)
    }

    private static func isOnALaterDay(epoch: Int, than now: Date, in timeZone: TimeZone) -> Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return !calendar.isDate(Date(timeIntervalSince1970: TimeInterval(epoch)), inSameDayAs: now)
    }

    /// Bad air (potty breaks only or worse, by default from Unhealthy) in a walking hour: an hour the
    /// walk advice would otherwise have weighed up. Unknown air counts as clean.
    static func hasBadAirForWalking(_ slot: HourlySlot, _ thresholds: PetWeatherThresholds) -> Bool {
        guard thresholds.airQualityEnabled, WalkConditions.isWalkingTime(slot, thresholds), let band = slot.airQuality?.band
        else { return false }
        return WalkConditions.airLevel(band: band, thresholds) >= .pottyOnly
    }

    /// `WalkCheck`'s verdict on the hour: fine or better. Feels-like rather than air temperature,
    /// since humid heat and wind chill are what the dog feels, and pavement that's only getting hot
    /// already rules an hour out, so the suggested hour is a cooler one.
    static func isWalkable(_ slot: HourlySlot, _ thresholds: PetWeatherThresholds) -> Bool {
        WalkConditions.isWalkable(slot, thresholds)
    }
}

extension CurrentWeather {
    /// The reading with the hour under way's hurricane force wind (`WalkAdvisor.hurricaneUnderWay`)
    /// when the reading has less: the walk card counts that wind as now, so the Wind tile and the hero
    /// show it too, rather than a breeze beside "Stay inside, away from the windows.". Its direction
    /// comes with it, in the reading's units; gusts stay the reading's. Same as Android's
    /// `withHurricaneNow`.
    func withHurricaneNow(_ forecast: [DayForecast], at now: Date) -> CurrentWeather {
        guard let slot = WalkAdvisor.hurricaneUnderWay(forecast.flatMap(\.hourlySlots).upcoming(from: now), now: now),
              TodayDetails.windForce(speed: windSpeed, units: units) < WalkConditions.hurricaneForce else { return self }
        let speed = switch (slot.units, units) {
        case (.imperial, .metric): slot.windSpeed * TodayDetails.metersPerSecondPerMph
        case (.metric, .imperial): slot.windSpeed / TodayDetails.metersPerSecondPerMph
        default: slot.windSpeed
        }
        return CurrentWeather(
            cityName: cityName,
            conditionMain: conditionMain,
            description: description,
            iconCode: iconCode,
            temperature: temperature,
            feelsLike: feelsLike,
            tempMin: tempMin,
            tempMax: tempMax,
            humidityPercent: humidityPercent,
            pressureHpa: pressureHpa,
            windSpeed: speed,
            windDeg: slot.windDeg,
            windGust: windGust,
            visibilityMeters: visibilityMeters,
            cloudPercent: cloudPercent,
            units: units,
            sunriseEpoch: sunriseEpoch,
            sunsetEpoch: sunsetEpoch,
            timezoneOffsetSeconds: timezoneOffsetSeconds,
            observedAtEpoch: observedAtEpoch
        )
    }
}

extension WalkAdvice {
    /// Whether the walk card shows: with a dog, when Remote Config allows the card; a danger warning
    /// (hurricane force wind now or ahead) shows for everyone. Same as Android's `walkCardShown`.
    func showsCard(hasDog: Bool, cardEnabled: Bool) -> Bool {
        isDanger || (hasDog && cardEnabled)
    }
}

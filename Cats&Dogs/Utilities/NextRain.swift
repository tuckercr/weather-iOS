import Foundation

/// What the next 2 hours hold, for the one line under the top card: "Rain starting around 3:15 PM".
/// Same rules as Android's `util/NextRain.kt`.
enum NextRain: Equatable {
    case starting(epochSeconds: Int, snow: Bool)
    case stopping(epochSeconds: Int, snow: Bool)
    /// Falling now and for the whole 2 hours.
    case continuing(snow: Bool)

    private static let quarterHourSeconds = 15 * 60
    /// 2 hours ahead, in 15-minute steps.
    private static let quartersAhead = 8
    /// How far the 15-minute forecast is read ahead: 2 hours. Same as Android's
    /// `NEXT_RAIN_LOOKAHEAD_SECONDS`.
    static let lookaheadSeconds = quartersAhead * quarterHourSeconds
    /// Fewer than this many quarters left (a forecast cached for hours) says too little to go on.
    private static let minQuarters = 4
    /// 0.1 mm in 15 minutes (0.4 mm an hour): drizzle you'd notice. Less is noise.
    private static let wetMm = 0.1

    /// The next 2 hours from the quarter in progress: when rain starts, or when it stops (dry for at
    /// least 30 minutes, so a short gap in a shower doesn't count), or that it keeps on. Nil when it's
    /// dry throughout, or when too little of the forecast is left.
    static func from(_ quarters: [QuarterHour], now: Date) -> NextRain? {
        guard let ahead = quartersAhead(quarters, now: now) else { return nil }
        func wet(_ index: Int) -> Bool { ahead.indices.contains(index) && isWet(ahead[index]) }
        guard wet(0) else {
            guard let start = ahead.indices.first(where: wet) else { return nil }
            return .starting(epochSeconds: ahead[start].epochSeconds, snow: ahead[start].snowfallCm > 0)
        }
        let snow = ahead[0].snowfallCm > 0
        guard let stop = ahead.indices.dropFirst().first(where: { !wet($0) && !wet($0 + 1) }) else {
            return .continuing(snow: snow)
        }
        return .stopping(epochSeconds: ahead[stop].epochSeconds, snow: snow)
    }

    /// The next 2 hours from the quarter in progress, or nil when too little of the forecast is left.
    private static func quartersAhead(_ quarters: [QuarterHour], now: Date) -> [QuarterHour]? {
        let nowEpoch = Int(now.timeIntervalSince1970)
        let ahead = Array(quarters.filter { $0.epochSeconds + quarterHourSeconds > nowEpoch }.prefix(quartersAhead))
        return ahead.count >= minQuarters ? ahead : nil
    }

    private static func isWet(_ quarter: QuarterHour) -> Bool { quarter.precipitationMm >= wetMm }

    /// The quarter in progress by the 15-minute forecast, when there's enough of it to go on (as for
    /// `from`): nil otherwise, as for cities on the OpenWeather forecast, which has none. The
    /// 15-minute forecast is what the next-rain line reads, so it has the last word on whether it's
    /// raining now: the hourly chance covers the whole hour, and the reading can lag a shower. Same as
    /// Android's `quarterNow`.
    static func quarterNow(_ forecast: [DayForecast], at now: Date) -> QuarterHour? {
        quartersAhead(forecast.first?.quarterHours ?? [], now: now)?.first
    }

    /// Whether rain or snow is falling now by the 15-minute forecast (`quarterNow`), or nil without one.
    static func rainingNow(_ forecast: [DayForecast], at now: Date) -> Bool? {
        quarterNow(forecast, at: now).map { isWet($0) }
    }

    /// Up to 2.5 mm an hour is light rain, up to 7.6 moderate, as in the WMO codes' words.
    private static let lightMmPerQuarter = 2.5 / 4
    private static let moderateMmPerQuarter = 7.6 / 4

    /// The rain or snow the 15-minute forecast has falling now, as a condition with the WMO codes' own
    /// words ("light rain", "heavy snow") and icon, by day or night (`isDay`); nil when it's dry now
    /// or there's no 15-minute forecast. The same light, moderate and heavy steps as Android's
    /// `withRainNow`.
    static func conditionNow(_ forecast: [DayForecast], at now: Date, isDay: Bool) -> WmoWeatherCodes.Condition? {
        guard let quarter = quarterNow(forecast, at: now), isWet(quarter) else { return nil }
        let step = quarter.precipitationMm <= lightMmPerQuarter ? 0 : quarter.precipitationMm <= moderateMmPerQuarter ? 1 : 2
        // WMO 61, 63, 65 are light, moderate and heavy rain; 71, 73, 75 the same for snow.
        let code = (quarter.snowfallCm > 0 ? 71 : 61) + 2 * step
        return WmoWeatherCodes.condition(code, isDay: isDay)
    }

    /// The line, with the time on the hour as "3 PM", as on the walk card and the hourly strip. The
    /// rain outlook's headline and the rain alert's title use the same words.
    func line(timeZone: TimeZone) -> String {
        switch self {
        case let .starting(epoch, snow):
            let time = WeatherFormatting.clockTime(epoch, timeZone: timeZone)
            return snow
                ? String(localized: "Snow starting around \(time)", comment: "Next rain line. The argument is a time.")
                : String(localized: "Rain starting around \(time)", comment: "Next rain line. The argument is a time.")
        case let .stopping(epoch, snow):
            let time = WeatherFormatting.clockTime(epoch, timeZone: timeZone)
            return snow
                ? String(localized: "Snow stopping around \(time)", comment: "Next rain line. The argument is a time.")
                : String(localized: "Rain stopping around \(time)", comment: "Next rain line. The argument is a time.")
        case let .continuing(snow):
            return snow
                ? String(localized: "Snow for the next 2 hours", comment: "Next rain line")
                : String(localized: "Rain for the next 2 hours", comment: "Next rain line")
        }
    }

    var isSnow: Bool {
        switch self {
        case let .starting(_, snow), let .stopping(_, snow), let .continuing(snow): snow
        }
    }
}

extension CurrentWeather {
    /// The reading as the screen and the notifications show it: when the 15-minute forecast has rain
    /// or snow falling now and the reading doesn't, its condition, words and icon say so ("Rain",
    /// "light rain", the rain icon by day or night), so nothing beside a "Rain for the next 2 hours"
    /// line says it's dry. The reading's own rain, drizzle, snow or storm stands. Same as Android's
    /// `withRainNow`.
    func withRainNow(_ forecast: [DayForecast], at now: Date) -> CurrentWeather {
        if WalkAdvisor.isPrecipitating(conditionMain: conditionMain) { return self }
        guard let condition = NextRain.conditionNow(forecast, at: now, isDay: !iconCode.hasSuffix("n")) else { return self }
        return CurrentWeather(
            cityName: cityName,
            conditionMain: condition.main,
            description: condition.description,
            iconCode: condition.iconCode,
            temperature: temperature,
            feelsLike: feelsLike,
            tempMin: tempMin,
            tempMax: tempMax,
            humidityPercent: humidityPercent,
            pressureHpa: pressureHpa,
            windSpeed: windSpeed,
            windDeg: windDeg,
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

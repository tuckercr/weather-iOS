import Foundation
@preconcurrency import SunnyMistyRules

/// What the next 2 hours hold, for the one line under the top card: "Rain starting around 3:15 PM".
/// The rules are the shared module's (`NextRain.kt`); the words are the app's.
enum NextRain: Equatable {
    case starting(epochSeconds: Int, snow: Bool)
    case stopping(epochSeconds: Int, snow: Bool)
    /// Falling now and for the whole 2 hours.
    case continuing(snow: Bool)

    /// How far the 15-minute forecast is read ahead: 2 hours.
    static let lookaheadSeconds = Int(NextRainKt.NEXT_RAIN_LOOKAHEAD_SECONDS)

    /// The next 2 hours from the quarter in progress: when rain starts, or when it stops (dry for at
    /// least 30 minutes), or that it keeps on. Nil when it's dry throughout, or when too little of the
    /// forecast is left. The shared `nextRain`.
    static func from(_ quarters: [QuarterHour], now: Date) -> NextRain? {
        NextRainKt.nextRain(quarters: quarters.map(\.shared), nowEpochSeconds: Shared.epoch(now)).flatMap(NextRain.init)
    }

    /// The quarter in progress by the 15-minute forecast, when there's enough of it to go on; nil
    /// otherwise, as for cities on the OpenWeather forecast, which has none. The shared `quarterNow`.
    static func quarterNow(_ forecast: [DayForecast], at now: Date) -> QuarterHour? {
        NextRainKt.quarterNow(forecast: forecast.map(\.shared), nowEpochSeconds: Shared.epoch(now)).map {
            QuarterHour(epochSeconds: Int($0.epochSeconds), precipitationMm: $0.precipitationMm, snowfallCm: $0.snowfallCm)
        }
    }

    /// Whether rain or snow is falling now by the 15-minute forecast (`quarterNow`), or nil without one.
    static func rainingNow(_ forecast: [DayForecast], at now: Date) -> Bool? {
        NextRainKt.rainingNow(forecast: forecast.map(\.shared), nowEpochSeconds: Shared.epoch(now))?.boolValue
    }

    /// The rain or snow the 15-minute forecast has falling now (the shared `rainNow`), as a condition
    /// with the WMO codes' own words ("light rain", "heavy snow") and icon, by day or night (`isDay`);
    /// nil when it's dry now or there's no 15-minute forecast.
    static func conditionNow(_ forecast: [DayForecast], at now: Date, isDay: Bool) -> WmoWeatherCodes.Condition? {
        NextRainKt.rainNow(forecast: forecast.map(\.shared), nowEpochSeconds: Shared.epoch(now)).map { condition($0, isDay: isDay) }
    }

    /// WMO 61, 63, 65 are light, moderate and heavy rain; 71, 73, 75 the same for snow.
    fileprivate static func condition(_ rain: RainNow, isDay: Bool) -> WmoWeatherCodes.Condition {
        WmoWeatherCodes.condition((rain.snow ? 71 : 61) + 2 * Int(rain.intensity.ordinal), isDay: isDay)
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

extension NextRain {
    init?(_ rain: any Shared.NextRain) {
        switch rain {
        case let starting as NextRainStarting: self = .starting(epochSeconds: Int(starting.epochSeconds), snow: starting.snow)
        case let stopping as NextRainStopping: self = .stopping(epochSeconds: Int(stopping.epochSeconds), snow: stopping.snow)
        case let continuing as NextRainContinuing: self = .continuing(snow: continuing.snow)
        default: return nil
        }
    }

    var shared: any Shared.NextRain {
        switch self {
        case let .starting(epoch, snow): NextRainStarting(epochSeconds: Int64(epoch), snow: snow)
        case let .stopping(epoch, snow): NextRainStopping(epochSeconds: Int64(epoch), snow: snow)
        case let .continuing(snow): NextRainContinuing(snow: snow)
        }
    }
}

extension CurrentWeather {
    /// The reading as the screen and the notifications show it: when the 15-minute forecast has rain
    /// or snow falling now and the reading doesn't, its condition, words and icon say so ("Rain",
    /// "light rain", the rain icon by day or night), so nothing beside a "Rain for the next 2 hours"
    /// line says it's dry. The reading's own rain, drizzle, snow or storm stands. The shared
    /// `withRainNow`, in the app's words.
    func withRainNow(_ forecast: [DayForecast], at now: Date) -> CurrentWeather {
        let days = forecast.map(\.shared)
        let shared = shared
        // The words come from NextRain.condition below, so the shared rule's are left empty.
        let wet = shared.withRainNow(forecast: days, nowEpochSeconds: Shared.epoch(now)) { _ in "" }
        guard wet !== shared, let rain = NextRainKt.rainNow(forecast: days, nowEpochSeconds: Shared.epoch(now)) else { return self }
        let condition = NextRain.condition(rain, isDay: !wet.iconCode.hasSuffix("n"))
        return CurrentWeather(
            cityName: cityName,
            conditionMain: wet.conditionMain,
            description: condition.description,
            iconCode: wet.iconCode,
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

import Foundation
@preconcurrency import SunnyMistyRules

/// Handling of cached weather on screen, while a refresh is under way or after one fails. The rules
/// are the shared module's (`StaleWeather.kt`); the words are the app's.
enum StaleWeather {
    /// How often old weather is re-checked against the cutoff while a refresh keeps failing.
    static let recheckInterval: Duration = .seconds(5 * 60)

    /// True when this reading is too old to show as the current conditions (3 hours); unknown age
    /// counts as fresh.
    static func isTooOldToShowAsNow(_ weather: CurrentWeather, now: Date) -> Bool {
        weather.shared.isTooOldToShowAsNow(nowEpochSeconds: Shared.epoch(now))
    }

    /// `weather.iconCode` with its day or night ending ("d" or "n") for `now` rather than for when the
    /// reading was taken, from the city's sunrise and sunset by time of day.
    static func iconCode(_ weather: CurrentWeather, at now: Date) -> String {
        weather.shared.iconCodeAt(nowEpochSeconds: Shared.epoch(now))
    }

    /// `weather` with its sunrise and sunset moved onto today in the city when they're from an
    /// earlier day (a reading cached yesterday), so the Daylight tile and the walk card go by today's
    /// sun, as the hero does.
    static func withSunTimesToday(_ weather: CurrentWeather, at now: Date) -> CurrentWeather {
        let shared = weather.shared
        let today = shared.withSunTimesToday(nowEpochSeconds: Shared.epoch(now))
        return today === shared ? weather : CurrentWeather(today)
    }

    /// Whether it's dark in the city at `now` by `weather`'s sun times. False without them, or when
    /// they don't make a day (polar day or night), leaving it to the forecast's icons.
    static func isDark(_ weather: CurrentWeather, at now: Date) -> Bool {
        weather.shared.isDarkAt(nowEpochSeconds: Shared.epoch(now))
    }

    /// The cached forecast's slot in progress at `now`, as current conditions, with everything the
    /// forecast doesn't have from `weather`. Nil when the forecast doesn't cover now.
    static func forecastAsCurrent(_ weather: CurrentWeather, forecast: [DayForecast], now: Date) -> CurrentWeather? {
        StaleWeatherKt.forecastAsCurrent(weather: weather.shared, forecast: forecast.map(\.shared), nowEpochSeconds: Shared.epoch(now))
            .map(CurrentWeather.init)
    }

    /// OpenWeather's condition group for an icon code ("10d" is rain), as `CurrentWeather.conditionMain`.
    static func conditionMain(forIcon iconCode: String) -> String {
        StaleWeatherKt.conditionMainForIcon(iconCode: iconCode)
    }

    /// When `weather` was observed: "10:10 AM" today, "yesterday at 10:10 AM", or "Sat at 10:10 AM",
    /// in the city's own date (the shared `readingDay`). Nil when the observation time isn't known.
    static func readingTime(_ weather: CurrentWeather, now: Date) -> String? {
        guard let observedAt = weather.observedAtEpoch else { return nil }
        let time = WeatherFormatting.epochTime(observedAt, timeZone: weather.timeZone)
        let day = StaleWeatherKt.readingDay(
            epochSeconds: Int64(observedAt),
            utcOffsetSeconds: Shared.offset(weather.timeZone, at: now),
            nowEpochSeconds: Shared.epoch(now)
        )
        if day is ReadingDayToday { return time }
        if day is ReadingDayYesterday {
            return String(localized: "yesterday at \(time)", comment: "When an old reading was taken. The argument is a time.")
        }
        let formatter = DateFormatter()
        formatter.timeZone = weather.timeZone
        formatter.locale = .current
        formatter.dateFormat = "EEE"
        let weekday = formatter.string(from: Date(timeIntervalSince1970: TimeInterval(observedAt)))
        return String(localized: "\(weekday) at \(time)", comment: "When an old reading was taken: a short weekday name, then a time")
    }
}

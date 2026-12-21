import Foundation
@preconcurrency import SunnyMistyRules

extension DayForecast {
    /// Whether this is `date`'s day in `timeZone` (the city's): by its hours' timestamps, or by its
    /// label for a forecast cached before they were recorded. What the screen and the notifications
    /// both find today by. The shared `isDayOf`.
    func isDay(of date: Date, in timeZone: TimeZone) -> Bool {
        shared.isDayOf(epochSeconds: Shared.epoch(date), utcOffsetSeconds: Shared.offset(timeZone, at: date), legacyLabel: WeatherFormatting.todayLabel(timeZone: timeZone, on: date))
    }
}

extension [DayForecast] {
    /// The forecast for `date`'s day in `timeZone` (the city's); nil beyond the forecast. The shared
    /// `dayOf`.
    func day(of date: Date, in timeZone: TimeZone) -> DayForecast? {
        let shared = map(\.shared)
        let day = ForecastDaysKt.dayOf(shared, epochSeconds: Shared.epoch(date), utcOffsetSeconds: Shared.offset(timeZone, at: date), legacyLabel: WeatherFormatting.todayLabel(timeZone: timeZone, on: date))
        return day.flatMap { day in shared.firstIndex { $0 === day }.map { self[$0] } }
    }
}

import XCTest
@testable import Cats_Dogs

@MainActor
final class StaleWeatherTests: XCTestCase {
    // 2026-01-01T12:00:00Z, a Thursday.
    private let noon = 1_767_268_800
    private let hour = 3_600

    func testTheForecastHourInProgressStandsInForAnOldReading() throws {
        let forecast = [
            day(tempMin: 2, tempMax: 9, slots: [slot(noon, 5, icon: "04d"), slot(noon + hour, 7, icon: "10d")]),
        ]
        let old = weather(observedAt: noon - 20 * hour)

        let shown = try XCTUnwrap(StaleWeather.forecastAsCurrent(old, forecast: forecast, now: date(noon + hour + 600)))

        XCTAssertEqual(shown.temperature, 7)
        XCTAssertEqual(shown.iconCode, "10d")
        XCTAssertEqual(shown.conditionMain, "Rain")
        XCTAssertEqual(shown.tempMin, 2)
        XCTAssertEqual(shown.tempMax, 9)
        XCTAssertNil(shown.visibilityMeters, "Visibility isn't forecast")
        XCTAssertEqual(shown.cityName, "Austin")
        XCTAssertEqual(shown.observedAtEpoch, old.observedAtEpoch)
    }

    func testReadingTimeSaysTodayYesterdayOrTheDayInTheCitysOwnDate() {
        let reading = weather(observedAt: noon)

        XCTAssertEqual(StaleWeather.readingTime(reading, now: date(noon + 2 * hour)), "12:00 PM")
        XCTAssertEqual(StaleWeather.readingTime(reading, now: date(noon + 24 * hour)), "yesterday at 12:00 PM")
        XCTAssertEqual(StaleWeather.readingTime(reading, now: date(noon + 72 * hour)), "Thu at 12:00 PM")
        // 21:00 on the 1st in Tokyo; by 09:30 on the 2nd there, it's yesterday.
        var tokyo = reading
        tokyo.timezoneOffsetSeconds = 9 * hour
        XCTAssertEqual(StaleWeather.readingTime(tokyo, now: date(noon + 12 * hour + 1_800)), "yesterday at 9:00 PM")
        XCTAssertNil(StaleWeather.readingTime(weather(observedAt: nil), now: date(noon)))
    }

    private func date(_ epoch: Int) -> Date { Date(timeIntervalSince1970: TimeInterval(epoch)) }

    private func weather(
        observedAt: Int?,
        iconCode: String = "01d",
        sunrise: Int? = nil,
        sunset: Int? = nil,
        offset: Int = 0
    ) -> CurrentWeather {
        CurrentWeather(
            cityName: "Austin",
            conditionMain: "Clear",
            description: "Clear sky",
            iconCode: iconCode,
            temperature: 20,
            feelsLike: 20,
            tempMin: 15,
            tempMax: 25,
            humidityPercent: 40,
            pressureHpa: 1013,
            windSpeed: 3,
            windDeg: 90,
            visibilityMeters: 10_000,
            cloudPercent: 10,
            units: .metric,
            sunriseEpoch: sunrise,
            sunsetEpoch: sunset,
            timezoneOffsetSeconds: offset,
            observedAtEpoch: observedAt
        )
    }

    private func day(tempMin: Double = 0, tempMax: Double = 10, slots: [HourlySlot]) -> DayForecast {
        DayForecast(
            dateLabel: "Thu, Jan 1",
            conditionMain: "Clouds",
            description: "cloudy",
            iconCode: "03d",
            temperature: 5,
            feelsLike: 5,
            tempMin: tempMin,
            tempMax: tempMax,
            units: .metric,
            hourlySlots: slots
        )
    }

    private func slot(_ epoch: Int, _ temperature: Double, icon: String = "01d") -> HourlySlot {
        HourlySlot(
            timeLabel: String(epoch),
            iconCode: icon,
            description: "forecast",
            temperature: temperature,
            feelsLike: temperature,
            windSpeed: 2,
            windDeg: 0,
            humidity: 60,
            pressure: 1010,
            units: .metric,
            epochSeconds: epoch
        )
    }

    // MARK: - Today's sun

    /// Midnight UTC; these readings are in UTC.
    private let dayStart = fixtureDayStart

    func testSunTimesFromAnEarlierDayMoveOntoToday() {
        // Cached yesterday evening with yesterday's sun (07:00 and 16:30, UTC), shown at 10:00 today.
        let day = 86_400
        let reading = weather(observedAt: dayStart - 3 * 3600, iconCode: "01n", sunrise: dayStart - day + 7 * 3600,
                              sunset: dayStart - day + 16 * 3600 + 1800)
        let moved = StaleWeather.withSunTimesToday(reading, at: date(dayStart + 10 * 3600))

        XCTAssertEqual(moved.sunriseEpoch, dayStart + 7 * 3600)
        XCTAssertEqual(moved.sunsetEpoch, dayStart + 16 * 3600 + 1800)
        XCTAssertFalse(StaleWeather.isDark(moved, at: date(dayStart + 10 * 3600)))
        // Left as it was, yesterday's sunset would say it's dark at 10 AM.
        XCTAssertTrue(StaleWeather.isDark(reading, at: date(dayStart + 10 * 3600)))
    }

}

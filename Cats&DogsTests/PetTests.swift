import XCTest
@testable import Cats_Dogs

@MainActor
final class PetMoodTests: XCTestCase {
    func testCaptionIsStableForADayAndEveryMoodHasOne() {
        let date = Date(timeIntervalSince1970: TimeInterval(fixtureDayStart))
        let utc = TimeZone(identifier: "UTC")!
        for mood in PetMood.allCases {
            for part in [NightPart.evening, .lateNight, .beforeDawn] {
                XCTAssertFalse(mood.captions(nightPart: part).isEmpty)
            }
            // 12:00 and 13:00 UTC: the same day and, at night, the same part of it.
            let noon = date.addingTimeInterval(12 * 3600)
            XCTAssertEqual(mood.caption(on: noon, timeZone: utc), mood.caption(on: noon.addingTimeInterval(3600), timeZone: utc))
        }
    }

    func testNightIsSplitByTheCitysLocalHour() {
        XCTAssertEqual(NightPart(hour: 19), .evening)
        XCTAssertEqual(NightPart(hour: 22), .evening)
        XCTAssertEqual(NightPart(hour: 23), .lateNight)
        XCTAssertEqual(NightPart(hour: 3), .lateNight)
        XCTAssertEqual(NightPart(hour: 5), .beforeDawn)
        XCTAssertEqual(NightPart(hour: 7), .beforeDawn)
    }

    func testTheEveningStrollCaptionNeverShowsInTheSmallHours() {
        let threeAM = ISO8601DateFormatter().date(from: "2026-10-26T03:00:00Z")!
        let utc = TimeZone(identifier: "UTC")!
        for day in 0 ..< 4 {
            let caption = PetMood.night.caption(on: threeAM.addingTimeInterval(Double(day) * 86_400), timeZone: utc)
            XCTAssertFalse(caption.contains("stroll"), caption)
        }
    }

    func testWithoutADogNoCaptionMentionsWalksOrPaws() {
        for mood in PetMood.allCases {
            for part in [NightPart.evening, .lateNight, .beforeDawn] {
                let captions = mood.captions(nightPart: part, hasDog: false)
                XCTAssertFalse(captions.isEmpty)
                for caption in captions {
                    XCTAssertNil(caption.range(of: "walk|stroll|paws|dog", options: [.regularExpression, .caseInsensitive]), caption)
                }
            }
        }
    }

    func testTheDogWalkingSettingPicksTheCaptionList() {
        XCTAssertTrue(PetMood.cloudy.captions().contains("No sun, no problem. Still time for a stroll."))
        XCTAssertTrue(PetMood.cloudy.captions(hasDog: false).contains("No sun, no problem. The birds are still out, says Misty."))
        // Storm has no walks, so it keeps its list.
        XCTAssertEqual(PetMood.storm.captions(hasDog: false), PetMood.storm.captions())
        let noon = Date(timeIntervalSince1970: TimeInterval(fixtureDayStart + 12 * 3600))
        let caption = PetMood.cloudy.caption(on: noon, timeZone: TimeZone(identifier: "UTC")!, hasDog: false)
        XCTAssertTrue(PetMood.cloudy.captions(hasDog: false).contains(caption))
    }

    // MARK: - Cloudy captions

    private static let partlyCloudyDog = [
        "Bit of sun, bit of cloud. Good sniffing weather.",
        "Sun in, sun out. Sunny is ready either way.",
        "Misty has found the one sunny spot on the floor.",
    ]
    private static let partlyCloudyNoDog = [
        "Bit of sun, bit of cloud. Misty is chasing the sunny patches.",
        "Sun in, sun out. Misty is supervising from the window.",
        "Misty has found the one sunny spot on the floor.",
    ]

    func testAPartlyCloudySkyPicksTheBrighterCaptions() {
        XCTAssertEqual(PetMood.cloudy.captions(partlyCloudy: true), Self.partlyCloudyDog)
        XCTAssertEqual(PetMood.cloudy.captions(hasDog: false, partlyCloudy: true), Self.partlyCloudyNoDog)
        let utc = TimeZone(identifier: "UTC")!
        let noon = Date(timeIntervalSince1970: TimeInterval(fixtureDayStart + 12 * 3600))
        for day in 0 ..< 3 {
            let date = noon.addingTimeInterval(Double(day) * 86_400)
            XCTAssertTrue(Self.partlyCloudyDog.contains(PetMood.cloudy.caption(on: date, timeZone: utc, partlyCloudy: true)))
            XCTAssertTrue(Self.partlyCloudyNoDog.contains(PetMood.cloudy.caption(on: date, timeZone: utc, hasDog: false, partlyCloudy: true)))
        }
        // The first two with a dog suggest a walk now.
        XCTAssertTrue(PetMood.walkSuggestions.isSuperset(of: Self.partlyCloudyDog.prefix(2)))
        XCTAssertFalse(PetMood.walkSuggestions.contains(Self.partlyCloudyDog[2]))
    }

    func testAGreySkyKeepsTheCloudyCaptionsAndOtherMoodsIgnoreTheSky() {
        XCTAssertEqual(PetMood.cloudy.captions(), [
            "A bit grey, but Sunny is still keen for a walk.",
            "Nap weather, says Misty.",
            "No sun, no problem. Still time for a stroll.",
        ])
        XCTAssertEqual(PetMood.cloudy.captions(hasDog: false), [
            "A bit grey. Misty says it's a blanket sort of day.",
            "Nap weather, says Misty.",
            "No sun, no problem. The birds are still out, says Misty.",
        ])
        for mood in PetMood.allCases where mood != .cloudy {
            XCTAssertEqual(mood.captions(partlyCloudy: true), mood.captions())
            XCTAssertEqual(mood.captions(hasDog: false, partlyCloudy: true), mood.captions(hasDog: false))
        }
    }

    func testTheNapCaptionNeverShowsBeforeNoonInTheCity() {
        let utc = TimeZone(identifier: "UTC")!
        // 1 Jan: the daily pick lands on the nap caption, which shows from 12:00.
        let dayStart = Date(timeIntervalSince1970: TimeInterval(fixtureDayStart))
        for hasDog in [true, false] {
            XCTAssertEqual(PetMood.cloudy.caption(on: dayStart.addingTimeInterval(12 * 3600), timeZone: utc, hasDog: hasDog), "Nap weather, says Misty.")
            XCTAssertEqual(PetMood.cloudy.caption(on: dayStart.addingTimeInterval(17 * 3600), timeZone: utc, hasDog: hasDog), "Nap weather, says Misty.")
            for day in 0 ..< 7 {
                for hour in 0 ..< 12 {
                    let date = dayStart.addingTimeInterval(Double(day * 24 + hour) * 3600 + 59 * 60)
                    XCTAssertNotEqual(PetMood.cloudy.caption(on: date, timeZone: utc, hasDog: hasDog), "Nap weather, says Misty.")
                }
            }
        }
        // A wait for a walk leaves only the nap among the dog's grey captions; before noon the
        // no-dog captions stand in, still without the nap.
        let wait = WalkCheck([WalkFactor(reason: .rain(likely: true), level: .wait)])
        for day in 0 ..< 7 {
            for hour in 0 ..< 12 {
                let date = dayStart.addingTimeInterval(Double(day * 24 + hour) * 3600)
                XCTAssertNotEqual(PetMood.cloudy.caption(on: date, timeZone: utc, walk: wait), "Nap weather, says Misty.")
            }
        }
        XCTAssertEqual(PetMood.cloudy.caption(on: dayStart.addingTimeInterval(12 * 3600), timeZone: utc, walk: wait), "Nap weather, says Misty.")
        // 12:00 UTC is 7 AM in New York: still the morning there.
        let newYork = TimeZone(identifier: "America/New_York")!
        XCTAssertNotEqual(PetMood.cloudy.caption(on: dayStart.addingTimeInterval(12 * 3600), timeZone: newYork), "Nap weather, says Misty.")
        XCTAssertEqual(PetMood.afternoonOnly, ["Nap weather, says Misty."])
    }

    func testFogHasItsOwnCaptionsOnAGreyDayWithAndWithoutADog() {
        XCTAssertEqual(PetMood.cloudy.captions(foggy: true), [
            "Misty's kind of weather. Sunny's nose knows the way.",
            "Can't see the end of the garden. Misty says it's still there.",
            "Foggy out. Sunny's staying close on the lead.",
        ])
        XCTAssertEqual(PetMood.cloudy.captions(hasDog: false, foggy: true), [
            "Misty's kind of weather. She was named for it.",
            "Can't see the end of the garden. Misty says it's still there.",
            "Foggy out. Misty is watching it drift past the window.",
        ])
        // The first and last with a dog suggest a walk now.
        let fog = PetMood.cloudy.captions(foggy: true)
        XCTAssertTrue(PetMood.walkSuggestions.contains(fog[0]))
        XCTAssertFalse(PetMood.walkSuggestions.contains(fog[1]))
        XCTAssertTrue(PetMood.walkSuggestions.contains(fog[2]))
    }

    func testColdFogAndAFoggyNightKeepTheirOwnMoodsCaptions() {
        XCTAssertEqual(PetMood.cold.captions(foggy: true), PetMood.cold.captions())
        XCTAssertEqual(PetMood.night.captions(nightPart: .lateNight, foggy: true), PetMood.night.captions(nightPart: .lateNight))
    }

    func testThePartlyCloudyFlagReadsTheSkyAsMistysViewDoes() {
        // A few clouds is partly cloudy; overcast, mostly cloudy and mist are not.
        XCTAssertTrue(PetMood.isPartlyCloudy(weather("Clouds", icon: "02d", clouds: 20), showingForecast: false))
        XCTAssertTrue(PetMood.isPartlyCloudy(weather("Clear", icon: "01d", clouds: 0), showingForecast: false))
        XCTAssertFalse(PetMood.isPartlyCloudy(weather("Clouds", icon: "04d", clouds: 95), showingForecast: false))
        XCTAssertFalse(PetMood.isPartlyCloudy(weather("Clouds", icon: "03d", clouds: 70), showingForecast: false))
        XCTAssertFalse(PetMood.isPartlyCloudy(weather("Mist", icon: "50d", clouds: 20), showingForecast: false))
        // A forecast hour standing in has no cloud cover, so its icon decides.
        XCTAssertTrue(PetMood.isPartlyCloudy(weather("Clouds", icon: "02d", clouds: 95), showingForecast: true))
        XCTAssertFalse(PetMood.isPartlyCloudy(weather("Clouds", icon: "04d", clouds: 20), showingForecast: true))
    }

    private func weather(_ main: String, icon: String, clouds: Int) -> CurrentWeather {
        CurrentWeather(
            cityName: "London", conditionMain: main, description: main, iconCode: icon,
            temperature: 9, feelsLike: 8, tempMin: 6, tempMax: 11, humidityPercent: 70, pressureHpa: 1013,
            windSpeed: 3, windDeg: 180, visibilityMeters: 10_000, cloudPercent: clouds, units: .metric,
            sunriseEpoch: nil, sunsetEpoch: nil, timezoneOffsetSeconds: 0
        )
    }

    func testTheCaptionFollowsTheCitysTimeZoneNotTheDevices() {
        // 03:00 UTC is 12:00 in Tokyo: a night caption there is evening's, here it's late night's.
        let date = ISO8601DateFormatter().date(from: "2026-10-26T03:00:00Z")!
        let lateNight = PetMood.night.captions(nightPart: .lateNight)
        XCTAssertTrue(lateNight.contains(PetMood.night.caption(on: date, timeZone: TimeZone(identifier: "UTC")!)))
        XCTAssertFalse(lateNight.contains(PetMood.night.caption(on: date, timeZone: TimeZone(identifier: "Asia/Tokyo")!)))
    }
}

@MainActor
final class WalkAdvisorTests: XCTestCase {

    /// 2026-10-13 12:00 in New York (UTC-4), as a UTC epoch.
    private let noonInNewYork = 1_791_907_200

    // MARK: - Dropping past slots

    func testPastSlotsAreDroppedAndTheOneInProgressIsKept() {
        let slots = (0 ..< 5).map { slot("\($0)", 18, rain: 0, hour: 12, epoch: noonInNewYork + ($0 - 2) * 3600) }

        let upcoming = slots.upcoming(from: Date(timeIntervalSince1970: TimeInterval(noonInNewYork + 1800)))

        XCTAssertEqual(upcoming.map(\.timeLabel), ["2", "3", "4"])
    }

    func testThreeHourlySlotsKeepTheBlockInProgress() {
        let slots = (0 ..< 4).map { slot("\($0)", 18, rain: 0, hour: 12, epoch: noonInNewYork + $0 * 3 * 3600) }

        let upcoming = slots.upcoming(from: Date(timeIntervalSince1970: TimeInterval(noonInNewYork + 4 * 3600)))

        XCTAssertEqual(upcoming.map(\.timeLabel), ["1", "2", "3"])
    }

    func testAForecastThatHasNotStartedYetIsKeptWhole() {
        let slots = (0 ..< 3).map { slot("\($0)", 18, rain: 0, hour: 12, epoch: noonInNewYork + $0 * 3600) }

        XCTAssertEqual(slots.upcoming(from: Date(timeIntervalSince1970: TimeInterval(noonInNewYork - 600))), slots)
    }

    func testSlotsWithoutTimestampsAreKept() {
        let slots = [slot("3 PM", 18, rain: 0), slot("6 PM", 18, rain: 0)]

        XCTAssertEqual(slots.upcoming(from: Date()), slots)
    }

    // MARK: After a walk now

    func testTheCardSaysWhatComesNext() {
        XCTAssertEqual(WalkCardContent.outlookLine(.until(time: "5 PM", change: .storms)), "Good until 5 PM, then storms.")
        XCTAssertEqual(WalkCardContent.outlookLine(.until(time: "5 PM", change: .maybeRain)), "Good until 5 PM, then maybe rain.")
        XCTAssertEqual(WalkCardContent.outlookLine(.darkIn(hours: 0)), "Getting dark soon.")
        XCTAssertEqual(WalkCardContent.outlookLine(.darkIn(hours: 1)), "Gets dark in about an hour.")
        XCTAssertEqual(WalkCardContent.outlookLine(.darkIn(hours: 3)), "Gets dark in about 3 hours.")
    }

    private func slot(
        _ label: String,
        _ temp: Double,
        rain: Int,
        units: WeatherUnits = .metric,
        pavement: Double? = nil,
        hour: Int? = nil,
        epoch: Int? = nil,
        icon: String = "01d",
        feelsLike: Double? = nil,
        airBand: Int? = nil,
        wind: Double = 1
    ) -> HourlySlot {
        var slot = HourlySlot(
            timeLabel: label,
            iconCode: icon,
            description: "clear",
            temperature: temp,
            feelsLike: feelsLike ?? temp,
            windSpeed: wind,
            windDeg: 0,
            humidity: 50,
            pressure: 1013,
            units: units,
            precipitationChance: rain,
            pavementTemperature: pavement,
            localHour: hour ?? Self.hourOf(label),
            epochSeconds: epoch
        )
        // The lowest US index in the band.
        slot.airQuality = airBand.map {
            AirQuality(index: Int(AirQuality.Scale.us.bandEdges[$0]) + ($0 == 0 ? 0 : 1), scale: .us, mainPollutant: nil)
        }
        return slot
    }

    /// Test-only: reads the hour from a "3 PM"-style label.
    private static func hourOf(_ label: String) -> Int? {
        let parts = label.split(separator: " ")
        guard parts.count == 2, let h = Int(parts[0]) else { return nil }
        return h % 12 + (parts[1] == "PM" ? 12 : 0)
    }
}

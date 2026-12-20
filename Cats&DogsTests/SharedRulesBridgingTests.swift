import XCTest
@preconcurrency import SunnyMistyRules
@testable import Cats_Dogs

/// The adapter between the app's Swift types and the shared rules (`SharedRules+Bridging.swift`):
/// the rules themselves are tested in tuckercr/sunny-misty-shared.
@MainActor
final class SharedRulesBridgingTests: XCTestCase {
    /// "PAVEMENT_OK" and "pavementOK" are the same case.
    private func names(_ cases: [some Any]) -> [String] {
        cases.map { "\($0)".lowercased().replacingOccurrences(of: "_", with: "") }
    }

    private func shared(_ names: [String]) -> [String] {
        names.map { $0.lowercased().replacingOccurrences(of: "_", with: "") }
    }

    func testMirroredEnumsHaveTheSharedCasesInTheSameOrder() {
        XCTAssertEqual(names(WalkLevel.allCases), shared(Shared.WalkLevel.entries.map(\.name)))
        XCTAssertEqual(names(WalkRating.allCases), shared(Shared.WalkRating.entries.map(\.name)))
        XCTAssertEqual(names(WalkChange.allCases), shared(Shared.WalkChange.entries.map(\.name)))
        XCTAssertEqual(names(TodayDetails.PavementBand.allCases), shared(Shared.PavementBand.entries.map(\.name)))
        XCTAssertEqual(names(HeroSmoke.allCases), shared(Shared.HeroSmoke.entries.map(\.name)))
        XCTAssertEqual(names(AirQuality.Pollutant.allCases), shared(SunnyMistyRules.AirQuality.Pollutant.entries.map(\.name)))
        XCTAssertEqual(names(PetMood.allCases), shared(Shared.PetMood.entries.map(\.name)))
        XCTAssertEqual(ReviewPromptMoment.allCases.map(\.rawValue), SunnyMistyRules.ReviewPromptMoment.entries.map(\.key))
        XCTAssertEqual(names(TodayDetails.VisibilityBand.allCases), shared(Shared.VisibilityBand.entries.map(\.name)))
        XCTAssertEqual(names(TodayDetails.SkyCondition.allCases), shared(Shared.SkyCondition.entries.map(\.name)))
        XCTAssertEqual(names(TodayDetails.FeelsLikeBand.allCases), shared(Shared.FeelsLikeBand.entries.map(\.name)))
        XCTAssertEqual(names(TodayDetails.FluffLevel.allCases), shared(Shared.FluffLevel.entries.map(\.name)))
        XCTAssertEqual(names(SceneDecoration.allCases), shared(Shared.SceneDecoration.entries.map(\.name)))
        // The accessories are named for their pet in the shared rules.
        XCTAssertEqual(PetAccessory.allCases, [.umbrella, .sunglasses, .dogScarf, .catScarf, .witchHat, .bandana])
        XCTAssertEqual(
            SunnyMistyRules.PetAccessory.entries.map(\.name),
            ["UMBRELLA", "SUNNY_SUNGLASSES", "SUNNY_SCARF", "MISTY_SCARF", "MISTY_WITCH_HAT", "SUNNY_BANDANA"]
        )
    }

    func testAReadingRoundTrips() {
        let full = CurrentWeather(
            cityName: "Austin", conditionMain: "Rain", description: "light rain", iconCode: "10n",
            temperature: 18.5, feelsLike: 17.25, tempMin: 10, tempMax: 20, humidityPercent: 50, pressureHpa: 1013,
            windSpeed: 3.5, windDeg: 270, windGust: 9, visibilityMeters: 8000, cloudPercent: 75, units: .imperial,
            sunriseEpoch: 1_762_500_000, sunsetEpoch: 1_762_540_000, timezoneOffsetSeconds: -21600, observedAtEpoch: 1_762_516_000
        )
        XCTAssertEqual(CurrentWeather(full.shared), full)
        let bare = CurrentWeather(
            cityName: "Here", conditionMain: "Clear", description: "clear sky", iconCode: "01d",
            temperature: 18, feelsLike: 18, tempMin: 10, tempMax: 20, humidityPercent: 50, pressureHpa: 1013,
            windSpeed: 1, windDeg: 0, visibilityMeters: nil, cloudPercent: 0, units: .metric,
            sunriseEpoch: nil, sunsetEpoch: nil
        )
        XCTAssertEqual(CurrentWeather(bare.shared), bare)
    }

    func testSlotsComeBackByIdentityInTheRulesOrder() {
        let slots = (0 ..< 4).map { i in
            HourlySlot(timeLabel: "\(i + 1) PM", iconCode: "01d", description: "", temperature: 0, feelsLike: 0,
                       windSpeed: 0, windDeg: 0, humidity: 0, pressure: 0, units: .metric, epochSeconds: 1000 + i * 3600)
        }
        let shared = slots.map(\.shared)
        XCTAssertEqual(slots.matching([shared[2], shared[0]], in: shared).map(\.timeLabel), ["3 PM", "1 PM"])
        // A copy the rule made has no match.
        XCTAssertEqual(slots.matching([slots[1].shared], in: shared), [])
    }

    func testClockTimesAreWrittenInTheCitysTimeAsTheHourLabelsRead() {
        // 2025-11-07 18:45 UTC, in a city 6 hours behind.
        let clock = TimeLabelClock(epochSeconds: 1_762_541_100, utcOffsetSeconds: -21600)
        XCTAssertEqual(clock.text.replacingOccurrences(of: "\u{202F}", with: " "), "12:45 PM")
        let onTheHour = TimeLabelClock(epochSeconds: 1_762_538_400, utcOffsetSeconds: -21600)
        XCTAssertEqual(onTheHour.text.replacingOccurrences(of: "\u{202F}", with: " "), "12 PM")
        XCTAssertEqual(TimeLabelSlot(label: "4 PM").text, "4 PM")
    }

    func testWalkAdviceRoundTrips() {
        let advice = WalkAdvice(
            rating: .okay,
            bestTimeLabel: "4 PM",
            pavementNow: 41.5,
            bestTimeIsTomorrow: true,
            outlook: .until(time: "2:45 PM", change: .maybeStorms),
            now: WalkCheck([
                WalkFactor(reason: .dark, level: .wait),
                WalkFactor(reason: .pavement(.warm), level: .wait),
                WalkFactor(reason: .air(band: 3, pollutant: .coarseParticles), level: .pottyOnly),
                WalkFactor(reason: .wind(force: 8), level: .pottyOnly),
            ]),
            warning: .storms(from: "6 PM"),
            bestTimeEndLabel: "7 PM",
            nextWindow: WalkWindow(startLabel: "9 PM", endLabel: nil, isTomorrow: true),
            isNight: true,
            isMorning: false
        )
        XCTAssertEqual(WalkAdvice(advice.shared), advice)
        XCTAssertEqual(WalkAdvice(rating: .great, bestTimeLabel: nil, outlook: .darkIn(hours: 2)).shared.outlook as? WalkOutlookDarkIn, WalkOutlookDarkIn(hours: 2))
        // The shared rules sort the factors worst first.
        XCTAssertEqual(advice.now.factors.map(\.level), [.pottyOnly, .pottyOnly, .wait, .wait])
        XCTAssertEqual(advice.now.reason, .wind(force: 8))
    }

    func testThresholdsRoundTrip() {
        var thresholds = PetWeatherThresholds.standard
        thresholds.windyForce = 6
        thresholds.airQualityEnabled = false
        thresholds.comfortC = 5 ... 22
        XCTAssertEqual(PetWeatherThresholds(thresholds.shared), thresholds)
    }
}

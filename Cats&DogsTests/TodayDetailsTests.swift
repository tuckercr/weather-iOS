import XCTest
@testable import Cats_Dogs

@MainActor
final class TodayDetailsTests: XCTestCase {

    func testVisibilityAtThe10KmCapHasNoNumberSoItNeverReads6Point2Miles() {
        XCTAssertNil(TodayDetails.visibilityDistance(meters: 10_000, inMiles: true))
        XCTAssertNil(TodayDetails.visibilityDistance(meters: 10_000, inMiles: false))
    }

    func testVisibilityIsWholeMilesOrKilometresFrom1KmUp() {
        XCTAssertEqual(TodayDetails.visibilityDistance(meters: 6_500, inMiles: true), "4 mi")
        XCTAssertEqual(TodayDetails.visibilityDistance(meters: 9_999, inMiles: true), "6 mi")
        XCTAssertEqual(TodayDetails.visibilityDistance(meters: 1_000, inMiles: true), "1 mi")
        XCTAssertEqual(TodayDetails.visibilityDistance(meters: 6_500, inMiles: false), "7 km")
    }

    func testUnder1KmVisibilityIsTenthsOfAMileOrMetresToTheNearest100() {
        XCTAssertEqual(TodayDetails.visibilityDistance(meters: 800, inMiles: true), "0.5 mi")
        XCTAssertEqual(TodayDetails.visibilityDistance(meters: 20, inMiles: true), "0.1 mi")
        XCTAssertEqual(TodayDetails.visibilityDistance(meters: 780, inMiles: false), "800 m")
        XCTAssertEqual(TodayDetails.visibilityDistance(meters: 20, inMiles: false), "100 m")
    }

    func testMistysDayLinesGoByHowFarSheCanSee() {
        XCTAssertEqual(TodayDetails.VisibilityBand.excellent.mistyLine, "Misty can see the whole street")
        XCTAssertEqual(TodayDetails.VisibilityBand.good.mistyLine, "Misty can see down the block")
        XCTAssertEqual(TodayDetails.VisibilityBand.moderate.mistyLine, "The end of the street looks fuzzy")
        XCTAssertEqual(TodayDetails.VisibilityBand.poor.mistyLine, "Misty can't see past the garden")
    }

    func testMistysNightLines() {
        func line(_ band: TodayDetails.VisibilityBand, _ sky: TodayDetails.SkyCondition) -> String {
            TodayDetails.mistyNightLine(band: band, sky: sky)
        }
        // 1. Poor visibility keeps its line, whatever the sky.
        XCTAssertEqual(line(.poor, .fog), "Misty can't see past the garden")
        XCTAssertEqual(line(.poor, .clear), "Misty can't see past the garden")
        // 2. A moderate band, or a murky sky.
        XCTAssertEqual(line(.moderate, .clear), "The streetlights look fuzzy")
        for sky: TodayDetails.SkyCondition in [.mist, .haze, .fog, .smoke, .dust] {
            XCTAssertEqual(line(.good, sky), "The streetlights look fuzzy", "\(sky)")
        }
        XCTAssertEqual(line(.excellent, .haze), "The streetlights look fuzzy")
        // 3 to 5. The cloud cover.
        XCTAssertEqual(line(.excellent, .clear), "Misty can see the stars")
        XCTAssertEqual(line(.good, .partlyCloudy), "Misty can spot a few stars")
        XCTAssertEqual(line(.excellent, .mostlyCloudy), "No stars for Misty tonight")
        XCTAssertEqual(line(.good, .overcast), "No stars for Misty tonight")
    }

    func testTheFeelsLikeGapComparesTheTwoNumbersAsShown() {
        XCTAssertEqual(TodayDetails.feelsLikeGap(feelsLike: 89.4, temperature: 81.2), "8° warmer than it is")
        XCTAssertEqual(TodayDetails.feelsLikeGap(feelsLike: 28, temperature: 34), "6° cooler than it is")
        // 81.6 and 83.4 show as 82 and 83.
        XCTAssertEqual(TodayDetails.feelsLikeGap(feelsLike: 83.4, temperature: 81.6), "Same as it is")
        XCTAssertEqual(TodayDetails.feelsLikeGap(feelsLike: 20, temperature: 21), "Same as it is")
        XCTAssertEqual(TodayDetails.feelsLikeGap(feelsLike: 22, temperature: 20), "2° warmer than it is")
        // Rounded as the hero shows them, a half away from zero: -23.5 shows as -24.
        XCTAssertEqual(TodayDetails.feelsLikeGap(feelsLike: -30, temperature: -23.5), "6° cooler than it is")
    }

    func testMistysLinesMentionPantingOnlyWithADog() {
        XCTAssertEqual(TodayDetails.fluffLine(.dry, hasDog: true), "Dry air, static fur")
        XCTAssertEqual(TodayDetails.fluffLine(.comfy, hasDog: true), "Misty's fur is behaving")
        XCTAssertEqual(TodayDetails.fluffLine(.muggy, hasDog: true), "Puffy fur, panting pup")
        XCTAssertEqual(TodayDetails.fluffLine(.muggy, hasDog: false), "Misty's getting puffy")
        XCTAssertEqual(TodayDetails.fluffLine(.soupy, hasDog: false), "Misty has gone full floof")
        for level in TodayDetails.FluffLevel.allCases {
            XCTAssertFalse(TodayDetails.fluffLine(level, hasDog: true).isEmpty)
        }
    }

    func testCompassPoints() {
        XCTAssertEqual(TodayDetails.compassPoint(0), "N")
        XCTAssertEqual(TodayDetails.compassPoint(22), "N")
        XCTAssertEqual(TodayDetails.compassPoint(23), "NE")
        XCTAssertEqual(TodayDetails.compassPoint(225), "SW")
        XCTAssertEqual(TodayDetails.compassPoint(359), "N")
    }

    func testTheWindNoteGivesTheDirectionAndGustsThatStandOut() {
        XCTAssertEqual(TodayDetails.windNote(speed: 0.2, deg: 225, gust: 9, units: .imperial).text, "Calm")
        let breeze = TodayDetails.windNote(speed: 14, deg: 225, gust: 24, units: .imperial)
        XCTAssertEqual(breeze.text, "From the SW, gusts 24")
        XCTAssertEqual(breeze.spoken, "From the southwest, moderate breeze, gusts 24 mph")
        // 4 mph above the wind is nothing to mention; 5 is.
        XCTAssertEqual(TodayDetails.windNote(speed: 10, deg: 270, gust: 14, units: .imperial).text, "From the W")
        XCTAssertEqual(TodayDetails.windNote(speed: 10, deg: 270, gust: 15, units: .imperial).text, "From the W, gusts 15")
        XCTAssertEqual(TodayDetails.windNote(speed: 10, deg: 270, gust: nil, units: .imperial).text, "From the W")
        XCTAssertEqual(TodayDetails.windNote(speed: 3, deg: 0, gust: 6.4, units: .metric).text, "From the N, gusts 6.4")
        XCTAssertEqual(TodayDetails.windNote(speed: 3, deg: 0, gust: 5, units: .metric).text, "From the N")
    }

    func testTheBeaufortNames() {
        XCTAssertEqual(TodayDetails.windForceNames[1], "Light wind")
        XCTAssertEqual(TodayDetails.windForceNames.count, 13)
    }

    func testDurations() {
        XCTAssertEqual(TodayDetails.duration(seconds: 45 * 60), "45 min")
        XCTAssertEqual(TodayDetails.duration(seconds: 2 * 3600), "2 h")
        XCTAssertEqual(TodayDetails.duration(seconds: 2 * 3600 + 15 * 60 + 30), "2 h 15 min")
    }

    func testCompassPointsAreSpokenAsWords() {
        XCTAssertEqual(TodayDetails.spokenCompassPoint(0), "north")
        XCTAssertEqual(TodayDetails.spokenCompassPoint(315), "northwest")
        XCTAssertEqual(TodayDetails.spokenCompassPoint(359), "north")
    }

    // MARK: - UV

    private func uvSlot(_ uv: Double, at epoch: Int) -> HourlySlot {
        HourlySlot(
            timeLabel: "1 PM",
            iconCode: "01d",
            description: "Clear sky",
            temperature: 25,
            feelsLike: 25,
            windSpeed: 2,
            windDeg: 0,
            humidity: 40,
            pressure: 1013,
            units: .metric,
            precipitationChance: 0,
            uvIndex: uv,
            epochSeconds: epoch
        )
    }

    func testTheUVTileSaysWhenTodaysPeakIsWhileItsAhead() {
        let peak = uvSlot(7.6, at: 13 * 3600)
        let line = TodayDetails.uvLine(peak: peak, now: Date(timeIntervalSince1970: 10 * 3600), hasDog: true)
        XCTAssertEqual(line.text, "Peak 8 at 1 PM")
        XCTAssertFalse(line.isPetLine)
    }

    func testFromAHighPeakOnTheUVTileMindsPaleNosesWithADog() {
        let peak = uvSlot(7, at: 13 * 3600)
        let during = Date(timeIntervalSince1970: 13 * 3600 + 600)
        let after = Date(timeIntervalSince1970: 16 * 3600)
        XCTAssertEqual(TodayDetails.uvLine(peak: peak, now: after, hasDog: true).text, "Shade for pale noses")
        XCTAssertTrue(TodayDetails.uvLine(peak: peak, now: after, hasDog: true).isPetLine)
        XCTAssertEqual(TodayDetails.uvLine(peak: peak, now: during, hasDog: false).text, "At today's peak")
        XCTAssertEqual(TodayDetails.uvLine(peak: peak, now: after, hasDog: false).text, "Easing off now")
        XCTAssertEqual(TodayDetails.uvLine(peak: uvSlot(4, at: 13 * 3600), now: after, hasDog: true).text, "Easing off now")
    }

    func testTheUVTileSaysThereIsNoMoreUVWhenTheRestOfTheDayHasNone() {
        let morning = Date(timeIntervalSince1970: 10 * 3600)
        XCTAssertEqual(TodayDetails.uvLine(peak: uvSlot(0.3, at: 13 * 3600), now: morning, hasDog: true).text, "No more UV today")
        XCTAssertEqual(TodayDetails.uvLine(peak: uvSlot(0, at: 9 * 3600), now: morning, hasDog: false).text, "No more UV today")
    }

    func testEveryTileShowsByDefaultExceptUV() {
        let switches = TodayTileSwitches()
        XCTAssertTrue(switches.feelsLike && switches.wind && switches.humidity && switches.pawCheck && switches.daylight && switches.sky)
        XCTAssertFalse(switches.uv)
    }
}

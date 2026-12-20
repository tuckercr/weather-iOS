import XCTest
@testable import Cats_Dogs

@MainActor
final class SeasonalThemeTests: XCTestCase {
    private func date(_ text: String, _ zone: String = "UTC") -> Date {
        let formatter = DateFormatter()
        // Fixed, so the test reads the same on a device set to another calendar or locale.
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        formatter.timeZone = TimeZone(identifier: zone)
        return formatter.date(from: text)!
    }

    private let halloweenJSON = """
    [{"id": "halloween", "dates": {"type": "fixed", "month": 10, "day": 31},
      "colors": {"heroDay": "#F5A94E", "heroNight": "#26215C", "inkDay": "#412402", "inkNight": "#EEEDFE",
                 "cardLight": "#FCE9D2", "cardDark": "#3A2A1A", "accentLight": "#A34F0B", "accentDark": "#F5A94E"},
      "captions": {"day": ["Day"], "night": ["Night"]},
      "decorations": ["bats", "witchHat", "turkey"]}]
    """

    func testTheShippedListHasHalloweenThenThanksgiving() {
        XCTAssertEqual(SeasonalThemes.builtIn.map(\.id), ["halloween", "thanksgiving"])
        XCTAssertEqual(SeasonalThemes.builtIn.first?.decorations, [.bats, .witchHat, .bandana, .jackOLantern])
        let thanksgiving = SeasonalThemes.builtIn.last
        XCTAssertEqual(thanksgiving?.decorations, [.autumnLeaves, .pie])
        XCTAssertEqual(thanksgiving?.colors.tileHeaderLight?.rgb, 0x8F3E0E)
        XCTAssertEqual(thanksgiving?.colors.tileHeaderDark?.rgb, 0xF2B27A)
        XCTAssertEqual(thanksgiving?.captions.day, ["Sunny is on crumb patrol under the table."])
        XCTAssertEqual(thanksgiving?.captions.night, ["Too full to move. Misty is napping on the coats."])
    }

    func testTilesKeepTheBrandColourWhenAThemeLeavesTheirsOut() throws {
        // This theme still carries the old accent colours, which are ignored.
        let theme = try XCTUnwrap(SeasonalThemes.parse(halloweenJSON)?.first)
        XCTAssertNil(theme.colors.tileHeaderLight)
        XCTAssertNil(theme.tileHeader)
        XCTAssertNotNil(SeasonalThemes.builtIn.first?.tileHeader)
        XCTAssertEqual(SeasonalThemes.builtIn.first?.colors.tileHeaderLight?.rgb, 0xC25E00)
        XCTAssertEqual(SeasonalThemes.builtIn.first?.colors.tileHeaderDark?.rgb, 0xF5A94E)
    }

    func testAThemeRoundTripsAndItsCaptionGoesByTheCitysClock() throws {
        let halloween = try XCTUnwrap(SeasonalThemes.builtIn.first)
        XCTAssertEqual(SeasonalTheme(halloween.shared), halloween)
        let other = SeasonalTheme(id: "autumn", dates: .nthWeekday(month: 5, weekday: 2, n: -1), colors: halloween.colors,
                                  captions: SeasonalTheme.Captions(day: ["Day"], night: []), decorations: [.pie])
        XCTAssertEqual(SeasonalTheme(other.shared), other)
        // 3 AM on 31 October in Los Angeles is dark, but still the day's start: the day caption.
        let la = TimeZone(identifier: "America/Los_Angeles")!
        let small = date("2026-10-31 03:00", "America/Los_Angeles")
        XCTAssertEqual(SeasonalThemes.theme(on: small, timeZone: la, in: [other, halloween]), halloween)
        XCTAssertEqual(halloween.caption(dark: true, at: small, timeZone: la), halloween.captions.day.first)
        XCTAssertEqual(halloween.caption(dark: true, at: date("2026-10-31 20:00", "America/Los_Angeles"), timeZone: la), halloween.captions.night.first)
    }
}

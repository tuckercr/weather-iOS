import Foundation
@preconcurrency import SunnyMistyRules

/// Which Today tiles show, from Remote Config. UV starts off.
struct TodayTileSwitches: Equatable {
    var feelsLike = true
    var wind = true
    var humidity = true
    var pawCheck = true
    var uv = false
    var daylight = true
    var sky = true
}

/// What the Today tiles say. The rules are the shared module's (`TodayDetails.kt`), which return
/// values; the words are here, and the Swift enums mirror the shared ones case for case.
enum TodayDetails {
    /// The UV tile's line: today's peak while it's still ahead ("Peak 8 at 1 PM"); from the peak hour
    /// on, shade for pale-nosed dogs on a high day (6 and up) with a dog, otherwise "At today's peak"
    /// or "Easing off now". "No more UV today" when the highest UV left today rounds to 0. The shared
    /// `uvLine`. `isPetLine` is set for the dog's line, which takes the pets' colour.
    static func uvLine(
        peak: HourlySlot?,
        now: Date,
        hasDog: Bool
    ) -> (text: String, isPetLine: Bool) {
        switch TodayDetailsKt.uvLine(peak: peak?.shared, nowEpochSeconds: Shared.epoch(now), hasDog: hasDog) {
        case is UvLineNoMore: (String(localized: "No more UV today", comment: "UV Index tile line when the rest of today has no UV."), false)
        case let today as UvLinePeakToday: (String(localized: "Peak \(Int(today.uv)) today", comment: "UV Index tile line. The number is the UV index."), false)
        case let peak as UvLinePeak: (String(localized: "Peak \(Int(peak.uv)) at \(peak.timeLabel)", comment: "UV Index tile line. The number is the UV index."), false)
        case is UvLinePaleNoses: (String(localized: "Shade for pale noses", comment: "UV Index tile line. The number is the UV index."), true)
        case is UvLineAtPeak: (String(localized: "At today's peak", comment: "UV Index tile line. The number is the UV index."), false)
        case is UvLineEasingOff: (String(localized: "Easing off now", comment: "UV Index tile line. The number is the UV index."), false)
        default: ("", false)
        }
    }

    /// How far you can see, in the bands Misty's View names.
    enum VisibilityBand: Equatable, SharedEnumMirror {
        case excellent, good, moderate, poor

        var shared: Shared.VisibilityBand { Shared.VisibilityBand.entries[ordinal] }

        var name: String {
            switch self {
            case .excellent: String(localized: "Excellent visibility", comment: "Visibility band on the Misty's View tile")
            case .good: String(localized: "Good visibility", comment: "Visibility band on the Misty's View tile")
            case .moderate: String(localized: "Moderate visibility", comment: "Visibility band on the Misty's View tile")
            case .poor: String(localized: "Poor visibility", comment: "Visibility band on the Misty's View tile")
            }
        }

        /// Misty, watching from the window.
        var mistyLine: String { TodayDetails.mistyText(shared.mistyLine) }
    }

    /// OpenWeather reports visibility up to 10 km and no further, so 10 km means "at least 10 km".
    static func visibilityBand(meters: Int) -> VisibilityBand {
        VisibilityBand(ordinal: TodayDetailsKt.visibilityBand(meters: Int32(clamping: meters)).ordinal)
    }

    /// Visibility as a number to show beside its band, or nil at OpenWeather's 10 km cap, where
    /// "Excellent visibility" says it all. The shared `visibilityDistance`: whole kilometres or miles,
    /// except under 1 km: tenths of a mile, or metres to the nearest 100.
    static func visibilityDistance(meters: Int, inMiles: Bool) -> String? {
        guard let distance = TodayDetailsKt.visibilityDistance(meters: Int32(clamping: meters), inMiles: inMiles) else { return nil }
        switch distance.unit {
        case .miles where distance.decimals > 0:
            let tenths = String(format: "%.\(distance.decimals)f", distance.value)
            return String(localized: "\(tenths) mi", comment: "Visibility distance with its unit")
        case .miles:
            return String(localized: "\(Int(distance.value)) mi", comment: "Visibility distance with its unit")
        case .meters:
            return String(localized: "\(Int(distance.value)) m", comment: "Visibility distance with its unit")
        default:
            return String(localized: "\(Int(distance.value)) km", comment: "Visibility distance with its unit")
        }
    }

    /// Misty's View's word for the sky.
    enum SkyCondition: Equatable, SharedEnumMirror {
        case clear, partlyCloudy, mostlyCloudy, overcast, mist, haze, fog, smoke, dust

        var shared: Shared.SkyCondition { Shared.SkyCondition.entries[ordinal] }

        var name: String {
            switch self {
            case .clear: String(localized: "Clear", comment: "The sky on the Misty's View tile")
            case .partlyCloudy: String(localized: "Partly cloudy", comment: "The sky on the Misty's View tile")
            case .mostlyCloudy: String(localized: "Mostly cloudy", comment: "The sky on the Misty's View tile")
            case .overcast: String(localized: "Overcast", comment: "The sky on the Misty's View tile")
            case .mist: String(localized: "Mist", comment: "The sky on the Misty's View tile")
            case .haze: String(localized: "Hazy", comment: "The sky on the Misty's View tile")
            case .fog: String(localized: "Fog", comment: "The sky on the Misty's View tile")
            case .smoke: String(localized: "Smoky", comment: "The sky on the Misty's View tile")
            case .dust: String(localized: "Dusty", comment: "The sky on the Misty's View tile")
            }
        }
    }

    /// Mist, haze, fog, smoke and dust come from OpenWeather's condition group, since they are what
    /// limits the view; otherwise the cloud cover decides, or without one (the forecast standing in
    /// for an old reading has none) the icon's cloud level. The shared `skyCondition`.
    static func skyCondition(conditionMain: String, cloudPercent: Int?, iconCode: String) -> SkyCondition {
        SkyCondition(ordinal: TodayDetailsKt.skyCondition(conditionMain: conditionMain, cloudPercent: cloudPercent.kotlinInt, iconCode: iconCode).ordinal)
    }

    /// Misty's line for the tile, or nil without a visibility to go on: after dark the streetlights
    /// and the stars, otherwise how far down the street she can see. The shared `mistyLine`.
    static func mistyLine(band: VisibilityBand?, sky: SkyCondition, dark: Bool) -> String? {
        TodayDetailsKt.mistyLine(band: band?.shared, sky: sky.shared, dark: dark).map(mistyText)
    }

    /// Misty's line when it's dark in the city, in place of `VisibilityBand.mistyLine`. The shared
    /// `mistyNightLine`.
    static func mistyNightLine(band: VisibilityBand, sky: SkyCondition) -> String {
        mistyText(TodayDetailsKt.mistyNightLine(band: band.shared, sky: sky.shared))
    }

    fileprivate static func mistyText(_ line: MistyLine) -> String {
        switch line {
        case .wholeStreet: String(localized: "Misty can see the whole street", comment: "Misty's line about how far she can see, on the Misty's View tile")
        case .downTheBlock: String(localized: "Misty can see down the block", comment: "Misty's line about how far she can see, on the Misty's View tile")
        case .endOfStreetFuzzy: String(localized: "The end of the street looks fuzzy", comment: "Misty's line about how far she can see, on the Misty's View tile")
        case .pastTheGarden: String(localized: "Misty can't see past the garden", comment: "Misty's line about how far she can see, on the Misty's View tile")
        case .streetlightsFuzzy: String(localized: "The streetlights look fuzzy", comment: "Misty's line about the view at night, on the Misty's View tile")
        case .stars: String(localized: "Misty can see the stars", comment: "Misty's line about the view at night, on the Misty's View tile")
        case .fewStars: String(localized: "Misty can spot a few stars", comment: "Misty's line about the view at night, on the Misty's View tile")
        default: String(localized: "No stars for Misty tonight", comment: "Misty's line about the view at night, on the Misty's View tile")
        }
    }

    /// What the pavement means for paws, from the Remote Config thresholds the walk advice uses.
    /// `pavementOK` is pavement that's fine while the air itself is too hot or too cold for the pets,
    /// so the tile doesn't call it "Safe for paws" beside a walk card saying the opposite. It's still
    /// green: the walk card's caption ("Too cold for a long walk.") puts the problem in the air.
    enum PavementBand: Equatable, SharedEnumMirror {
        case dangerous, tooHot, warm, safe, pavementOK, freezing, icy

        var line: String {
            switch self {
            case .dangerous: String(localized: "Dangerously hot", comment: "Paw Check tile line: what the pavement means for paws")
            case .tooHot: String(localized: "Too hot for paws", comment: "Paw Check tile line: what the pavement means for paws")
            case .warm: String(localized: "Getting hot", comment: "Paw Check tile line: what the pavement means for paws")
            case .safe: String(localized: "Safe for paws", comment: "Paw Check tile line: what the pavement means for paws")
            case .pavementOK: String(localized: "Fine underfoot", comment: "Paw Check tile line: what the pavement means for paws")
            case .freezing: String(localized: "Below freezing", comment: "Paw Check tile line: what the pavement means for paws")
            case .icy: String(localized: "Icy, watch for salt", comment: "Paw Check tile line: what the pavement means for paws")
            }
        }

        /// Which of the Paw Check tile's five paws this is, 0 (icy) to 4 (dangerous). Icy and below
        /// freezing share the first, safe and fine underfoot the second.
        var pawScaleStep: Int { Int(shared.pawScaleStep) }

        var shared: Shared.PavementBand { Shared.PavementBand.entries[ordinal] }
    }

    /// The shared `pavementBand`: below freezing it's only `.icy` after rain or snow (`groundWet`).
    /// `feelsLikeC` is the air's feels-like temperature, compared with the pets' hot and cold limits.
    static func pavementBand(
        pavementC: Double,
        groundWet: Bool,
        feelsLikeC: Double,
        thresholds: PetWeatherThresholds
    ) -> PavementBand {
        PavementBand(ordinal: TodayDetailsKt.pavementBand(
            pavementC: pavementC,
            groundWet: groundWet,
            feelsLikeC: feelsLikeC,
            thresholds: thresholds.shared
        ).ordinal)
    }

    /// The Feels Like tile's band, from the Remote Config limits behind the pets' moods and the walk
    /// advice: Hot and Cold where the pets are hot and cold, Mild across the walk comfort range, and
    /// Chilly and Warm between.
    enum FeelsLikeBand: Int, Equatable, SharedEnumMirror {
        case cold, chilly, mild, warm, hot

        var name: String {
            switch self {
            case .cold: String(localized: "Cold", comment: "Feels Like band name")
            case .chilly: String(localized: "Chilly", comment: "Feels Like band name")
            case .mild: String(localized: "Mild", comment: "Feels Like band name")
            case .warm: String(localized: "Warm", comment: "Feels Like band name")
            case .hot: String(localized: "Hot", comment: "Feels Like band name")
            }
        }
    }

    /// The shared `feelsLikeBand`.
    static func feelsLikeBand(feelsLikeC: Double, thresholds: PetWeatherThresholds) -> FeelsLikeBand {
        FeelsLikeBand(ordinal: TodayDetailsKt.feelsLikeBand(feelsLikeC: feelsLikeC, thresholds: thresholds.shared).ordinal)
    }

    /// Where the Feels Like bar's mark sits, 0 to 1: five bands of equal width, with the reading
    /// placed within its own. The shared `feelsLikeBarPosition`.
    static func feelsLikeBarPosition(feelsLikeC: Double, thresholds: PetWeatherThresholds) -> Double {
        TodayDetailsKt.feelsLikeBarPosition(feelsLikeC: feelsLikeC, thresholds: thresholds.shared)
    }

    /// The Feels Like tile's last line: how far it feels from the actual temperature, from the two
    /// as shown (the shared `feelsLikeGap`). They're rounded here as `WeatherFormatting.temperature`
    /// shows them (a half away from zero, so -23.5 is -24), so the line agrees with the hero. No
    /// unit: the number above carries it.
    static func feelsLikeGap(feelsLike: Double, temperature: Double) -> String {
        let gap = Int(TodayDetailsKt.feelsLikeGap(feelsLike: feelsLike.rounded(), temperature: temperature.rounded()))
        if gap == 0 { return String(localized: "Same as it is", comment: "Feels Like tile: how far it feels from the actual temperature") }
        return gap > 0 ? String(localized: "\(gap)° warmer than it is", comment: "Feels Like tile: how far it feels from the actual temperature") : String(localized: "\(-gap)° cooler than it is", comment: "Feels Like tile: how far it feels from the actual temperature")
    }

    /// Joins each number to its unit with a no-break space, so large text never leaves "°F", "mph" or
    /// "PM" stranded on a line of its own. The time formatter's narrow no-break space before AM/PM is
    /// replaced too, since SwiftUI still wraps at it. `\d` matches any digit the phone writes.
    static func keepUnitsTogether(_ text: String) -> String {
        text.replacing(/(\d)[ \u{202F}](?=°|%|mph\b|m\/s|km\b|mi\b|m\b|AM\b|PM\b)/) { "\($0.1)\u{00A0}" }
    }

    private static let spokenCompassPoints = [String(localized: "north", comment: "Compass point a wind comes from, spoken by VoiceOver"), String(localized: "northeast", comment: "Compass point a wind comes from, spoken by VoiceOver"), String(localized: "east", comment: "Compass point a wind comes from, spoken by VoiceOver"), String(localized: "southeast", comment: "Compass point a wind comes from, spoken by VoiceOver"), String(localized: "south", comment: "Compass point a wind comes from, spoken by VoiceOver"), String(localized: "southwest", comment: "Compass point a wind comes from, spoken by VoiceOver"), String(localized: "west", comment: "Compass point a wind comes from, spoken by VoiceOver"), String(localized: "northwest", comment: "Compass point a wind comes from, spoken by VoiceOver")]

    private static let compassPoints = [String(localized: "N", comment: "Compass point abbreviation a wind comes from, on the Wind tile"), String(localized: "NE", comment: "Compass point abbreviation a wind comes from, on the Wind tile"), String(localized: "E", comment: "Compass point abbreviation a wind comes from, on the Wind tile"), String(localized: "SE", comment: "Compass point abbreviation a wind comes from, on the Wind tile"), String(localized: "S", comment: "Compass point abbreviation a wind comes from, on the Wind tile"), String(localized: "SW", comment: "Compass point abbreviation a wind comes from, on the Wind tile"), String(localized: "W", comment: "Compass point abbreviation a wind comes from, on the Wind tile"), String(localized: "NW", comment: "Compass point abbreviation a wind comes from, on the Wind tile")]

    /// The compass point a wind comes from, as a word, for VoiceOver.
    static func spokenCompassPoint(_ deg: Int) -> String {
        spokenCompassPoints[Int(DisplayedKt.windDirectionIndex(deg: Int32(clamping: deg)))]
    }

    /// The Fluff Factor tile's bands. Misty's fur goes from sleek to full floof, with static sparks
    /// in dry air. Same bands as Android's `FluffLevel`.
    enum FluffLevel: Int, Equatable, SharedEnumMirror {
        case dry, comfy, sticky, muggy, soupy
    }

    /// Mugginess goes by the dew point: sticky from 16 °C (61 °F), muggy from 18 °C (64 °F), soupy
    /// from 21 °C (70 °F); below that, dry under 35% humidity and comfy otherwise. The shared
    /// `fluffLevel`.
    static func fluffLevel(dewPointC: Double?, humidityPercent: Int) -> FluffLevel {
        FluffLevel(ordinal: TodayDetailsKt.fluffLevel(dewPointC: dewPointC.kotlin, humidityPercent: Int32(clamping: humidityPercent)).ordinal)
    }

    /// Misty's line on the Fluff Factor tile. Muggy air matters most to a dog, which cools down by
    /// panting, so with a dog that band says so.
    static func fluffLine(_ level: FluffLevel, hasDog: Bool) -> String {
        switch level {
        case .dry: String(localized: "Dry air, static fur", comment: "Fluff Factor tile line about humidity, in Misty's voice")
        case .comfy: String(localized: "Misty's fur is behaving", comment: "Fluff Factor tile line about humidity, in Misty's voice")
        case .sticky: String(localized: "Misty's fluffing up", comment: "Fluff Factor tile line about humidity, in Misty's voice")
        case .muggy: hasDog ? String(localized: "Puffy fur, panting pup", comment: "Fluff Factor tile line about humidity, in Misty's voice") : String(localized: "Misty's getting puffy", comment: "Fluff Factor tile line about humidity, in Misty's voice")
        case .soupy: String(localized: "Misty has gone full floof", comment: "Fluff Factor tile line about humidity, in Misty's voice")
        }
    }

    /// The compass point a wind comes from, for the Wind tile: "SW".
    static func compassPoint(_ deg: Int) -> String {
        compassPoints[Int(DisplayedKt.windDirectionIndex(deg: Int32(clamping: deg)))]
    }

    /// The windsock's droop below the horizontal: limp when calm, lifting steadily until it flies
    /// straight out from a strong breeze. The shared `windsockDroopDegrees`.
    static func windsockDroopDegrees(speed: Double, units: WeatherUnits) -> Double {
        TodayDetailsKt.windsockDroopDegrees(speed: speed, units: units.shared)
    }

    /// The Wind tile's note, with what VoiceOver says. The windsock shows how strong the wind is, so
    /// the note gives where it comes from, and gusts that stand out: "From the SW, gusts 24".
    static func windNote(speed: Double, deg: Int, gust: Double?, units: WeatherUnits) -> (text: String, spoken: String) {
        let force = windForce(speed: speed, units: units)
        if force == 0 || WeatherFormatting.isCalm(speed, units: units) { return (String(localized: "Calm", comment: "Beaufort wind force name on the Wind tile, also its note when there is no wind"), String(localized: "Calm", comment: "Beaufort wind force name on the Wind tile, also its note when there is no wind")) }
        let point = compassPoint(deg)
        let spokenPoint = spokenCompassPoint(deg)
        let forceName = windForceNames[force].lowercased()
        if let gust = TodayDetailsKt.gustWorthMentioning(speed: speed, gust: gust.kotlin, units: units.shared)?.doubleValue {
            let formatted = WeatherFormatting.wind(gust, units: units)
            let gustNumber = formatted.split(separator: " ").first.map(String.init) ?? formatted
            return (
                String(localized: "From the \(point), gusts \(gustNumber)", comment: "Wind tile note: where the wind comes from (a compass point) and the gust speed, without its unit"),
                String(localized: "From the \(spokenPoint), \(forceName), gusts \(formatted)", comment: "Spoken by VoiceOver: where the wind comes from, the wind force name (lower case) and the gust speed")
            )
        }
        return (
            String(localized: "From the \(point)", comment: "Wind tile note: where the wind comes from, a compass point"),
            String(localized: "From the \(spokenPoint), \(forceName)", comment: "Spoken by VoiceOver: where the wind comes from and the wind force name (lower case)")
        )
    }

    /// Dew point in Celsius (Magnus formula); nil when the humidity is 0. The shared `dewPointC`.
    static func dewPointC(temperatureC: Double, humidityPercent: Int) -> Double? {
        TodayDetailsKt.dewPointC(temperatureC: temperatureC, humidityPercent: Int32(clamping: humidityPercent))?.doubleValue
    }

    /// The Beaufort scale's names, which the Wind tile shows under the speed.
    static let windForceNames = [
        String(localized: "Calm", comment: "Beaufort wind force name on the Wind tile, also its note when there is no wind"), String(localized: "Light wind", comment: "Beaufort wind force name on the Wind tile"), String(localized: "Light breeze", comment: "Beaufort wind force name on the Wind tile"), String(localized: "Gentle breeze", comment: "Beaufort wind force name on the Wind tile"), String(localized: "Moderate breeze", comment: "Beaufort wind force name on the Wind tile"), String(localized: "Fresh breeze", comment: "Beaufort wind force name on the Wind tile"), String(localized: "Strong breeze", comment: "Beaufort wind force name on the Wind tile"),
        String(localized: "Near gale", comment: "Beaufort wind force name on the Wind tile"), String(localized: "Gale", comment: "Beaufort wind force name on the Wind tile"), String(localized: "Strong gale", comment: "Beaufort wind force name on the Wind tile"), String(localized: "Storm", comment: "Beaufort wind force name on the Wind tile"), String(localized: "Violent storm", comment: "Beaufort wind force name on the Wind tile"), String(localized: "Hurricane force", comment: "Beaufort wind force name on the Wind tile"),
    ]

    /// 0 (calm) to 12 (hurricane force): the shared `windForce`.
    static func windForce(speed: Double, units: WeatherUnits) -> Int {
        Int(TodayDetailsKt.windForce(speed: speed, units: units.shared).ordinal)
    }

    /// Where the day is between sunrise and sunset, for the Daylight tile's arc.
    enum Daylight: Equatable {
        case beforeSunrise(secondsUntil: Int)
        /// `fraction` is 0 at sunrise and 1 at sunset.
        case daytime(secondsLeft: Int, fraction: Double)
        case afterSunset
    }

    /// The shared `daylight`.
    static func daylight(now: Int, sunrise: Int, sunset: Int) -> Daylight {
        switch TodayDetailsKt.daylight(nowEpochSeconds: Int64(now), sunriseEpochSeconds: Int64(sunrise), sunsetEpochSeconds: Int64(sunset)) {
        case let before as DaylightBeforeSunrise: .beforeSunrise(secondsUntil: Int(before.secondsUntil))
        case let day as DaylightDaytime: .daytime(secondsLeft: Int(day.secondsLeft), fraction: Double(day.fraction))
        default: .afterSunset
        }
    }

    /// "2 h 15 min", "2 h" or "45 min".
    static func duration(seconds: Int) -> String {
        let totalMinutes = seconds / 60
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours == 0 { return String(localized: "\(minutes) min", comment: "Duration in hours and minutes, abbreviated") }
        if minutes == 0 { return String(localized: "\(hours) h", comment: "Duration in hours and minutes, abbreviated") }
        return String(localized: "\(hours) h \(minutes) min", comment: "Duration in hours and minutes, abbreviated")
    }

    /// Today's high and low for the hero: today's forecast, widened to take in the temperature now,
    /// or the reading's own min and max (the spread across nearby stations, not the day's) until
    /// today's forecast is in. The shared `todayHighLow`.
    static func highLow(current: CurrentWeather, today: DayForecast?) -> (high: Double, low: Double) {
        highLow(ForecastDaysKt.todayHighLow(weather: current.shared, today: today?.shared))
    }

    /// `today`'s forecast high and low, widened to take in `temperature` (at the hour a briefing is
    /// for). The hero and the morning briefing both give these.
    static func highLow(temperature: Double, today: DayForecast) -> (high: Double, low: Double) {
        let reading = Shared.CurrentWeather(
            cityName: "", conditionMain: today.conditionMain, description: today.description, iconCode: today.iconCode,
            temperature: temperature, feelsLike: temperature, tempMin: today.tempMin, tempMax: today.tempMax,
            humidityPercent: 0, pressureHpa: 0, windSpeed: 0, windDeg: 0, visibilityMeters: nil, cloudPercent: 0,
            units: today.units.shared, sunriseEpoch: nil, sunsetEpoch: nil, utcOffsetSeconds: nil,
            observedAtEpochSeconds: nil, windGust: nil
        )
        return highLow(ForecastDaysKt.todayHighLow(weather: reading, today: today.shared))
    }

    private static func highLow(_ pair: KotlinPair<KotlinDouble, KotlinDouble>) -> (high: Double, low: Double) {
        (pair.first?.doubleValue ?? 0, pair.second?.doubleValue ?? 0)
    }
}

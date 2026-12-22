import Foundation
@preconcurrency import SunnyMistyRules

// The app's models and enums to and from the shared rules' (Kotlin Multiplatform, exported to
// Objective-C). The app keeps its own Swift types: they're the cache's Codable format and what the
// views read. The shared rules take epoch seconds as Int64 and each city's UTC offset in seconds.

/// The shared rules' types whose names the app's own types take.
enum Shared {
    typealias AirQuality = SunnyMistyRules.AirQuality
    typealias CurrentWeather = SunnyMistyRules.CurrentWeather
    typealias DayForecast = SunnyMistyRules.DayForecast
    typealias FeelsLikeBand = SunnyMistyRules.FeelsLikeBand
    typealias FluffLevel = SunnyMistyRules.FluffLevel
    typealias HeroSmoke = SunnyMistyRules.HeroSmoke
    typealias HourlySlot = SunnyMistyRules.HourlySlot
    typealias NextRain = SunnyMistyRules.NextRain
    typealias PavementBand = SunnyMistyRules.PavementBand
    typealias PetMood = SunnyMistyRules.PetMood
    typealias PetWeatherThresholds = SunnyMistyRules.PetWeatherThresholds
    typealias QuarterHour = SunnyMistyRules.QuarterHour
    typealias RainOutlook = SunnyMistyRules.RainOutlook
    typealias SceneDecoration = SunnyMistyRules.SceneDecoration
    typealias SeasonalTheme = SunnyMistyRules.SeasonalTheme
    typealias SkyCondition = SunnyMistyRules.SkyCondition
    typealias TimeLabel = SunnyMistyRules.TimeLabel
    typealias VisibilityBand = SunnyMistyRules.VisibilityBand
    typealias WalkAdvice = SunnyMistyRules.WalkAdvice
    typealias WalkChange = SunnyMistyRules.WalkChange
    typealias WalkCheck = SunnyMistyRules.WalkCheck
    typealias WalkFactor = SunnyMistyRules.WalkFactor
    typealias WalkLevel = SunnyMistyRules.WalkLevel
    typealias WalkOutlook = SunnyMistyRules.WalkOutlook
    typealias WalkRating = SunnyMistyRules.WalkRating
    typealias WalkReason = SunnyMistyRules.WalkReason
    typealias WalkWarning = SunnyMistyRules.WalkWarning
    typealias WalkWindow = SunnyMistyRules.WalkWindow
    typealias WeatherUnits = SunnyMistyRules.WeatherUnits
    typealias WindForce = SunnyMistyRules.WindForce

    /// `date` as the shared rules' epoch seconds.
    static func epoch(_ date: Date) -> Int64 { Int64(date.timeIntervalSince1970.rounded(.down)) }

    /// The UTC offset the shared rules read `timeZone` at, at `date`: a city's fixed offset, or the
    /// phone's zone at that moment for a reading cached before offsets were kept.
    static func offset(_ timeZone: TimeZone, at date: Date) -> Int32 { Int32(clamping: timeZone.secondsFromGMT(for: date)) }

    /// A fixed-offset zone for an offset the shared rules hand back with a clock time.
    static func timeZone(offset: Int32) -> TimeZone { TimeZone(secondsFromGMT: Int(offset)) ?? .current }
}

// MARK: - Enums that mirror a shared one case for case

/// A Swift enum with the same cases, in the same order, as a shared Kotlin enum, so the two map by
/// position. `SharedRulesBridgingTests` checks the names line up.
protocol SharedEnumMirror: CaseIterable, Equatable {}

extension SharedEnumMirror {
    init(ordinal: Int32) { self = Array(Self.allCases)[Int(ordinal)] }
    var ordinal: Int { Array(Self.allCases).firstIndex(of: self) ?? 0 }
}

extension WeatherUnits {
    var shared: Shared.WeatherUnits { self == .imperial ? .imperial : .metric }
    init(_ units: Shared.WeatherUnits) { self = units == .imperial ? .imperial : .metric }
}

// MARK: - Optionals

extension Optional where Wrapped == Int {
    var kotlinLong: KotlinLong? { map { KotlinLong(value: Int64($0)) } }
    var kotlinInt: KotlinInt? { map { KotlinInt(value: Int32(clamping: $0)) } }
}

extension Optional where Wrapped == Double {
    var kotlin: KotlinDouble? { map { KotlinDouble(value: $0) } }
}

extension KotlinLong {
    var int: Int { Int(int64Value) }
}

// MARK: - Models

extension AirQuality.Scale {
    var shared: SunnyMistyRules.AirQuality.Scale { self == .european ? .european : .us }
    init(_ scale: SunnyMistyRules.AirQuality.Scale) { self = scale == .european ? .european : .us }
}

extension AirQuality.Pollutant: SharedEnumMirror {
    var shared: SunnyMistyRules.AirQuality.Pollutant { SunnyMistyRules.AirQuality.Pollutant.entries[ordinal] }
    init(_ pollutant: SunnyMistyRules.AirQuality.Pollutant) { self.init(ordinal: pollutant.ordinal) }
}

extension AirQuality {
    var shared: Shared.AirQuality {
        Shared.AirQuality(index: Int32(clamping: index), scale: scale.shared, mainPollutant: mainPollutant?.shared)
    }
}

extension HourlySlot {
    var shared: Shared.HourlySlot {
        Shared.HourlySlot(
            timeLabel: timeLabel,
            iconCode: iconCode,
            description: description,
            temperature: temperature,
            feelsLike: feelsLike,
            windSpeed: windSpeed,
            windDeg: Int32(clamping: windDeg),
            humidity: Int32(clamping: humidity),
            pressure: Int32(clamping: pressure),
            units: units.shared,
            precipitationChance: Int32(clamping: precipitationChance),
            precipitationMm: precipitationMm.kotlin,
            uvIndex: uvIndex.kotlin,
            pavementTemperature: pavementTemperature.kotlin,
            localHour: localHour.kotlinInt,
            epochSeconds: epochSeconds.kotlinLong,
            // Unknown is dry, as the shared rules have it.
            groundWet: groundWet == true,
            airQuality: airQuality?.shared
        )
    }
}

extension QuarterHour {
    var shared: Shared.QuarterHour {
        Shared.QuarterHour(epochSeconds: Int64(epochSeconds), precipitationMm: precipitationMm, snowfallCm: snowfallCm)
    }
}

extension DayForecast {
    var shared: Shared.DayForecast {
        Shared.DayForecast(
            dateLabel: dateLabel,
            conditionMain: conditionMain,
            description: description,
            iconCode: iconCode,
            temperature: temperature,
            feelsLike: feelsLike,
            tempMin: tempMin,
            tempMax: tempMax,
            units: units.shared,
            hourlySlots: hourlySlots.map(\.shared),
            precipitationChance: Int32(clamping: precipitationChance),
            uvIndexMax: uvIndexMax.kotlin,
            quarterHours: (quarterHours ?? []).map(\.shared),
            sunriseEpoch: sunriseEpoch.kotlinLong,
            sunsetEpoch: sunsetEpoch.kotlinLong
        )
    }
}

extension CurrentWeather {
    var shared: Shared.CurrentWeather {
        Shared.CurrentWeather(
            cityName: cityName,
            conditionMain: conditionMain,
            description: description,
            iconCode: iconCode,
            temperature: temperature,
            feelsLike: feelsLike,
            tempMin: tempMin,
            tempMax: tempMax,
            humidityPercent: Int32(clamping: humidityPercent),
            pressureHpa: Int32(clamping: pressureHpa),
            windSpeed: windSpeed,
            windDeg: Int32(clamping: windDeg),
            visibilityMeters: visibilityMeters.kotlinInt,
            cloudPercent: Int32(clamping: cloudPercent),
            units: units.shared,
            sunriseEpoch: sunriseEpoch.kotlinLong,
            sunsetEpoch: sunsetEpoch.kotlinLong,
            // Unknown falls back to the phone's offset now in the shared rules.
            utcOffsetSeconds: timezoneOffsetSeconds.kotlinInt,
            observedAtEpochSeconds: observedAtEpoch.kotlinLong,
            windGust: windGust.kotlin
        )
    }

    /// A shared reading back as the app's. Lossless: every field has a home here.
    init(_ weather: Shared.CurrentWeather) {
        self.init(
            cityName: weather.cityName,
            conditionMain: weather.conditionMain,
            description: weather.description_,
            iconCode: weather.iconCode,
            temperature: weather.temperature,
            feelsLike: weather.feelsLike,
            tempMin: weather.tempMin,
            tempMax: weather.tempMax,
            humidityPercent: Int(weather.humidityPercent),
            pressureHpa: Int(weather.pressureHpa),
            windSpeed: weather.windSpeed,
            windDeg: Int(weather.windDeg),
            windGust: weather.windGust?.doubleValue,
            visibilityMeters: weather.visibilityMeters.map { Int($0.int32Value) },
            cloudPercent: Int(weather.cloudPercent),
            units: WeatherUnits(weather.units),
            sunriseEpoch: weather.sunriseEpoch?.int,
            sunsetEpoch: weather.sunsetEpoch?.int,
            timezoneOffsetSeconds: weather.utcOffsetSeconds.map { Int($0.int32Value) },
            observedAtEpoch: weather.observedAtEpochSeconds?.int
        )
    }
}

extension [HourlySlot] {
    /// The slots a shared rule returned from `shared` (this list converted), as the app's own: by
    /// identity, since the rules filter and reorder the objects they're given rather than copy them.
    /// A slot the rule made itself (a copy) has no match and is left out.
    func matching(_ result: [Shared.HourlySlot], in shared: [Shared.HourlySlot]) -> [HourlySlot] {
        let index = Dictionary(shared.enumerated().map { (ObjectIdentifier($0.element), $0.offset) }, uniquingKeysWith: { first, _ in first })
        return result.compactMap { index[ObjectIdentifier($0)].map { self[$0] } }
    }
}

// MARK: - Thresholds

extension PetWeatherThresholds {
    var shared: Shared.PetWeatherThresholds {
        Shared.PetWeatherThresholds(
            hotPavementC: hotPavementC,
            maxRainChancePercent: Int32(clamping: maxRainChance),
            comfortMinC: comfortC.lowerBound,
            comfortMaxC: comfortC.upperBound,
            walkHoursStart: Int32(clamping: walkHours.lowerBound),
            walkHoursEnd: Int32(clamping: walkHours.upperBound),
            petHotC: petHotC,
            petColdC: petColdC,
            warmPavementC: warmPavementC,
            icyPavementC: icyPavementC,
            dangerousPavementC: dangerousPavementC,
            badAirBand: Int32(clamping: badAirBand),
            windyForce: Int32(clamping: windyForce),
            airQualityEnabled: airQualityEnabled
        )
    }

    init(_ thresholds: Shared.PetWeatherThresholds) {
        self.init(
            hotPavementC: thresholds.hotPavementC,
            maxRainChance: Int(thresholds.maxRainChancePercent),
            // Validated thresholds are always ordered; a bad pair can't make a range that traps.
            comfortC: thresholds.comfortMinC ... max(thresholds.comfortMinC, thresholds.comfortMaxC),
            walkHours: Int(thresholds.walkHoursStart) ... Int(max(thresholds.walkHoursStart, thresholds.walkHoursEnd)),
            petHotC: thresholds.petHotC,
            petColdC: thresholds.petColdC,
            warmPavementC: thresholds.warmPavementC,
            icyPavementC: thresholds.icyPavementC,
            dangerousPavementC: thresholds.dangerousPavementC,
            badAirBand: Int(thresholds.badAirBand),
            windyForce: Int(thresholds.windyForce),
            airQualityEnabled: thresholds.airQualityEnabled
        )
    }
}

// MARK: - Clock times

extension Shared.TimeLabel {
    /// An hour's own label ("4 PM"), or a clock time written as the hour labels read
    /// (`WeatherFormatting.clockTime`: "3 PM" on the hour, otherwise "2:45 PM") in the city's time.
    var text: String {
        if let clock = self as? TimeLabelClock {
            return WeatherFormatting.clockTime(Int(clock.epochSeconds), timeZone: Shared.timeZone(offset: clock.utcOffsetSeconds))
        }
        return (self as? TimeLabelSlot)?.label ?? ""
    }
}

extension String {
    /// A label the app already wrote, back as a shared hour label.
    var sharedTimeLabel: any Shared.TimeLabel { TimeLabelSlot(label: self) }
}

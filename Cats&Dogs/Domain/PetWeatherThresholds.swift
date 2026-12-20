import Foundation
@preconcurrency import SunnyMistyRules

/// The judgement calls behind the pets' moods and the walk card, tunable from Remote Config. All
/// temperatures are Celsius whatever units the user picked. The shared `PetWeatherThresholds`, whose
/// defaults and validation these are.
struct PetWeatherThresholds: Equatable {
    /// Asphalt this hot can burn paws (about 115 F).
    var hotPavementC: Double
    /// A slot with this chance of rain or more isn't suggested for a walk.
    var maxRainChance: Int
    var comfortC: ClosedRange<Double>
    /// Nobody wants walk advice for 2 AM: only suggest slots in these local hours.
    var walkHours: ClosedRange<Int>
    var petHotC: Double
    var petColdC: Double
    /// Pavement at or above this (and below `hotPavementC`) is getting hot: keep walks short.
    var warmPavementC: Double
    /// Pavement below this may be icy or salted.
    var icyPavementC: Double
    /// Pavement at or above this (about 135 F) is dangerously hot: worse than `hotPavementC`.
    var dangerousPavementC: Double
    /// Hours in this air quality band or worse aren't suggested for a walk: 3 is US "Unhealthy" and
    /// Europe's "Poor" (`AirQuality.band`, 0 to 5).
    var badAirBand: Int
    /// Wind at this Beaufort force or more (7, a near gale: about 31 mph or 50 km/h) isn't
    /// suggested for a walk.
    var windyForce: Int
    /// Remote Config's `air_quality_enabled`: off, the walk rules leave the air out.
    var airQualityEnabled: Bool

    /// The shared defaults.
    static let standard = PetWeatherThresholds(Shared.PetWeatherThresholds.companion.DEFAULT)

    /// Builds thresholds from raw Remote Config values with the shared validation: a value that's
    /// missing or out of range falls back to the default, a pair that ends up inverted falls back as a
    /// pair, and the warm and dangerous pavement thresholds keep clear of the hot one.
    static func validated(
        hotPavementC: Double? = nil,
        warmPavementC: Double? = nil,
        icyPavementC: Double? = nil,
        dangerousPavementC: Double? = nil,
        maxRainChance: Int? = nil,
        comfortMinC: Double? = nil,
        comfortMaxC: Double? = nil,
        walkHoursStart: Int? = nil,
        walkHoursEnd: Int? = nil,
        petHotC: Double? = nil,
        petColdC: Double? = nil,
        badAirBand: Int? = nil
    ) -> PetWeatherThresholds {
        PetWeatherThresholds(Shared.PetWeatherThresholds.companion.validated(
            hotPavementC: hotPavementC.kotlin,
            warmPavementC: warmPavementC.kotlin,
            icyPavementC: icyPavementC.kotlin,
            dangerousPavementC: dangerousPavementC.kotlin,
            maxRainChancePercent: maxRainChance.kotlinInt,
            comfortMinC: comfortMinC.kotlin,
            comfortMaxC: comfortMaxC.kotlin,
            walkHoursStart: walkHoursStart.kotlinInt,
            walkHoursEnd: walkHoursEnd.kotlinInt,
            petHotC: petHotC.kotlin,
            petColdC: petColdC.kotlin,
            badAirBand: badAirBand.kotlinInt
        ))
    }
}

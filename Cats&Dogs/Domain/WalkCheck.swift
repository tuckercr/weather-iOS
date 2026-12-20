import Foundation
@preconcurrency import SunnyMistyRules

// The walk rules are the shared module's (`WalkCheck.kt` in tuckercr/sunny-misty-shared): these are
// the app's Swift mirrors of their results, and thin calls into them.

/// How good a time it is to walk the dog, best first. Every screen that speaks about walks (the walk
/// card, the hero's caption, the Air Quality tile, the notifications) reads it from `WalkCheck`
/// rather than judging the weather itself, so they can't disagree. The shared `WalkLevel`.
enum WalkLevel: Int, Comparable, SharedEnumMirror {
    /// Nothing in the way.
    case great
    /// A walk, with a caveat: air that's fine for most dogs but not older or flat-faced ones.
    case fine
    /// Not now, but nothing dangerous: rain, a near gale, warm pavement, chilly or warm air, dark.
    case wait
    /// Out for the essentials and straight back: hot pavement, too hot or cold, bad air, a gale.
    case pottyOnly
    /// Keep pets inside: dangerously hot pavement, the worst air, thunderstorms, storm force wind.
    case stayIn
    /// A danger to everyone, dog or not: hurricane force wind.
    case danger

    static func < (lhs: WalkLevel, rhs: WalkLevel) -> Bool { lhs.rawValue < rhs.rawValue }

    var shared: Shared.WalkLevel { Shared.WalkLevel.entries[ordinal] }
}

/// Why a walk isn't great, with what a card needs to say so ("Smoky air", "Gale force winds"). The
/// shared `WalkReason`, which also orders reasons at the same level.
enum WalkReason: Equatable {
    /// Thunderstorms now, or a chance of them at or above the walk limit (`likely` from
    /// `WalkAdvisor.likelyRainChance`).
    case storms(likely: Bool)
    case rain(likely: Bool)
    case snow(likely: Bool)
    /// Beaufort force, 0 (calm) to 12 (hurricane force).
    case wind(force: Int)
    case pavement(TodayDetails.PavementBand)
    /// Feels-like above the comfort range.
    case heat
    /// The air quality band (0 good to 5 worst) and the pollutant behind it, when known.
    case air(band: Int, pollutant: AirQuality.Pollutant?)
    /// Feels-like below the comfort range.
    case cold
    /// Before sunrise, after sunset, or outside the walking hours.
    case dark

    /// What the pollutant behind bad air is called, for captions and notifications: "Smoky air"
    /// for fine particles, "Dusty air" for coarse ones, "High ozone". Nil for the rest, which each
    /// screen words in its own way.
    static func airName(_ pollutant: AirQuality.Pollutant?) -> String? {
        switch pollutant {
        case .fineParticles: String(localized: "Smoky air", comment: "Bad air named by its main pollutant, at the start of a sentence (Smoky air today.)")
        case .coarseParticles: String(localized: "Dusty air", comment: "Bad air named by its main pollutant, at the start of a sentence (Smoky air today.)")
        case .ozone: String(localized: "High ozone", comment: "Bad air named by its main pollutant, at the start of a sentence (Smoky air today.)")
        default: nil
        }
    }

    var shared: any Shared.WalkReason {
        switch self {
        case let .storms(likely): WalkReasonStorms(likely: likely)
        case let .rain(likely): WalkReasonRain(likely: likely)
        case let .snow(likely): WalkReasonSnow(likely: likely)
        case let .wind(force): WalkReasonWind(force: Shared.WindForce.entries[min(max(force, 0), WalkConditions.hurricaneForce)])
        case let .pavement(band): WalkReasonPavement(band: band.shared)
        case .heat: WalkReasonHeat.shared
        case let .air(band, pollutant): WalkReasonAir(band: Int32(band), pollutant: pollutant?.shared)
        case .cold: WalkReasonCold.shared
        case .dark: WalkReasonDark.shared
        }
    }

    init(_ reason: any Shared.WalkReason) {
        switch reason {
        case let storms as WalkReasonStorms: self = .storms(likely: storms.likely)
        case let rain as WalkReasonRain: self = .rain(likely: rain.likely)
        case let snow as WalkReasonSnow: self = .snow(likely: snow.likely)
        case let wind as WalkReasonWind: self = .wind(force: Int(wind.force.ordinal))
        case let pavement as WalkReasonPavement: self = .pavement(TodayDetails.PavementBand(ordinal: pavement.band.ordinal))
        case is WalkReasonHeat: self = .heat
        case let air as WalkReasonAir: self = .air(band: Int(air.band), pollutant: air.pollutant.map(AirQuality.Pollutant.init))
        case is WalkReasonCold: self = .cold
        default: self = .dark
        }
    }
}

struct WalkFactor: Equatable {
    let reason: WalkReason
    let level: WalkLevel

    var shared: Shared.WalkFactor { Shared.WalkFactor(reason: reason.shared, level: level.shared) }
}

extension WalkFactor {
    init(_ factor: Shared.WalkFactor) {
        self.init(reason: WalkReason(factor.reason), level: WalkLevel(ordinal: factor.level.ordinal))
    }
}

/// The verdict on one hour: each thing that keeps a walk from great, worst first.
struct WalkCheck: Equatable {
    let factors: [WalkFactor]

    /// Sorted worst first, and reasons at the same level in the shared rules' order.
    init(_ factors: [WalkFactor]) {
        self.init(Shared.WalkCheck.companion.invoke(factors: factors.map(\.shared)))
    }

    init(_ check: Shared.WalkCheck) {
        factors = check.factors.map(WalkFactor.init)
    }

    var shared: Shared.WalkCheck { Shared.WalkCheck.companion.invoke(factors: factors.map(\.shared)) }

    /// Great when nothing's in the way, otherwise the worst factor's level.
    var level: WalkLevel { factors.first?.level ?? .great }
    /// The worst factor's reason; nil when it's great.
    var reason: WalkReason? { factors.first?.reason }
    /// Fine or better: a walk now.
    var isWalkable: Bool { level <= .fine }

    /// The air factor, when the air keeps the walk from great.
    var air: WalkFactor? {
        factors.first { if case .air = $0.reason { true } else { false } }
    }

    /// The pavement factor, when the pavement keeps the walk from great.
    var pavement: WalkFactor? {
        factors.first { if case .pavement = $0.reason { true } else { false } }
    }
}

/// The walk rules, from the shared module: one small rule per factor, and the check that puts them
/// together. The hourly look-ahead (`WalkAdvisor`), the notifications and the tiles all use these.
enum WalkConditions {
    /// Gale force (Beaufort 8, about 39 mph or 62 km/h) and up: potty breaks only.
    static let galeForce = Int(Shared.WindForce.gale.ordinal)
    /// Storm force (Beaufort 10, about 55 mph or 89 km/h) and up: keep pets inside.
    static let stormForce = Int(Shared.WindForce.storm.ordinal)
    /// Hurricane force (Beaufort 12, 73 mph or 118 km/h and up): a danger to everyone.
    static let hurricaneForce = Int(Shared.WindForce.hurricane.ordinal)

    /// The verdict on `slot`. For the hour under way, the current reading stands in for the hour's
    /// forecast: `feelsLikeC` is its feels-like, `conditionNow` its condition group, `windForceNow`
    /// and `gustForceNow` its wind and gusts (Beaufort), and `darkNow` the clock's word on darkness.
    /// Without a dog (`hasDog` false) the pavement isn't weighed at all.
    static func check(
        _ slot: HourlySlot,
        thresholds: PetWeatherThresholds,
        feelsLikeC: Double? = nil,
        conditionNow: String? = nil,
        windForceNow: Int? = nil,
        gustForceNow: Int? = nil,
        darkNow: Bool = false,
        hasDog: Bool = true
    ) -> WalkCheck {
        WalkCheck(WalkCheckKt.walkCheckFor(
            slot: slot.shared,
            thresholds: thresholds.shared,
            feelsLikeC: feelsLikeC.kotlin,
            conditionNow: conditionNow,
            windForceNow: windForceNow.map(windForce),
            gustForceNow: gustForceNow.map(windForce),
            darkNow: darkNow,
            hasDog: hasDog
        ))
    }

    /// Fine or better: the hourly look-ahead and the notifications ask this of every hour.
    static func isWalkable(_ slot: HourlySlot, _ thresholds: PetWeatherThresholds) -> Bool {
        WalkCheckKt.isWalkableHour(slot: slot.shared, thresholds: thresholds.shared)
    }

    /// The level bad air in `band` (0 to 5) puts a walk at.
    static func airLevel(band: Int, _ thresholds: PetWeatherThresholds) -> WalkLevel {
        WalkLevel(ordinal: WalkCheckKt.airWalkLevel(band: Int32(band), t: thresholds.shared).ordinal)
    }

    /// Hurricane force sustained wind in the hour's forecast: what the walk card's and the briefing's
    /// hurricane warnings look ahead for.
    static func isHurricaneForce(_ slot: HourlySlot) -> Bool {
        WalkCheckKt.isHurricaneForce(slot: slot.shared)
    }

    /// Likely thunderstorms in the hour's forecast: what the storm warnings look ahead for.
    static func hasLikelyStorms(_ slot: HourlySlot, _ thresholds: PetWeatherThresholds) -> Bool {
        WalkCheckKt.hasLikelyStorms(slot: slot.shared, thresholds: thresholds.shared)
    }

    private static func windForce(_ force: Int) -> Shared.WindForce {
        Shared.WindForce.entries[min(max(force, 0), hurricaneForce)]
    }
}

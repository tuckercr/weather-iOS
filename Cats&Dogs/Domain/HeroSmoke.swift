import Foundation
@preconcurrency import SunnyMistyRules

/// Smoke drawn over the hero, like fog: the pets keep the mood's look under it. Haze when smoke
/// (fine particles) makes the air bad enough for potty breaks only, falling ash at the worst band,
/// where the walk card says to stay in. OpenWeather's own "Smoke" and "Ash" conditions count too,
/// for cities without air quality. The shared `heroSmoke`.
enum HeroSmoke: SharedEnumMirror {
    case haze
    case ash

    /// `walk` is the verdict on the hour under way; nil without a forecast.
    static func from(walk: WalkCheck?, conditionMain: String) -> HeroSmoke? {
        HeroSmokeKt.heroSmoke(walk: walk?.shared, conditionMain: conditionMain).map { HeroSmoke(ordinal: $0.ordinal) }
    }
}

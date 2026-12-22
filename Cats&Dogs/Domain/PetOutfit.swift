import Foundation
@preconcurrency import SunnyMistyRules

/// What the pets wear and hold in the hero scene: the weather's props for `mood`, and a seasonal
/// theme's costumes on top. A costume only takes the place of what it covers: Misty's witch hat
/// replaces anything the weather puts on her head, Sunny's bandana anything round his neck, and the
/// other pet keeps theirs. After dark (by the clock) the costumes come off, whatever the weather.
/// The shared `PetAccessory`, in the same order.
enum PetAccessory: SharedEnumMirror {
    /// Over both pets in the rain.
    case umbrella
    /// Sunny's, on a warm clear day.
    case sunglasses
    /// Round Sunny's neck in the snow or cold.
    case dogScarf
    /// Round Misty's neck in the snow or cold.
    case catScarf
    case witchHat
    case bandana
}

enum PetOutfit {
    /// The shared `sceneAccessories`.
    static func accessories(mood: PetMood, decorations: Set<SceneDecoration>, dark: Bool) -> Set<PetAccessory> {
        let accessories = SeasonalThemeKt.sceneAccessories(
            mood: Shared.PetMood.entries[mood.ordinal],
            decorations: Set(decorations.map(\.shared)),
            dark: dark
        )
        return Set(accessories.map { PetAccessory(ordinal: $0.ordinal) })
    }
}

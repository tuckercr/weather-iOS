import Foundation
@preconcurrency import SunnyMistyRules

/// A look for a day or a stretch of days: the pets' props, the hero card's colours and caption, and
/// a warmer tint on the cards below. Themes are data, not code: the shared module ships the built-in
/// list (`SeasonalThemes.BUILT_IN_JSON`) and Remote Config's `seasonal_themes` can replace the whole
/// list, so a new theme needs no app update as long as it uses decorations the app can draw.
/// `seasonal_themes_enabled` switches them all off. Today's theme comes from the city's own date,
/// so it ends by itself when its day does. The shared `SeasonalTheme`, which parses and dates them.
struct SeasonalTheme: Equatable, Identifiable {
    /// Stable, lowercase ("halloween"); the debug override refers to it.
    let id: String
    let dates: DateRule
    let colors: Colors
    let captions: Captions
    /// What the pet scene adds. Names this version can't draw are dropped, so a newer theme still
    /// shows its colours and captions here.
    let decorations: Set<SceneDecoration>

    struct Colors: Equatable {
        let heroDay: HexColor
        let heroNight: HexColor
        let inkDay: HexColor
        let inkNight: HexColor
        /// The cards below the hero, in light and dark mode.
        let cardLight: HexColor
        let cardDark: HexColor
        /// Each tile's icon and label ("Feels like"), in place of the brand blue. Optional: without
        /// them the tiles keep the brand colour.
        let tileHeaderLight: HexColor?
        let tileHeaderDark: HexColor?
    }

    struct Captions: Equatable {
        let day: [String]
        let night: [String]
    }

    /// When a theme applies, in the city's own calendar: a fixed day, a range (both ends included,
    /// may cross New Year) or the nth weekday of a month (weekday 1 is Sunday, n -1 is the last).
    enum DateRule: Equatable {
        case fixed(month: Int, day: Int)
        case range(fromMonth: Int, fromDay: Int, throughMonth: Int, throughDay: Int)
        case nthWeekday(month: Int, weekday: Int, n: Int)
    }

    #if DEBUG
    /// The same theme on every day of the year, for the debug override.
    var everyDay: SeasonalTheme {
        SeasonalTheme(
            id: id,
            dates: .range(fromMonth: 1, fromDay: 1, throughMonth: 12, throughDay: 31),
            colors: colors,
            captions: captions,
            decorations: decorations
        )
    }
    #endif

    /// One caption per day, picked by the city's date: the night one from sunset on the theme's day,
    /// the day one before, and the day one from midnight to sunrise (still the day's start). Nil when
    /// the theme has none, so the weather's own caption shows. The shared `captionAt`.
    func caption(dark: Bool, at now: Date, timeZone: TimeZone) -> String? {
        shared.captionAt(dark: dark, local: LocalTimeKt.localDateTime(epochSeconds: Shared.epoch(now), utcOffsetSeconds: Shared.offset(timeZone, at: now)))
    }
}

/// The extras a theme can ask the pet scene for. Adding one means drawing it in `PetScene` (and
/// Android's) and adding it to the shared `SceneDecoration`; a theme naming one this version doesn't
/// know just goes without it.
enum SceneDecoration: SharedEnumMirror {
    /// Bats by day; bats and stars after dark.
    case bats
    /// Misty's witch hat, by day. It takes the place of anything the weather puts on Misty's head.
    case witchHat
    /// Sunny's bandana, by day. It takes the place of anything the weather puts round Sunny's neck.
    case bandana
    /// A jack-o'-lantern on Misty's side, lit after dark.
    case jackOLantern
    /// A few autumn leaves drifting in the sky, dimmer after dark.
    case autumnLeaves
    /// A pie on the ground on Misty's side, steaming by day.
    case pie

    var shared: Shared.SceneDecoration { Shared.SceneDecoration.entries[ordinal] }
}

/// 0xRRGGBB, "#F5A94E" in JSON.
struct HexColor: Equatable {
    let rgb: UInt32
}

enum SeasonalThemes {
    /// The list the shared module ships, used until Remote Config has a valid one of its own.
    static let builtIn: [SeasonalTheme] = parse(SunnyMistyRules.SeasonalThemes.shared.BUILT_IN_JSON) ?? []

    /// The themes this version can read, skipping any it can't; nil when the JSON isn't a list, or
    /// none of its themes can be read, so a bad Remote Config value falls back to the built-in list.
    /// The shared `SeasonalThemes.parse`.
    static func parse(_ json: String) -> [SeasonalTheme]? {
        SunnyMistyRules.SeasonalThemes.shared.parse(text: json)?.map(SeasonalTheme.init)
    }

    /// Today's theme in the city's own calendar; nil on an ordinary day. When two cover the same
    /// day, the earlier in the list wins. The shared `SeasonalThemes.themeOn`.
    static func theme(on date: Date, timeZone: TimeZone, in themes: [SeasonalTheme]) -> SeasonalTheme? {
        let shared = themes.map(\.shared)
        let theme = SunnyMistyRules.SeasonalThemes.shared.themeOn(
            epochSeconds: Shared.epoch(date),
            utcOffsetSeconds: Shared.offset(timeZone, at: date),
            themes: shared
        )
        return theme.flatMap { theme in shared.firstIndex { $0 === theme }.map { themes[$0] } }
    }
}

// MARK: - To and from the shared types

extension SeasonalTheme {
    init(_ theme: Shared.SeasonalTheme) {
        let colors = theme.colors
        func hex(_ value: Int32) -> HexColor { HexColor(rgb: UInt32(bitPattern: value)) }
        self.init(
            id: theme.id,
            dates: DateRule(theme.dates),
            colors: Colors(
                heroDay: hex(colors.heroDay),
                heroNight: hex(colors.heroNight),
                inkDay: hex(colors.inkDay),
                inkNight: hex(colors.inkNight),
                cardLight: hex(colors.cardLight),
                cardDark: hex(colors.cardDark),
                tileHeaderLight: colors.tileHeaderLight.map { hex($0.int32Value) },
                tileHeaderDark: colors.tileHeaderDark.map { hex($0.int32Value) }
            ),
            captions: Captions(day: theme.captions.day, night: theme.captions.night),
            decorations: Set(theme.decorations.map { SceneDecoration(ordinal: $0.ordinal) })
        )
    }

    var shared: Shared.SeasonalTheme {
        func int(_ hex: HexColor) -> Int32 { Int32(bitPattern: hex.rgb) }
        return Shared.SeasonalTheme(
            id: id,
            dates: dates.shared,
            colors: Shared.SeasonalTheme.Colors(
                heroDay: int(colors.heroDay),
                heroNight: int(colors.heroNight),
                inkDay: int(colors.inkDay),
                inkNight: int(colors.inkNight),
                cardLight: int(colors.cardLight),
                cardDark: int(colors.cardDark),
                tileHeaderLight: colors.tileHeaderLight.map { KotlinInt(value: int($0)) },
                tileHeaderDark: colors.tileHeaderDark.map { KotlinInt(value: int($0)) }
            ),
            captions: Shared.SeasonalTheme.Captions(day: captions.day, night: captions.night),
            decorations: Set(decorations.map(\.shared))
        )
    }
}

extension SeasonalTheme.DateRule {
    init(_ rule: any SunnyMistyRules.DateRule) {
        switch rule {
        case let range as DateRuleRange:
            self = .range(fromMonth: Int(range.fromMonth), fromDay: Int(range.fromDay), throughMonth: Int(range.throughMonth), throughDay: Int(range.throughDay))
        case let nth as DateRuleNthWeekday:
            self = .nthWeekday(month: Int(nth.month), weekday: Int(nth.weekday), n: Int(nth.n))
        default:
            let fixed = rule as? DateRuleFixed
            self = .fixed(month: Int(fixed?.month ?? 0), day: Int(fixed?.day ?? 0))
        }
    }

    var shared: any SunnyMistyRules.DateRule {
        switch self {
        case let .fixed(month, day): DateRuleFixed(month: Int32(month), day: Int32(day))
        case let .range(fromMonth, fromDay, throughMonth, throughDay):
            DateRuleRange(fromMonth: Int32(fromMonth), fromDay: Int32(fromDay), throughMonth: Int32(throughMonth), throughDay: Int32(throughDay))
        case let .nthWeekday(month, weekday, n): DateRuleNthWeekday(month: Int32(month), weekday: Int32(weekday), n: Int32(n))
        }
    }
}

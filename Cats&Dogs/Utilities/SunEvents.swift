import Foundation
@preconcurrency import SunnyMistyRules

/// A sunrise or a sunset, shown in the hourly strip as a slim marker between the hours it falls
/// between ("6:50" between 6 PM and 7 PM). The rules are the shared module's (`SunEvents.kt`).
struct SunEvent: Equatable, Identifiable {
    enum Kind: Equatable {
        case sunrise, sunset
    }

    let kind: Kind
    let epochSeconds: Int

    var id: String { "\(kind)-\(epochSeconds)" }

    var name: String { kind == .sunrise ? String(localized: "Sunrise", comment: "Sunrise or sunset marker in the hourly strip") : String(localized: "Sunset", comment: "Sunrise or sunset marker in the hourly strip") }

    /// "6:50" in the city's time zone, without AM or PM: the hours either side say which.
    func shortTime(timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = timeZone
        formatter.locale = .current
        formatter.dateFormat = "h:mm"
        return formatter.string(from: Date(timeIntervalSince1970: TimeInterval(epochSeconds)))
    }

    /// What VoiceOver reads: "Sunset, 6:50 PM".
    func spoken(timeZone: TimeZone) -> String {
        String(localized: "\(name), \(WeatherFormatting.epochTime(epochSeconds, timeZone: timeZone))", comment: "Spoken by VoiceOver: Sunrise or Sunset, then the time")
    }

    /// The forecast's sunrises and sunsets, from Open-Meteo. When it has none (the OpenWeather
    /// 3-hourly fallback, or a forecast cached before they were kept), today's from `weather`, the
    /// current reading with its sun times moved to today. The shared `sunEvents`.
    static func all(forecast: [DayForecast], weather: CurrentWeather) -> [SunEvent] {
        SunEventsKt.sunEvents(forecast: forecast.map(\.shared), weather: weather.shared).map(SunEvent.init)
    }
}

extension SunEvent {
    init(_ event: SunnyMistyRules.SunEvent) {
        self.init(kind: event.sunrise ? .sunrise : .sunset, epochSeconds: Int(event.epochSeconds))
    }

    var shared: SunnyMistyRules.SunEvent {
        SunnyMistyRules.SunEvent(sunrise: kind == .sunrise, epochSeconds: Int64(epochSeconds))
    }
}

/// One cell of the hourly strip: an hour, or a sunrise or sunset between two of them.
enum HourlyStripItem: Equatable, Identifiable {
    case hour(HourlySlot)
    case sun(SunEvent)

    var id: String {
        switch self {
        case let .hour(slot): "hour-\(slot.id)"
        case let .sun(event): event.id
        }
    }

    /// The hours with each sunrise and sunset still to come placed before the first hour starting at
    /// or after it, so a 6:50 sunset sits between 6 PM and 7 PM. The shared `hourlyStrip`.
    static func strip(_ slots: [HourlySlot], events: [SunEvent], now: Date) -> [HourlyStripItem] {
        let shared = slots.map(\.shared)
        // The slots come back by identity, so `shared` must outlive the lookups: a released wrapper
        // could come back as a new object, or another's address.
        return withExtendedLifetime(shared) {
            let index = Dictionary(shared.enumerated().map { (ObjectIdentifier($0.element), $0.offset) }, uniquingKeysWith: { first, _ in first })
            return SunEventsKt.hourlyStrip(slots: shared, events: events.map(\.shared), nowEpochSeconds: Shared.epoch(now)).compactMap { item in
                switch item {
                case let hour as HourlyStripItemHour: index[ObjectIdentifier(hour.slot)].map { .hour(slots[$0]) }
                case let sun as HourlyStripItemSun: .sun(SunEvent(sun.event))
                default: nil
                }
            }
        }
    }
}

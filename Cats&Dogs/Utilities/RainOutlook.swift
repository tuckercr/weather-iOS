import Foundation
@preconcurrency import SunnyMistyRules

/// The Rain outlook card under the hourly strip: the chance of rain hour by hour from the hour in
/// progress, with a headline, when it dries out and how much falls. The hourly icon is the best
/// model's call and the chance is the ensemble's, so they can disagree; the chart shows the chance.
/// The shared `rainOutlook` decides what the card says, as values; these are its words.
struct RainOutlook: Equatable {
    struct Bar: Equatable {
        /// As in the hourly strip: "3 PM".
        let hour: String
        /// Chance of rain as the hourly strip shows it: 0, or 10...100 in steps of 10.
        let chance: Int
        /// The hour's rain and snow in mm of water; nil when the source doesn't say.
        let amountMm: Double?
        let units: WeatherUnits

        /// Under every other bar, where "3 PM" would crowd its neighbours: "3PM".
        var compactHour: String { hour.replacingOccurrences(of: " ", with: "") }

        /// The amount, from 0.1 mm or 0.01 in (the shared `amountShown`): "2.5 mm", "0.1 in". Nil for
        /// less, or when unknown.
        var amountText: String? {
            let bar = RainBar(hour: hour, chance: Int32(chance), amountMm: amountMm.kotlin)
            guard let amount = bar.amountShown(units: units.shared) else { return nil }
            return switch units {
            case .metric: String(localized: "\(RainOutlook.text(amount)) mm", comment: "Rain amount with its unit")
            case .imperial: String(localized: "\(RainOutlook.text(amount)) in", comment: "Rain amount with its unit")
            }
        }

        /// Shown above the bar when it's tapped: "3 PM · 70%", or "3 PM · 70% · 2.5 mm".
        var label: String {
            guard let amountText else { return String(localized: "\(hour) · \(chance)%", comment: "Rain outlook bar label: hour, chance of rain and amount") }
            return String(localized: "\(hour) · \(chance)% · \(amountText)", comment: "Rain outlook bar label: hour, chance of rain and amount")
        }

        /// "3 PM, 70% chance of rain, about 2.5 mm".
        var accessibilityLabel: String {
            if let amountText {
                return String(localized: "\(hour), \(chance)% chance of rain, about \(amountText)", comment: "Rain outlook bar, spoken by VoiceOver: hour, chance of rain and amount")
            }
            return String(localized: "\(hour), \(chance)% chance of rain", comment: "Rain outlook bar, spoken by VoiceOver: hour and chance of rain")
        }
    }

    let headline: String
    let detail: String
    let bars: [Bar]

    /// Nil when switched off, with no hours, or when no hour in the chart reaches `minChance`.
    /// - Parameters:
    ///   - slots: the upcoming hours from the one in progress, as the hourly strip shows them.
    ///   - hours: how many of them to chart.
    ///   - nextRain: the next-rain line when it would show. The card takes its place, so its words
    ///     ("Rain starting around 3:15 PM", in `timeZone`) become the headline.
    static func from(
        _ slots: [HourlySlot],
        enabled: Bool,
        hours: Int,
        minChance: Int,
        units: WeatherUnits,
        nextRain: NextRain?,
        timeZone: TimeZone
    ) -> RainOutlook? {
        guard let outlook = RainOutlookKt.rainOutlook(
            slots: slots.map(\.shared),
            settings: RainOutlookSettings(enabled: enabled, hours: Int32(clamping: max(hours, 0)), minChance: Int32(clamping: minChance)),
            units: units.shared,
            nextRain: nextRain?.shared
        ) else { return nil }

        let headline: String = switch outlook.headline {
        case let line as RainOutlookHeadlineNextRain: NextRain(line.nextRain)?.line(timeZone: timeZone) ?? ""
        case let likely as RainOutlookHeadlineLikely:
            if let time = likely.hour {
                String(localized: "Rain likely around \(time)", comment: "Rain outlook headline. The argument is an hour.")
            } else {
                String(localized: "Rain likely now", comment: "Rain outlook headline")
            }
        default:
            if let time = (outlook.headline as? RainOutlookHeadlineChance)?.hour {
                String(localized: "A chance of rain around \(time)", comment: "Rain outlook headline. The argument is an hour.")
            } else {
                String(localized: "A chance of rain now", comment: "Rain outlook headline")
            }
        }

        let lastWet = outlook.lastWetHour
        var sentences = [
            outlook.staysUp
                ? String(localized: "The chance stays up past \(lastWet).", comment: "Rain outlook: when the rain ends. The argument is an hour.")
                : String(localized: "Drying out after \(lastWet).", comment: "Rain outlook: when the rain ends. The argument is an hour."),
        ]
        if let total = outlook.total.map(amountSentence) {
            sentences.append(total)
        }

        return RainOutlook(
            headline: headline,
            detail: sentences.joined(separator: " "),
            bars: outlook.bars.map { bar in
                Bar(hour: bar.hour, chance: Int(bar.chance), amountMm: bar.amountMm?.doubleValue, units: units)
            }
        )
    }

    /// "About 2.5 mm in all." (one decimal below 10 mm, whole from 10), "About 0.25 inches in all."
    /// or "About 1 inch in all."; nil below 0.5 mm or 0.01 in. The shared `rainTotal`.
    static func amountSentence(totalMm: Double, units: WeatherUnits) -> String? {
        RainOutlookKt.rainTotal(totalMm: totalMm, units: units.shared).map(amountSentence)
    }

    private static func amountSentence(_ total: any RainTotal) -> String {
        switch total {
        case let mm as RainTotalMillimetres:
            String(localized: "About \(text(mm.amount)) mm in all.", comment: "Rain outlook: how much rain falls in all")
        case let inches as RainTotalInches:
            String(localized: "About \(text(inches.amount)) inches in all.", comment: "Rain outlook: how much rain falls in all. The argument is a decimal number of inches.")
        default:
            String(localized: "About 1 inch in all.", comment: "Rain outlook: how much rain falls in all")
        }
    }

    /// An amount the shared rules rounded, with the decimals they kept, in the phone's digits and
    /// decimal separator: "2.5" ("2,5" in Germany), "12", "0.25". As Android writes it.
    static func text(_ amount: RainAmount, locale: Locale = .current) -> String {
        let decimals = Int(amount.decimals)
        return amount.value.formatted(.number.precision(.fractionLength(decimals)).grouping(.never).locale(locale))
    }
}

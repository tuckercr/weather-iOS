import Foundation
@preconcurrency import SunnyMistyRules

/// The rules shared with the Android app (tuckercr/sunny-misty-shared, Kotlin Multiplatform).
enum SharedRules {
    /// The shared rules' version, for logs and the debug screen.
    static var version: String { RulesVersion.shared.NAME }
}

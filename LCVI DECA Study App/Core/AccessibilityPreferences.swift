//
//  AccessibilityPreferences.swift
//  LCVI DECA Study App
//
//  App-specific accessibility preferences resolved with the corresponding iOS
//  settings. A system preference always wins. Text size uses a Dynamic Type floor.
//

import SwiftUI

// MARK: - Text size

/// Minimum text size for Glass. A larger iOS setting still wins.
enum AppTextSize: String, CaseIterable, Identifiable {
    case system, larger, largest

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system:  return "System"
        case .larger:  return "Larger"
        case .largest: return "Largest"
        }
    }

    var detail: String {
        switch self {
        case .system:  return "Follows the text size set in iOS."
        case .larger:  return "At least one size above the iOS default. A bigger size set in iOS still wins."
        case .largest: return "The largest size Glass is built for. A bigger size set in iOS still wins."
        }
    }

    /// The smallest size Glass will draw; anything larger set in iOS still
    /// wins. Deliberately **not** optional: `.system` floors at `.xSmall`,
    /// which is the bottom of `DynamicTypeSize`, so the range contains every
    /// size and the clamp cannot bite. See the resolver for why the "do not
    /// interfere" case has to be a real value rather than a missing modifier.
    var floor: DynamicTypeSize {
        switch self {
        case .system:  return .xSmall
        case .larger:  return .xLarge
        case .largest: return .xxxLarge
        }
    }
}

// MARK: - The app's own keys

private struct GlassReduceMotionKey: EnvironmentKey { static let defaultValue = false }
private struct GlassDifferentiateWithoutColorKey: EnvironmentKey { static let defaultValue = false }
private struct GlassReduceTransparencyKey: EnvironmentKey { static let defaultValue = false }
private struct GlassLargerTapTargetsKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// iOS's Reduce Motion, or the student's choice in Glass.
    var glassReduceMotion: Bool {
        get { self[GlassReduceMotionKey.self] }
        set { self[GlassReduceMotionKey.self] = newValue }
    }

    /// iOS's Differentiate Without Color, or the student's choice in Glass.
    var glassDifferentiateWithoutColor: Bool {
        get { self[GlassDifferentiateWithoutColorKey.self] }
        set { self[GlassDifferentiateWithoutColorKey.self] = newValue }
    }

    /// iOS's Reduce Transparency, or the student's choice in Glass.
    var glassReduceTransparency: Bool {
        get { self[GlassReduceTransparencyKey.self] }
        set { self[GlassReduceTransparencyKey.self] = newValue }
    }

    /// Grows every hand-drawn control past the 44pt minimum. Has no iOS
    /// counterpart. It is Glass's alone.
    var glassLargerTapTargets: Bool {
        get { self[GlassLargerTapTargetsKey.self] }
        set { self[GlassLargerTapTargetsKey.self] = newValue }
    }
}

// MARK: - Resolution

extension View {
    /// Applied once, in the app entry, above `RootView`.
    func resolvedAccessibilityPreferences(_ settings: UserSettings) -> some View {
        modifier(AccessibilityPreferenceResolver(settings: settings))
    }
}

private struct AccessibilityPreferenceResolver: ViewModifier {
    // Observe directly because nested `ObservableObject` changes do not propagate.
    @ObservedObject var settings: UserSettings

    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var systemDifferentiateWithoutColor
    @Environment(\.accessibilityReduceTransparency) private var systemReduceTransparency

    func body(content: Content) -> some View {
        // Applied unconditionally. An `if` here — a floor for `.larger` and
        // bare `content` for `.system` — is a `_ConditionalContent`, and
        // SwiftUI treats its two branches as different views: switching
        // between them tore down everything under this modifier, which is the
        // whole app. Changing the text size in onboarding therefore threw the
        // student back to the prologue, and changing it in Settings dropped
        // them on the Study tab. `.system` floors at `.xSmall` instead, which
        // clamps nothing and keeps one view type across all three options.
        content
            .dynamicTypeSize(settings.appTextSize.floor...)
            .environment(\.glassReduceMotion,
                         systemReduceMotion || settings.prefersReducedMotion)
            .environment(\.glassDifferentiateWithoutColor,
                         systemDifferentiateWithoutColor || settings.prefersSymbolMarks)
            .environment(\.glassReduceTransparency,
                         systemReduceTransparency || settings.prefersPlainBackground)
            .environment(\.glassLargerTapTargets, settings.prefersLargerTapTargets)
    }
}

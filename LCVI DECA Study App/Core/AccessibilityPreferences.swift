//
//  AccessibilityPreferences.swift
//  LCVI DECA Study App
//
//  The student's own accessibility switches, resolved against iOS's.
//
//  Glass has honoured Reduce Motion, Differentiate Without Color and Reduce
//  Transparency since the §5b pass. What it could not do is let someone turn
//  one on **for Glass alone** — and a student who wants calmer motion in a
//  study app at 11pm does not necessarily want their whole phone changed, nor
//  should they have to leave the app and hunt through iOS Settings to find out.
//
//  **The obvious implementation does not exist.** SwiftUI's accessibility
//  environment values are read-only — `EnvironmentValues.accessibilityReduceMotion`
//  is declared `{ get }`, and only the underscored `_accessibilityReduceMotion`
//  has a setter, which is SPI and cannot ship. So overriding the system key and
//  letting the app's sixty-odd existing readers pick it up is off the table.
//
//  What replaces it: the app carries **its own keys**, resolved once at the
//  root as `system || the student's choice`, and every reader inside the app
//  reads those instead. The names mirror SwiftUI's, and each reader's variable
//  kept its name, so a call site reads exactly as it did before.
//
//  Three things follow from that and are worth knowing:
//
//  • **The resolver has to sit above `RootView`**, in the app entry, because a
//    view cannot read an environment value its own body injects.
//  • **Nothing here can turn an iOS setting *off*.** The resolution is `or`,
//    never `and`. A student who set Reduce Motion system-wide gets reduced
//    motion in Glass whatever this screen says, which is the only honest way
//    round: the system setting is a statement about the person, not about one
//    app's preferences.
//  • **Text size is different and uses a real system modifier.** `dynamicTypeSize`
//    *is* settable, and a partial range sets a floor — `.dynamicTypeSize(.xLarge...)`
//    raises anyone below xLarge and leaves everyone above it alone. A fixed
//    size would have *shrunk* text for a student whose iOS setting was already
//    larger, which is the failure mode this avoids.
//

import SwiftUI

// MARK: - Text size

/// A floor under Glass's text, independent of the iOS setting.
///
/// Deliberately a floor rather than a size. §5 proves the layout to 134%
/// (`.xxxLarge`) and §5b gates everything above it, so `.largest` lands exactly
/// on the top of the measured range rather than somewhere nobody has measured.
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
        case .larger:  return "At least one step up, whatever iOS is set to."
        case .largest: return "The largest size Glass is built for. A bigger size set in iOS still wins."
        }
    }

    /// `nil` means "do not interfere". Otherwise the smallest size Glass will
    /// draw; anything larger set in iOS still wins.
    var floor: DynamicTypeSize? {
        switch self {
        case .system:  return nil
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
    /// counterpart — it is Glass's alone.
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
    // Observed directly rather than reached through `AppStore`: nested
    // `ObservableObject`s do not propagate (§8.11), and a toggle that only took
    // effect on the next full refresh would look broken at the moment it is
    // switched.
    @ObservedObject var settings: UserSettings

    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var systemDifferentiateWithoutColor
    @Environment(\.accessibilityReduceTransparency) private var systemReduceTransparency

    func body(content: Content) -> some View {
        applyTextFloor(to: content)
            .environment(\.glassReduceMotion,
                         systemReduceMotion || settings.prefersReducedMotion)
            .environment(\.glassDifferentiateWithoutColor,
                         systemDifferentiateWithoutColor || settings.prefersSymbolMarks)
            .environment(\.glassReduceTransparency,
                         systemReduceTransparency || settings.prefersPlainBackground)
            .environment(\.glassLargerTapTargets, settings.prefersLargerTapTargets)
    }

    @ViewBuilder
    private func applyTextFloor(to content: Content) -> some View {
        if let floor = settings.appTextSize.floor {
            content.dynamicTypeSize(floor...)
        } else {
            content
        }
    }
}

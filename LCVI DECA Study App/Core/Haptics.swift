//
//  Haptics.swift
//  LCVI DECA Study App
//
//  Central haptic vocabulary. UIKit generators are used so the app works
//  identically on iOS 16 (iPhone 8) and on current devices.
//

import UIKit
import SwiftUI

/// How hard every haptic in the app lands. Standard is what the app has
/// always played, byte for byte, so a student who never opens this setting
/// feels no change.
enum HapticStrength: String, CaseIterable, Identifiable {
    case light, standard, strong

    var id: String { rawValue }

    var title: String {
        switch self {
        case .light:    return "Light"
        case .standard: return "Standard"
        case .strong:   return "Strong"
        }
    }
}

@MainActor
enum Haptics {
    /// Toggled from Settings; persisted alongside the rest of user settings.
    static var enabled: Bool = true
    /// Chosen in Settings; persisted alongside the rest of user settings.
    static var strength: HapticStrength = .standard

    private static let soft = UIImpactFeedbackGenerator(style: .soft)
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let medium = UIImpactFeedbackGenerator(style: .medium)
    private static let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private static let selection = UISelectionFeedbackGenerator()
    private static let notice = UINotificationFeedbackGenerator()

    static func prepare() {
        guard enabled else { return }
        switch strength {
        case .light:    soft.prepare()
        case .standard: light.prepare()
        case .strong:   heavy.prepare()
        }
        medium.prepare()
        selection.prepare()
        notice.prepare()
    }

    /// Light tap; selecting an answer, tapping a row.
    static func tap() {
        guard enabled else { return }
        switch strength {
        case .light:    soft.impactOccurred(intensity: 0.45)
        case .standard: light.impactOccurred(intensity: 0.7)
        case .strong:   medium.impactOccurred(intensity: 0.9)
        }
    }

    /// Direct impact control, used to score animation beats such as a badge
    /// landing and bouncing. Light and Strong move the style one step down or
    /// up as well as the intensity, because intensity alone cannot make a
    /// light generator feel heavy or a heavy one feel soft.
    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle,
                       intensity: CGFloat = 1.0) {
        guard enabled else { return }
        let step: Int
        switch style {
        case .light, .soft:  step = 0
        case .heavy, .rigid: step = 2
        default:             step = 1
        }
        switch strength {
        case .light:
            let generator = [soft, light, medium][step]
            generator.impactOccurred(intensity: intensity * 0.6)
        case .standard:
            let generator = [light, medium, heavy][step]
            generator.impactOccurred(intensity: intensity)
        case .strong:
            let generator = [medium, heavy, heavy][step]
            generator.impactOccurred(intensity: min(1, intensity * 1.3))
        }
    }

    static func select() {
        guard enabled else { return }
        switch strength {
        case .light, .standard: selection.selectionChanged()
        // The selection tick has no intensity, so Strong swaps it for a real
        // impact rather than playing the same tick as Standard.
        case .strong:           light.impactOccurred(intensity: 1.0)
        }
    }

    /// Correct answer / achievement unlocked.
    static func success() {
        guard enabled else { return }
        switch strength {
        // A notification cannot be played softer, so Light spells each one
        // out in soft taps: two rising for right, three level for wrong, so
        // the two still feel different with the screen out of sight.
        case .light:    pattern([0.35, 0.6])
        case .standard: notice.notificationOccurred(.success)
        case .strong:   reinforced(.success, intensity: 0.9)
        }
    }

    /// Wrong answer.
    static func error() {
        guard enabled else { return }
        switch strength {
        case .light:    pattern([0.5, 0.5, 0.5])
        case .standard: notice.notificationOccurred(.error)
        case .strong:   reinforced(.error, intensity: 1.0)
        }
    }

    static func warning() {
        guard enabled else { return }
        switch strength {
        case .light:    pattern([0.55, 0.55])
        case .standard: notice.notificationOccurred(.warning)
        case .strong:   reinforced(.warning, intensity: 0.8)
        }
    }

    /// Finishing a session.
    static func sessionComplete() {
        guard enabled else { return }
        impact(.medium)
    }

    /// Daily goal reached; a short rising pattern.
    static func celebrate() {
        guard enabled else { return }
        success()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 130_000_000)
            guard enabled else { return }
            impact(.medium, intensity: 0.8)
            try? await Task.sleep(nanoseconds: 110_000_000)
            guard enabled else { return }
            impact(.heavy, intensity: 1.0)
        }
    }

    /// Stronger celebration; streak freeze earned.
    static func bigCelebrate() {
        guard enabled else { return }
        Task { @MainActor in
            for i in 0..<3 {
                guard enabled else { return }
                impact(.heavy, intensity: 0.6 + Double(i) * 0.2)
                try? await Task.sleep(nanoseconds: 120_000_000)
            }
            guard enabled else { return }
            success()
        }
    }

    /// Soft taps 90ms apart, at the given intensities. Light mode's stand-in
    /// for a notification.
    private static func pattern(_ intensities: [CGFloat]) {
        guard let first = intensities.first else { return }
        soft.impactOccurred(intensity: first)
        Task { @MainActor in
            for intensity in intensities.dropFirst() {
                try? await Task.sleep(nanoseconds: 90_000_000)
                guard enabled else { return }
                soft.impactOccurred(intensity: intensity)
            }
        }
    }

    /// The system notification followed by a heavy impact on its last beat,
    /// which is how Strong adds weight to a pattern that has no intensity.
    private static func reinforced(_ type: UINotificationFeedbackGenerator.FeedbackType,
                                   intensity: CGFloat) {
        notice.notificationOccurred(type)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 110_000_000)
            guard enabled else { return }
            heavy.impactOccurred(intensity: intensity)
        }
    }
}

/// Button style that pairs a spring press animation with a light haptic.
struct PressableButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.97
    var haptic: Bool = true
    /// Called as the finger lifts or slides off.
    var onRelease: (() -> Void)? = nil
    @Environment(\.glassReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? scale : 1))
            // Pressed glass catches the light: a small brightness lift while
            // the finger is down, in both themes.
            .brightness(configuration.isPressed && !reduceMotion ? 0.05 : 0)
            // Lower damping gives the release a brief, visible spring.
            .animation(.spring(response: 0.3, dampingFraction: 0.52), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { pressed in
                if pressed && haptic { Haptics.tap() }
                if !pressed { onRelease?() }
            }
    }
}

extension ButtonStyle where Self == PressableButtonStyle {
    static var pressable: PressableButtonStyle { PressableButtonStyle() }
}

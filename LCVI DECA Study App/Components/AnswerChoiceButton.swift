//
//  AnswerChoiceButton.swift
//  LCVI DECA Study App
//
//  The single most-used control in the app: a large, high-contrast answer row
//  with distinct neutral / selected / correct / wrong states.
//

import SwiftUI

enum AnswerChoiceState: Equatable {
    case neutral
    case selected
    case correct
    case wrong
    case dimmed
}

struct AnswerChoiceButton: View {
    let letter: String
    let text: String
    let state: AnswerChoiceState
    var isLocked: Bool = false
    var action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var checkScale: CGFloat = 0.4
    @State private var shake: CGFloat = 0
    /// The letter disc's bump when this row stops being neutral. It is the
    /// smallest thing on the row and the one the eye is already on, which is
    /// why it is what reacts rather than the row.
    @State private var discPop: CGFloat = 1

    private var foreground: Color {
        switch state {
        case .correct: return Palette.success
        case .wrong:   return Palette.danger
        case .selected: return Palette.accent
        case .dimmed:  return Palette.textTertiary
        case .neutral: return Palette.textPrimary
        }
    }

    private var fill: Color {
        switch state {
        case .correct: return Palette.successSoft
        case .wrong:   return Palette.dangerSoft
        case .selected: return Palette.accentSoft
        case .dimmed, .neutral: return Palette.card
        }
    }

    /// Only the states that *mean* something are outlined.
    ///
    /// Every row used to carry a border — a hairline when neutral, 2pt when
    /// answered. Borderless is the rule now, so an unanswered row is a plain
    /// card and the outline is back to being a signal rather than a frame: if
    /// there is a ring around a choice, the choice has been marked. That
    /// matters more here than anywhere else in the app, which is why the
    /// meaningful states keep an outline at all rather than relying on fill.
    private var border: Color? {
        switch state {
        case .correct:  return Palette.success
        case .wrong:    return Palette.danger
        case .selected: return Palette.accent
        case .dimmed, .neutral: return nil
        }
    }

    private var trailingSymbol: String? {
        switch state {
        case .correct: return "checkmark.circle.fill"
        case .wrong:   return "xmark.circle.fill"
        default:       return nil
        }
    }

    var body: some View {
        Button(action: {
            guard !isLocked else { return }
            action()
        }) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    Circle()
                        .fill(state == .neutral || state == .dimmed
                              ? Palette.cardSunken
                              : foreground.opacity(0.18))
                        .frame(width: 34, height: 34)
                    Text(letter)
                        .font(.appSans(15, weight: .bold))
                        .foregroundStyle(state == .neutral || state == .dimmed
                                         ? Palette.textSecondary : foreground)
                }
                .scaleEffect(discPop)
                // The ring is mounted by the state rather than driven by a
                // binding, so it plays once and leaves. `.id` is what makes a
                // second correct answer in the same reused row bloom again
                // rather than reuse a ring that has already finished.
                .overlay {
                    if state == .correct, !reduceMotion {
                        BloomRing(color: Palette.success, size: 34)
                            .id(text)
                    }
                }

                Text(text)
                    .font(.appCallout)
                    .foregroundStyle(state == .dimmed ? Palette.textSecondary : Palette.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if let trailingSymbol {
                    Image(systemName: trailingSymbol)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(foreground)
                        .scaleEffect(checkScale)
                        .onAppear {
                            if reduceMotion {
                                checkScale = 1
                            } else {
                                withAnimation(.spring(response: 0.34, dampingFraction: 0.55)) {
                                    checkScale = 1
                                }
                            }
                        }
                }
            }
            .padding(.vertical, 17)
            .padding(.horizontal, 16)
            .frame(minHeight: 62)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(fill)
            )
            .overlay {
                if let border {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(border, lineWidth: 2)
                }
            }
            // A machined edge on the unanswered rows only. Once a row is
            // marked, the coloured outline is the signal and a second edge
            // competing with it is noise.
            .metalRim(cornerRadius: 22, strength: state == .neutral ? 0.14 : 0)
            .opacity(state == .dimmed ? 0.62 : 1)
            .offset(x: shake)
        }
        // 0.985 -> 0.975. At a point and a half on a 353pt row the squash was
        // arithmetic rather than feedback; the haptic was doing all the work.
        .buttonStyle(PressableButtonStyle(scale: 0.975, haptic: false))
        .disabled(isLocked)
        .onChange(of: state) { newValue in
            guard !reduceMotion else { return }

            // Any state worth drawing gets the bump — selected, right or
            // wrong. Being marked at all is the event; which mark it is, is
            // carried by colour and by the shake below.
            if newValue != .neutral && newValue != .dimmed {
                withAnimation(Motion.bubble) { discPop = 1.22 }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                    withAnimation(Motion.bubble) { discPop = 1 }
                }
            }

            guard newValue == .wrong else { return }
            withAnimation(.spring(response: 0.16, dampingFraction: 0.3)) { shake = -7 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                withAnimation(.spring(response: 0.24, dampingFraction: 0.4)) { shake = 0 }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Option \(letter). \(text)")
        .accessibilityValue(accessibilityValue)
        .accessibilityAddTraits(state == .selected ? [.isSelected, .isButton] : .isButton)
    }

    private var accessibilityValue: String {
        switch state {
        case .correct:  return "Correct answer"
        case .wrong:    return "Your answer, incorrect"
        case .selected: return "Selected"
        default:        return ""
        }
    }
}

// MARK: - Feedback banner

struct AnimatedFeedbackBanner: View {
    let isCorrect: Bool
    var title: String? = nil
    var message: String? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var tint: Color { isCorrect ? Palette.success : Palette.danger }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: isCorrect ? "checkmark.seal.fill" : "exclamationmark.circle.fill")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(title ?? (isCorrect ? "Correct" : "Not quite"))
                    .font(.appBodyMedium)
                    .foregroundStyle(Palette.textPrimary)
                if let message {
                    Text(message)
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(isCorrect ? Palette.successSoft : Palette.dangerSoft)
        )
        .transition(reduceMotion
                    ? .opacity
                    : .asymmetric(insertion: .move(edge: .top).combined(with: .opacity),
                                  removal: .opacity))
        .accessibilityElement(children: .combine)
    }
}

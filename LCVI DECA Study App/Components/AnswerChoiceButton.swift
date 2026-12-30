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
    /// Ruled out by the student. Choosing the answer brings it back.
    var isCrossedOut: Bool = false
    /// Set where holding an answer crosses it out, or brings it back.
    var onCrossOut: (() -> Void)? = nil
    var action: () -> Void

    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var checkScale: CGFloat = 0.4
    @State private var shake: CGFloat = 0
    /// The letter disc's bump when this row stops being neutral. It is the
    /// smallest thing on the row and the one the eye is already on, which is
    /// why it is what reacts rather than the row.
    @State private var discPop: CGFloat = 1
    /// True from a hold until the finger lifts, so the lift is not a tap too.
    @State private var wasHeld = false

    private var crossed: Bool { isCrossedOut && state == .neutral }

    private var ink: Color {
        if crossed { return Palette.textSecondary }
        switch state {
        case .selected: return Palette.markFillInk
        case .dimmed:   return Palette.textSecondary
        case .correct:  return Palette.successInk
        case .wrong:    return Palette.dangerInk
        default:        return Palette.textPrimary
        }
    }

    /// The letter's disc.
    private var disc: Color {
        switch state {
        case .correct:  return Palette.success
        case .wrong:    return Palette.danger
        case .selected: return Palette.markFillInk
        default:        return Palette.canvas
        }
    }

    private var discInk: Color {
        if crossed { return Palette.textSecondary }
        switch state {
        case .correct, .wrong: return Palette.card
        case .selected:        return Palette.markFill
        default:               return Palette.textPrimary
        }
    }

    private var fill: Color {
        switch state {
        case .correct:  return Palette.successSoft
        case .wrong:    return Palette.dangerSoft
        case .selected: return Palette.markFill
        default:        return Palette.card
        }
    }

    private var trailingSymbol: String? {
        switch state {
        case .correct: return "checkmark"
        case .wrong:   return "xmark"
        default:       return nil
        }
    }

    var body: some View {
        Button(action: {
            guard !isLocked, !wasHeld else { return }
            action()
        }) {
            HStack(spacing: 14) {
                // Plain, but kept: the AI coach, the exam review and the
                // Mistake Notebook all name an answer by its letter.
                Text(letter)
                    .font(.appSans(15, weight: .semibold))
                    .foregroundStyle(discInk)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(disc))
                    .scaleEffect(discPop)

                Text(text)
                    .font(.appCallout.weight(.semibold))
                    .strikethrough(crossed)
                    .foregroundStyle(ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if let trailingSymbol {
                    Image(systemName: trailingSymbol)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(ink)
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
            .padding(.vertical, isLocked ? 9 : 13)
            .padding(.leading, 14)
            .padding(.trailing, 20)
            .frame(minHeight: isLocked ? 54 : 64)
            .background(
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(fill)
                    .opacity(crossed ? 0.55 : 1)
            )
            .offset(x: shake)
        }
        // 0.985 -> 0.975. At a point and a half on a 353pt row the squash was
        // arithmetic rather than feedback; the haptic was doing all the work.
        .buttonStyle(PressableButtonStyle(scale: 0.975, haptic: false) {
            // After the button's own action, which the lift may also send.
            DispatchQueue.main.async { wasHeld = false }
        })
        // Beside the button and the page's scroll: a finger that moves is
        // scrolling, and ends the hold.
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.5).onEnded { _ in
                wasHeld = true
                onCrossOut?()
            },
            including: canCrossOut ? .all : .subviews)
        .disabled(isLocked)
        .onChange(of: state) { newValue in
            // The rows are reused from question to question (§8.3), so the
            // tick or cross has to start small again once it is gone.
            // Otherwise it pops on the first question and appears at full
            // size on every one after.
            if newValue != .correct && newValue != .wrong { checkScale = 0.4 }

            guard !reduceMotion else { return }

            // Any state worth drawing gets the bump; selected, right or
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
        .modifier(CrossOutAction(name: crossed ? "Bring back" : "Cross out",
                                 action: canCrossOut ? onCrossOut : nil))
    }

    private var canCrossOut: Bool { onCrossOut != nil && !isLocked }

    private var accessibilityValue: String {
        if crossed { return "Crossed out" }
        switch state {
        case .correct:  return "Correct answer"
        case .wrong:    return "Your answer, incorrect"
        case .selected: return "Selected"
        default:        return ""
        }
    }
}

/// Crossing out for VoiceOver, which has no hold. The condition is inside the
/// action list and not round the row, because a row that changes branch is a
/// new row, and every answer was drawn twice while it was being marked (§8.66).
private struct CrossOutAction: ViewModifier {
    let name: String
    let action: (() -> Void)?

    func body(content: Content) -> some View {
        content.accessibilityActions {
            if let action { Button(name, action: action) }
        }
    }
}

/// Says once in a while that answers can be crossed out. It stops for good
/// when the student has done it, or has seen it a few times.
struct CrossOutHint: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        if store.settings.crossOutHintsLeft > 0 {
            Text("Hold an answer to cross it out.")
                .font(.appFootnote)
                .foregroundStyle(Palette.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.top, 6)
                .transition(.opacity)
        }
    }
}

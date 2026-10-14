//
//  CalculatorPanel.swift
//  LCVI DECA Study App
//
//  The scientific calculator, as a panel under the question so the stem and
//  any chart stay on screen while the student works. Every key is drawn
//  here (§2.6). Thirty keys in six rows; `2nd` swaps the left column to the
//  logarithms and the memory keys to their opposites, which keeps the keys
//  the bank actually needs — brackets, x², xʸ, √ and % — always in view.
//

import SwiftUI
import UIKit

struct CalculatorPanel: View {
    @ObservedObject var model: CalculatorModel
    /// Shorter keys on short phones, so the question keeps room above.
    var keyHeight: CGFloat
    var onClose: () -> Void

    @State private var showingHistory = false
    @Environment(\.dynamicTypeSize) private var typeSize

    private let spacing: CGFloat = 6
    private let rows = 6

    private var resolvedKeyHeight: CGFloat {
        keyHeight + (typeSize.isAccessibilitySize ? 6 : 0)
    }

    private var keypadHeight: CGFloat {
        CGFloat(rows) * resolvedKeyHeight + CGFloat(rows - 1) * spacing
    }

    var body: some View {
        VStack(spacing: 8) {
            display
            if showingHistory {
                historyList
                    .frame(height: keypadHeight)
            } else {
                keypad
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                .fill(Palette.card)
                .shadow(color: Palette.shadow.opacity(0.14), radius: 18, x: 0, y: -2)
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Calculator")
    }

    // MARK: Display

    /// The close and history buttons share the expression's line, which is
    /// 22pt of question the student keeps on a short phone.
    private var display: some View {
        VStack(alignment: .trailing, spacing: 2) {
            HStack(spacing: 8) {
                panelButton(symbol: "chevron.down", label: "Close calculator") {
                    Haptics.tap()
                    onClose()
                }
                panelButton(symbol: showingHistory ? "circle.grid.3x3.fill" : "clock.arrow.circlepath",
                            label: showingHistory ? "Show keys" : "History",
                            isOn: showingHistory) {
                    Haptics.select()
                    showingHistory.toggle()
                }
                if model.second {
                    badge("2nd")
                }
                if model.hasMemory {
                    badge("M")
                        .accessibilityLabel("Memory holds \(CalculatorEngine.format(model.memory))")
                }

                Text(model.expressionText.isEmpty ? " " : model.expressionText)
                    .font(.appSans(17, weight: .medium))
                    .foregroundStyle(Palette.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.head)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .accessibilityHidden(true)
            }

            Text(model.resultText.isEmpty ? " " : model.resultText)
                .font(model.error == nil ? .numeric(32, weight: .semibold)
                                         : .appSans(22, weight: .medium))
                .foregroundStyle(model.isPreview ? Palette.textSecondary : Palette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .frame(maxWidth: .infinity, minHeight: 40, alignment: .trailing)
                // The whole state in one stop: the line, then its answer.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Display")
                .accessibilityValue(model.spokenState)
        }
        .padding(.horizontal, 6)
    }

    private func panelButton(symbol: String, label: String, isOn: Bool = false,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(isOn ? Palette.canvas : Palette.textPrimary)
                .frame(width: 34, height: 34)
                .background(Circle().fill(isOn ? Palette.textPrimary : Palette.cardSunken))
                .hitTarget()
        }
        .buttonStyle(PressableButtonStyle(scale: 0.92, haptic: false))
        .accessibilityLabel(label)
    }

    private func badge(_ text: String) -> some View {
        Text(text)
            .font(.appCaptionBold)
            .foregroundStyle(Palette.textPrimary)
            .padding(.horizontal, 8)
            .frame(height: 22)
            .background(Capsule().fill(Palette.cardSunken))
    }

    // MARK: History

    private var historyList: some View {
        Group {
            if model.history.isEmpty {
                Text("Your calculations this session appear here. Tap one to use its answer.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, 20)
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(model.history) { entry in
                            Button {
                                Haptics.tap()
                                model.recall(entry)
                                showingHistory = false
                            } label: {
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(entry.expression)
                                        .font(.appSans(14))
                                        .foregroundStyle(Palette.textSecondary)
                                        .lineLimit(1)
                                        .truncationMode(.head)
                                    Text("= \(CalculatorEngine.format(entry.result))")
                                        .font(.numeric(19, weight: .semibold))
                                        .foregroundStyle(Palette.textPrimary)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.6)
                                }
                                .frame(maxWidth: .infinity, alignment: .trailing)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 9)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(PressableButtonStyle(scale: 0.98, haptic: false))
                            .accessibilityLabel("\(entry.expression) equals \(CalculatorEngine.format(entry.result))")
                            .accessibilityHint("Puts this answer on the line")

                            if entry != model.history.last {
                                Divider().overlay(Palette.stroke)
                            }
                        }
                    }
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                .fill(Palette.cardSunken.opacity(0.5))
        )
    }

    // MARK: Keypad

    private var keypad: some View {
        // `Grid`, so `=` can take two columns and still line up with the
        // keys above it. Every key is flexible, so the columns share equally.
        Grid(horizontalSpacing: spacing, verticalSpacing: spacing) {
            row([.second, .open, .close, .backspace, .clear])
            row([model.second ? .log : .square, .digit(7), .digit(8), .digit(9), .divide])
            row([model.second ? .ln : .power, .digit(4), .digit(5), .digit(6), .multiply])
            row([model.second ? .exp : .sqrt, .digit(1), .digit(2), .digit(3), .subtract])
            row([model.second ? .pow10 : .reciprocal, .digit(0), .point, .percent, .add])
            GridRow {
                key(model.second ? .memorySubtract : .memoryAdd)
                key(model.second ? .memoryClear : .memoryRecall)
                key(.answer)
                key(.equals)
                    .gridCellColumns(2)
            }
        }
    }

    private func row(_ keys: [CalculatorKey]) -> some View {
        GridRow {
            ForEach(keys, id: \.self) { key($0) }
        }
    }

    private func key(_ key: CalculatorKey) -> some View {
        Button {
            press(key)
        } label: {
            Text(key.label)
                .font(.appSans(key.fontSize * (typeSize.isAccessibilitySize ? 1.15 : 1),
                               weight: .medium))
                .foregroundStyle(key.ink(secondOn: model.second))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity)
                .frame(height: resolvedKeyHeight)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(key.fill(secondOn: model.second))
                )
                .overlay {
                    if key.kind == .digit {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(Palette.stroke, lineWidth: 1)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle(scale: 0.94, haptic: false))
        .accessibilityLabel(key.spokenLabel)
    }

    // MARK: Actions

    private func press(_ key: CalculatorKey) {
        Haptics.tap()
        let usedSecond = model.second && key.isSecondLayer
        switch key {
        case .digit(let digit):    model.digit(digit)
        case .point:               model.point()
        case .add:                 model.operation(.add)
        case .subtract:            model.operation(.subtract)
        case .multiply:            model.operation(.multiply)
        case .divide:              model.operation(.divide)
        case .power:               model.operation(.power)
        case .open:                model.openBracket()
        case .close:               model.closeBracket()
        case .square:              model.postfix(.square)
        case .reciprocal:          model.postfix(.reciprocal)
        case .percent:             model.postfix(.percent)
        case .sqrt:                model.function(.sqrt)
        case .log:                 model.function(.log)
        case .ln:                  model.function(.ln)
        case .exp:                 model.function(.exp)
        case .pow10:               model.function(.pow10)
        case .answer:              model.recallAnswer()
        case .memoryRecall:        model.recallMemory()
        case .memoryAdd:           model.addToMemory(subtracting: false)
        case .memorySubtract:      model.addToMemory(subtracting: true)
        case .memoryClear:         model.clearMemory()
        case .backspace:           model.backspace()
        case .clear:               model.clear()
        case .second:
            model.second.toggle()
            return
        case .equals:
            if model.equals() {
                announce(model.resultText.isEmpty ? "" : "Equals \(model.resultText)")
            } else {
                Haptics.error()
                announce(model.resultText)
            }
        }
        // A second-layer key is a one-shot, as on the device.
        if usedSecond { model.second = false }
    }

    /// Keys already speak their own label; the answer is the one thing a
    /// VoiceOver user would otherwise have to go and find.
    private func announce(_ text: String) {
        guard UIAccessibility.isVoiceOverRunning, !text.isEmpty else { return }
        UIAccessibility.post(notification: .announcement, argument: text)
    }
}

// MARK: - Keys

enum CalculatorKey: Hashable {
    case digit(Int), point
    case add, subtract, multiply, divide, power
    case open, close
    case square, reciprocal, percent
    case sqrt, log, ln, exp, pow10
    case answer, memoryRecall, memoryAdd, memorySubtract, memoryClear
    case backspace, clear, second, equals

    enum Kind { case digit, function, operation, equals }

    var kind: Kind {
        switch self {
        case .digit, .point: return .digit
        case .add, .subtract, .multiply, .divide: return .operation
        case .equals: return .equals
        default: return .function
        }
    }

    /// Keys that only appear while `2nd` is on.
    var isSecondLayer: Bool {
        switch self {
        case .log, .ln, .exp, .pow10, .memorySubtract, .memoryClear: return true
        default: return false
        }
    }

    var label: String {
        switch self {
        case .digit(let digit): return "\(digit)"
        case .point:          return "."
        case .add:            return "+"
        case .subtract:       return "−"
        case .multiply:       return "×"
        case .divide:         return "÷"
        case .power:          return "xʸ"
        case .open:           return "("
        case .close:          return ")"
        case .square:         return "x²"
        case .reciprocal:     return "1/x"
        case .percent:        return "%"
        case .sqrt:           return "√"
        case .log:            return "log"
        case .ln:             return "ln"
        case .exp:            return "eˣ"
        case .pow10:          return "10ˣ"
        case .answer:         return "Ans"
        case .memoryRecall:   return "MR"
        case .memoryAdd:      return "M+"
        case .memorySubtract: return "M−"
        case .memoryClear:    return "MC"
        case .backspace:      return "⌫"
        case .clear:          return "AC"
        case .second:         return "2nd"
        case .equals:         return "="
        }
    }

    var spokenLabel: String {
        switch self {
        case .digit(let digit): return "\(digit)"
        case .point:          return "point"
        case .add:            return "plus"
        case .subtract:       return "minus"
        case .multiply:       return "times"
        case .divide:         return "divided by"
        case .power:          return "to the power of"
        case .open:           return "open bracket"
        case .close:          return "close bracket"
        case .square:         return "squared"
        case .reciprocal:     return "inverse"
        case .percent:        return "percent"
        case .sqrt:           return "square root"
        case .log:            return "log"
        case .ln:             return "natural log"
        case .exp:            return "e to the power of"
        case .pow10:          return "10 to the power of"
        case .answer:         return "last answer"
        case .memoryRecall:   return "memory recall"
        case .memoryAdd:      return "memory add"
        case .memorySubtract: return "memory subtract"
        case .memoryClear:    return "memory clear"
        case .backspace:      return "delete"
        case .clear:          return "all clear"
        case .second:         return "second functions"
        case .equals:         return "equals"
        }
    }

    var fontSize: CGFloat {
        switch kind {
        case .digit:     return 22
        case .operation: return 24
        case .equals:    return 26
        case .function:  return label.count > 2 ? 15 : 18
        }
    }

    func fill(secondOn: Bool) -> Color {
        if self == .second && secondOn { return Palette.textPrimary }
        if isSecondLayer { return Palette.emphasisSoft }
        switch kind {
        case .digit:     return Palette.cardRaised
        case .function:  return Palette.cardSunken
        case .operation: return Palette.accentSoft
        case .equals:    return Palette.accent
        }
    }

    func ink(secondOn: Bool) -> Color {
        if self == .second && secondOn { return Palette.canvas }
        switch kind {
        case .digit, .function: return Palette.textPrimary
        case .operation:        return Palette.accent
        case .equals:           return Palette.canvas
        }
    }
}

// MARK: - Layout

/// Sizing shared by the two screens that host the calculator.
enum CalculatorLayout {
    /// An iPhone 8 or SE gives a question screen about 647pt; a mini gives
    /// 728. Below this the keys shrink so the question keeps about 200pt.
    static func isCompact(_ height: CGFloat) -> Bool { height > 0 && height < 700 }

    static func keyHeight(for height: CGFloat) -> CGFloat {
        isCompact(height) ? 40 : 46
    }
}

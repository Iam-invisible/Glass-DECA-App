//
//  CalculatorModel.swift
//  LCVI DECA Study App
//
//  What each key does to the line. One model lives for a whole session, so
//  the last answer, memory and history carry from question to question the
//  way a calculator on the desk would. Nothing is saved when the session ends.
//

import Combine
import Foundation

@MainActor
final class CalculatorModel: ObservableObject {

    struct Entry: Identifiable, Equatable {
        let id = UUID()
        let expression: String
        let result: Decimal
    }

    @Published private(set) var tokens: [CalcToken] = []
    /// After `=`, the line stays on screen above its answer until the next key.
    @Published private(set) var evaluated: Decimal?
    @Published private(set) var error: CalcError?
    @Published private(set) var memory: Decimal = 0
    @Published private(set) var history: [Entry] = []
    /// The `2nd` key: swaps the left column and the memory keys.
    @Published var second = false

    private(set) var answer: Decimal = 0
    static let historyLimit = 12

    // MARK: What the display shows

    var expressionText: String { CalculatorEngine.display(tokens) }

    /// The large line: the answer after `=`, otherwise a live preview once
    /// the line holds more than a bare number.
    var resultText: String {
        if let error { return error.message }
        if let evaluated { return CalculatorEngine.format(evaluated) }
        if let preview { return CalculatorEngine.format(preview) }
        return tokens.isEmpty ? "0" : ""
    }

    var isPreview: Bool { error == nil && evaluated == nil && preview != nil }

    var preview: Decimal? {
        guard tokens.contains(where: { if case .number = $0 { return false }; return true }),
              case .success(let value) = CalculatorEngine.evaluate(tokens)
        else { return nil }
        return value
    }

    var hasMemory: Bool { memory != 0 }

    var spokenState: String {
        if let error { return error.message }
        let line = CalculatorEngine.spoken(tokens)
        if let evaluated {
            return "\(line), equals \(CalculatorEngine.format(evaluated))"
        }
        return line.isEmpty ? "Empty" : line
    }

    // MARK: Keys

    func digit(_ digit: Int) {
        beginEditing(keepingLine: false)
        if case .number(let text) = tokens.last {
            let digits = text.filter(\.isNumber).count
            guard digits < CalculatorEngine.maxDigits else { return }
            tokens[tokens.count - 1] = .number(text == "0" ? "\(digit)" : text + "\(digit)")
        } else {
            tokens.append(.number("\(digit)"))
        }
    }

    func point() {
        beginEditing(keepingLine: false)
        if case .number(let text) = tokens.last {
            guard !text.contains(".") else { return }
            tokens[tokens.count - 1] = .number(text + ".")
        } else {
            tokens.append(.number("0."))
        }
    }

    func operation(_ op: CalcOperator) {
        // An operator straight after `=` carries the answer on, as a real
        // calculator does, so a second step needs no retyping.
        if evaluated != nil {
            tokens = [.value(answer, label: "Ans")]
            evaluated = nil
        }
        error = nil

        guard let last = tokens.last else {
            if op == .subtract || op == .add {
                tokens.append(.op(op))          // a sign
            } else {
                tokens = [.value(answer, label: "Ans"), .op(op)]
            }
            return
        }

        if last.endsOperand {
            tokens.append(.op(op))
            return
        }

        // After an operator, an open bracket or a function, only a sign fits.
        if case .op(let previous) = last {
            if op == .subtract && previous != .subtract && previous != .add {
                tokens.append(.op(op))          // 5 × −2
                return
            }
            // Replace what was there, including a sign typed after it.
            tokens.removeLast()
            if case .op = tokens.last { tokens.removeLast() }
            if let newLast = tokens.last, newLast.endsOperand {
                tokens.append(.op(op))
            } else if op == .subtract || op == .add {
                tokens.append(.op(op))
            }
            return
        }

        if op == .subtract || op == .add {
            tokens.append(.op(op))              // (−3 or √(−
        }
    }

    func openBracket() {
        beginEditing(keepingLine: false)
        tokens.append(.open)
    }

    func closeBracket() {
        beginEditing(keepingLine: true)
        guard let last = tokens.last, last.endsOperand, openBrackets > 0 else { return }
        tokens.append(.close)
    }

    func function(_ function: CalcFunction) {
        beginEditing(keepingLine: false)
        tokens.append(.function(function))
    }

    func postfix(_ postfix: CalcPostfix) {
        if evaluated != nil {
            tokens = [.value(answer, label: "Ans")]
            evaluated = nil
        }
        error = nil
        if tokens.isEmpty {
            tokens = [.value(answer, label: "Ans")]
        }
        guard let last = tokens.last, last.endsOperand else { return }
        tokens.append(.postfix(postfix))
    }

    func recallAnswer() {
        beginEditing(keepingLine: false)
        tokens.append(.value(answer, label: "Ans"))
    }

    func recallMemory() {
        beginEditing(keepingLine: false)
        tokens.append(.value(memory, label: "M"))
    }

    /// Puts a history result back on the line.
    func recall(_ entry: Entry) {
        beginEditing(keepingLine: false)
        tokens.append(.value(entry.result, label: ""))
    }

    /// M+ and M− add the current value without changing the display.
    /// Returns false when there is nothing to add, so the key can say so.
    @discardableResult
    func addToMemory(subtracting: Bool) -> Bool {
        guard let value = currentValue else { return false }
        memory = subtracting ? memory - value : memory + value
        return true
    }

    func clearMemory() { memory = 0 }

    func backspace() {
        if error != nil { error = nil; return }
        // After `=`, backspace goes back to editing the same line.
        if evaluated != nil { evaluated = nil; return }
        guard let last = tokens.last else { return }
        if case .number(let text) = last, text.count > 1 {
            tokens[tokens.count - 1] = .number(String(text.dropLast()))
        } else {
            tokens.removeLast()
        }
    }

    func clear() {
        tokens = []
        evaluated = nil
        error = nil
    }

    /// Returns false on an error, so the key can say so.
    @discardableResult
    func equals() -> Bool {
        guard evaluated == nil else { return true }
        guard !tokens.isEmpty else { return true }
        switch CalculatorEngine.evaluate(tokens) {
        case .success(let value):
            answer = value
            evaluated = value
            error = nil
            history.insert(Entry(expression: expressionText, result: value), at: 0)
            if history.count > Self.historyLimit { history.removeLast() }
            return true
        case .failure(let failure):
            error = failure
            return false
        }
    }

    // MARK: Helpers

    private var openBrackets: Int {
        tokens.reduce(0) { count, token in
            switch token {
            case .open, .function: return count + 1
            case .close:           return count - 1
            default:               return count
            }
        }
    }

    private var currentValue: Decimal? {
        if let evaluated { return evaluated }
        if case .success(let value) = CalculatorEngine.evaluate(tokens) { return value }
        return nil
    }

    /// A number or bracket typed after `=` starts a new line; a closing
    /// bracket continues the old one. Either way an error is dismissed.
    private func beginEditing(keepingLine: Bool) {
        error = nil
        guard evaluated != nil else { return }
        evaluated = nil
        if !keepingLine { tokens = [] }
    }
}

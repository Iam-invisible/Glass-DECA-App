//
//  CalculatorEngine.swift
//  LCVI DECA Study App
//
//  The scientific calculator's arithmetic: a line of tokens, read with the
//  usual order of operations. DECA Ontario allows a scientific calculator on
//  cluster exams, so this behaves like the school model a student brings:
//  expression entry, brackets, powers and roots, and % as "divide by 100"
//  (200 × 15% = 30, 100 + 10% = 100.1), which is the TI-30 family's rule.
//
//  `Decimal`, not `Double`, wherever the answer can be exact. Most of the
//  bank's calculations are about money, and 0.1 + 0.2 has to show 0.3.
//

import Foundation

enum CalcOperator: Equatable {
    case add, subtract, multiply, divide, power

    var symbol: String {
        switch self {
        case .add:      return "+"
        case .subtract: return "−"
        case .multiply: return "×"
        case .divide:   return "÷"
        case .power:    return "^"
        }
    }

    var spoken: String {
        switch self {
        case .add:      return "plus"
        case .subtract: return "minus"
        case .multiply: return "times"
        case .divide:   return "divided by"
        case .power:    return "to the power of"
        }
    }
}

/// A prefix function. Each one opens its own bracket, as on the real device.
enum CalcFunction: Equatable {
    case sqrt, log, ln, exp, pow10

    var symbol: String {
        switch self {
        case .sqrt:  return "√("
        case .log:   return "log("
        case .ln:    return "ln("
        case .exp:   return "e^("
        case .pow10: return "10^("
        }
    }

    var spoken: String {
        switch self {
        case .sqrt:  return "square root of"
        case .log:   return "log of"
        case .ln:    return "natural log of"
        case .exp:   return "e to the power of"
        case .pow10: return "10 to the power of"
        }
    }
}

enum CalcPostfix: Equatable {
    case square, reciprocal, percent

    var symbol: String {
        switch self {
        case .square:     return "²"
        case .reciprocal: return "⁻¹"
        case .percent:    return "%"
        }
    }

    var spoken: String {
        switch self {
        case .square:     return "squared"
        case .reciprocal: return "inverse"
        case .percent:    return "percent"
        }
    }
}

enum CalcToken: Equatable {
    /// Digits as typed, including a trailing point ("12.").
    case number(String)
    /// A stored value shown by name: the last answer or memory.
    case value(Decimal, label: String)
    case op(CalcOperator)
    case open
    case close
    case function(CalcFunction)
    case postfix(CalcPostfix)

    /// True when the token can end an operand, so what follows it may be an
    /// operator, a postfix or a closing bracket.
    var endsOperand: Bool {
        switch self {
        case .number, .value, .close, .postfix: return true
        default: return false
        }
    }

    /// True when the token can start an operand.
    var startsOperand: Bool {
        switch self {
        case .number, .value, .open, .function: return true
        default: return false
        }
    }
}

enum CalcError: Error, Equatable {
    case syntax, divideByZero, domain, overflow

    var message: String {
        switch self {
        case .syntax:       return "Syntax error"
        case .divideByZero: return "Can't divide by zero"
        case .domain:       return "No real answer"
        case .overflow:     return "Number too large"
        }
    }
}

enum CalculatorEngine {

    /// The largest number of digits a typed number may carry.
    static let maxDigits = 15

    // MARK: Evaluation

    static func evaluate(_ tokens: [CalcToken]) -> Result<Decimal, CalcError> {
        guard !tokens.isEmpty else { return .failure(.syntax) }
        var parser = Parser(tokens: withImplicitMultiplication(tokens))
        do {
            let value = try parser.expression()
            // Anything left over (a stray closing bracket) is a mistake.
            guard parser.atEnd else { throw CalcError.syntax }
            return .success(try checked(value))
        } catch let error as CalcError {
            return .failure(error)
        } catch {
            return .failure(.syntax)
        }
    }

    /// `2(3)`, `2√(9)` and `Ans 5` mean multiplication, as on the device.
    static func withImplicitMultiplication(_ tokens: [CalcToken]) -> [CalcToken] {
        var out: [CalcToken] = []
        for token in tokens {
            if let last = out.last, last.endsOperand, token.startsOperand {
                out.append(.op(.multiply))
            }
            out.append(token)
        }
        return out
    }

    private struct Parser {
        let tokens: [CalcToken]
        var position = 0

        var atEnd: Bool { position >= tokens.count }
        var peek: CalcToken? { atEnd ? nil : tokens[position] }

        mutating func advance() { position += 1 }

        // expression := term (('+' | '−') term)*
        mutating func expression() throws -> Decimal {
            var value = try term()
            while case .op(let op) = peek, op == .add || op == .subtract {
                advance()
                let rhs = try term()
                value = try checked(op == .add ? value + rhs : value - rhs)
            }
            return value
        }

        // term := unary (('×' | '÷') unary)*
        mutating func term() throws -> Decimal {
            var value = try unary()
            while case .op(let op) = peek, op == .multiply || op == .divide {
                advance()
                let rhs = try unary()
                if op == .multiply {
                    value = try checked(value * rhs)
                } else {
                    guard rhs != 0 else { throw CalcError.divideByZero }
                    value = try checked(value / rhs)
                }
            }
            return value
        }

        // unary := ('−' | '+') unary | power
        // Below the power, so −2^2 is −4, as every scientific calculator reads it.
        mutating func unary() throws -> Decimal {
            if case .op(let op) = peek, op == .subtract || op == .add {
                advance()
                let value = try unary()
                return op == .subtract ? -value : value
            }
            return try power()
        }

        // power := postfixed ('^' unary)?   — right-associative: 2^3^2 is 2^9.
        mutating func power() throws -> Decimal {
            let base = try postfixed()
            if case .op(.power) = peek {
                advance()
                let exponent = try unary()
                return try CalculatorEngine.power(base, exponent)
            }
            return base
        }

        // postfixed := primary postfix*
        mutating func postfixed() throws -> Decimal {
            var value = try primary()
            while case .postfix(let postfix) = peek {
                advance()
                switch postfix {
                case .square:
                    value = try checked(value * value)
                case .reciprocal:
                    guard value != 0 else { throw CalcError.divideByZero }
                    value = try checked(1 / value)
                case .percent:
                    value = value / 100
                }
            }
            return value
        }

        // primary := number | value | '(' expression ')'? | function expression ')'?
        // A missing closing bracket at the very end is supplied, as on the device.
        mutating func primary() throws -> Decimal {
            guard let token = peek else { throw CalcError.syntax }
            advance()
            switch token {
            case .number(let text):
                guard let value = Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))
                else { throw CalcError.syntax }
                return value
            case .value(let value, _):
                return value
            case .open:
                let value = try expression()
                try closeBracket()
                return value
            case .function(let function):
                let argument = try expression()
                try closeBracket()
                return try CalculatorEngine.apply(function, to: argument)
            default:
                throw CalcError.syntax
            }
        }

        mutating func closeBracket() throws {
            if case .close = peek {
                advance()
            } else if !atEnd {
                throw CalcError.syntax
            }
        }
    }

    // MARK: Functions

    static func power(_ base: Decimal, _ exponent: Decimal) throws -> Decimal {
        // Whole-number exponents stay exact: 1.05^10 is a money question.
        if exponent == exponent.rounded(), abs(exponent) <= 1_000 {
            let n = NSDecimalNumber(decimal: exponent).intValue
            if n >= 0 { return try checked(pow(base, n)) }
            guard base != 0 else { throw CalcError.divideByZero }
            return try checked(1 / pow(base, -n))
        }
        guard base >= 0 else { throw CalcError.domain }
        return try fromDouble(Foundation.pow(base.double, exponent.double))
    }

    static func apply(_ function: CalcFunction, to x: Decimal) throws -> Decimal {
        switch function {
        case .sqrt:
            guard x >= 0 else { throw CalcError.domain }
            return try fromDouble(x.double.squareRoot())
        case .log:
            guard x > 0 else { throw CalcError.domain }
            return try fromDouble(log10(x.double))
        case .ln:
            guard x > 0 else { throw CalcError.domain }
            return try fromDouble(Foundation.log(x.double))
        case .exp:
            return try fromDouble(Foundation.exp(x.double))
        case .pow10:
            return try power(10, x)
        }
    }

    /// Through a 15-significant-digit string, which is all a `Double` holds,
    /// so `Decimal` does not inherit the binary tail (√2.25 is 1.5, not
    /// 1.50000000000000004).
    static func fromDouble(_ value: Double) throws -> Decimal {
        guard value.isFinite else { throw CalcError.overflow }
        guard let decimal = Decimal(string: String(format: "%.15g", value),
                                    locale: Locale(identifier: "en_US_POSIX"))
        else { throw CalcError.overflow }
        return decimal
    }

    static func checked(_ value: Decimal) throws -> Decimal {
        guard !value.isNaN else { throw CalcError.overflow }
        return value
    }

    // MARK: Display

    private static let displayLocale = Locale(identifier: "en_CA")

    /// A result as the display shows it: grouped, at most 12 significant
    /// digits, and in E notation outside the range a screen can hold.
    static func format(_ value: Decimal) -> String {
        if value == 0 { return "0" }
        let magnitude = abs(value)
        if magnitude >= 1e12 || magnitude < 1e-9 {
            let text = magnitude.double.formatted(
                .number.notation(.scientific)
                    .precision(.significantDigits(1...10))
                    .locale(Locale(identifier: "en_US_POSIX")))
            return (value < 0 ? "−" : "") + text
        }
        let text = value.formatted(.number.precision(.significantDigits(1...12))
                                    .locale(displayLocale))
        return text.replacingOccurrences(of: "-", with: "−")
    }

    /// Typed digits, grouped the way results are, so "1500" reads as the
    /// "1,500" it becomes. The fraction is left exactly as typed.
    static func groupTyped(_ text: String) -> String {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        let whole = String(parts.first ?? "")
        var grouped = ""
        for (offset, character) in whole.reversed().enumerated() {
            if offset > 0 && offset % 3 == 0 { grouped.append(",") }
            grouped.append(character)
        }
        grouped = String(grouped.reversed())
        if parts.count > 1 { grouped += "." + parts[1] }
        return grouped
    }

    /// The line as the student typed it.
    static func display(_ tokens: [CalcToken]) -> String {
        var text = ""
        for (index, token) in tokens.enumerated() {
            switch token {
            case .number(let digits):
                text += groupTyped(digits)
            case .value(let value, let label):
                text += label.isEmpty ? format(value) : label
            case .op(let op):
                if op == .power {
                    text += "^"
                } else if isUnary(at: index, in: tokens) {
                    text += op.symbol
                } else {
                    text += " \(op.symbol) "
                }
            case .open:
                text += "("
            case .close:
                text += ")"
            case .function(let function):
                text += function.symbol
            case .postfix(let postfix):
                text += postfix.symbol
            }
        }
        // A binary operator at the end of the line would leave its space.
        return text.trimmingCharacters(in: .whitespaces)
    }

    /// The line as VoiceOver reads it.
    static func spoken(_ tokens: [CalcToken]) -> String {
        var words: [String] = []
        for (index, token) in tokens.enumerated() {
            switch token {
            case .number(let digits):
                words.append(digits)
            case .value(let value, let label):
                words.append(label == "Ans" ? "answer" : label == "M" ? "memory" : format(value))
            case .op(let op):
                words.append(isUnary(at: index, in: tokens)
                             ? (op == .subtract ? "negative" : "positive")
                             : op.spoken)
            case .open:
                words.append("open bracket")
            case .close:
                words.append("close bracket")
            case .function(let function):
                words.append(function.spoken)
            case .postfix(let postfix):
                words.append(postfix.spoken)
            }
        }
        return words.joined(separator: " ")
    }

    /// A plus or minus with no operand before it is a sign, not an operation.
    static func isUnary(at index: Int, in tokens: [CalcToken]) -> Bool {
        guard case .op(let op) = tokens[index], op == .add || op == .subtract else { return false }
        guard index > 0 else { return true }
        return !tokens[index - 1].endsOperand
    }
}

extension Decimal {
    var double: Double { NSDecimalNumber(decimal: self).doubleValue }

    func rounded(_ mode: NSDecimalNumber.RoundingMode = .plain) -> Decimal {
        var source = self
        var result = Decimal()
        NSDecimalRound(&result, &source, 0, mode)
        return result
    }
}

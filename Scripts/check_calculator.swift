// Compile with the calculator to check its arithmetic and its keys:
//   swiftc "LCVI DECA Study App/Models/CalculatorEngine.swift" \
//          "LCVI DECA Study App/Models/CalculatorModel.swift" \
//          Scripts/check_calculator.swift -o /tmp/calc && /tmp/calc
// Every expected value was worked by hand or with a second calculator.
import Foundation
// Tokenise a test string: digits/., + - * / ^ ( ) s(sqrt) L(log) N(ln) E(exp) T(10^) q(square) r(recip) %
func toks(_ s: String) -> [CalcToken] {
    var out: [CalcToken] = []; var num = ""
    func flush() { if !num.isEmpty { out.append(.number(num)); num = "" } }
    for c in s {
        if c.isNumber || c == "." { num.append(c); continue }
        flush()
        switch c {
        case "+": out.append(.op(.add)); case "-": out.append(.op(.subtract))
        case "*": out.append(.op(.multiply)); case "/": out.append(.op(.divide))
        case "^": out.append(.op(.power)); case "(": out.append(.open); case ")": out.append(.close)
        case "s": out.append(.function(.sqrt)); case "L": out.append(.function(.log))
        case "N": out.append(.function(.ln)); case "E": out.append(.function(.exp)); case "T": out.append(.function(.pow10))
        case "q": out.append(.postfix(.square)); case "r": out.append(.postfix(.reciprocal)); case "%": out.append(.postfix(.percent))
        case " ": break
        default: fatalError("bad \(c)")
        }
    }
    flush(); return out
}

func engineChecks() -> Int {
    var fails = 0
    func check(_ s: String, _ expect: String) {
        let r = CalculatorEngine.evaluate(toks(s))
        let got: String
        switch r { case .success(let v): got = CalculatorEngine.format(v); case .failure(let e): got = e.message }
        if got != expect { fails += 1; print("FAIL \(s) -> \(got), expected \(expect)") }
    }
    check("0.1+0.2", "0.3")
    check("1500*(1+0.04)^3", "1,687.296")
    check("1000*1.05^10", "1,628.89462678")
    check("2+3*4", "14")
    check("(2+3)*4", "20")
    check("2(3+4)", "14")
    check("-2^2", "−4")
    check("2^-2", "0.25")
    check("2^3^2", "512")
    check("200*15%", "30")
    check("100+10%", "100.1")
    check("s2.25", "1.5")
    check("s9)+1", "4")
    check("2s9)", "6")
    check("5q", "25")
    check("4r", "0.25")
    check("1/0", "Can't divide by zero")
    check("0r", "Can't divide by zero")
    check("s-4)", "No real answer")
    check("L1000)", "3")
    check("N0)", "No real answer")
    check("T3)", "1,000")
    check("E1)", "2.71828182846")
    check("1/3*3", "1")
    check("2+", "Syntax error")
    check("(2+3))", "Syntax error")
    check("10^15", "1E15")
    check("123456789*1000", "123,456,789,000")
    check("0.000000001/10", "1E-10")
    check("(-8)^(1/3)", "No real answer")
    check("2^0.5", "1.41421356237")
    check("5*-2", "−10")
    check("60000/(1-0.4)", "100,000")
    check("(45000+15000)/(25-13)", "5,000")
    check("9.99*3", "29.97")
    check("10^400*10^400", "Number too large")
    return fails
}

@MainActor func keyChecks() -> Int {
    var fails = 0
    func press(_ m: CalculatorModel, _ keys: String) {
        for c in keys {
            switch c {
            case "0"..."9": m.digit(Int(String(c))!)
            case ".": m.point()
            case "+": m.operation(.add); case "-": m.operation(.subtract)
            case "*": m.operation(.multiply); case "/": m.operation(.divide); case "^": m.operation(.power)
            case "(": m.openBracket(); case ")": m.closeBracket()
            case "s": m.function(.sqrt); case "q": m.postfix(.square); case "%": m.postfix(.percent)
            case "=": m.equals(); case "<": m.backspace(); case "C": m.clear(); case " ": break
            case "A": m.recallAnswer(); case "M": m.addToMemory(subtracting: false); case "R": m.recallMemory()
            default: fatalError("\(c)")
            }
        }
    }
    func check(_ keys: String, line: String, result: String, _ setup: ((CalculatorModel) -> Void)? = nil) {
        let m = CalculatorModel(); setup?(m); press(m, keys)
        if m.expressionText != line || m.resultText != result {
            fails += 1; print("FAIL \(keys): [\(m.expressionText)] [\(m.resultText)] expected [\(line)] [\(result)]")
        }
    }
    check("1500*(1+.04)^3=", line: "1,500 × (1 + 0.04)^3", result: "1,687.296")
    check("1500*(1+.04)^3", line: "1,500 × (1 + 0.04)^3", result: "1,687.296")   // live preview
    check("12", line: "12", result: "")
    check("", line: "", result: "0")
    check("5*-2=", line: "5 × −2", result: "−10")
    check("5+*3=", line: "5 × 3", result: "15")
    check("5*-+3=", line: "5 + 3", result: "8")
    check("10=*2=", line: "Ans × 2", result: "20")
    check("10=7", line: "7", result: "")
    check("10+5=<", line: "10 + 5", result: "15")
    check("10+5=<<", line: "10 +", result: "")
    check("1/0=", line: "1 ÷ 0", result: "Can't divide by zero")
    check("1/0=<", line: "1 ÷ 0", result: "")
    check("..5", line: "0.5", result: "")
    check("007", line: "7", result: "")
    check("s9)q=", line: "√(9)²", result: "9")
    check("200*15%=", line: "200 × 15%", result: "30")
    check("3=q=", line: "Ans²", result: "9")
    check(")", line: "", result: "0")
    check("(2+3", line: "(2 + 3", result: "5")
    check("2(3)=", line: "2(3)", result: "6")
    check("50M C R*2=", line: "M × 2", result: "100")
    check("4=C A+1=", line: "Ans + 1", result: "5")
    check("2^", line: "2^", result: "")
    check("1234567", line: "1,234,567", result: "")
    return fails
}

@main
struct CheckCalculator {
    static func main() {
        let failures = engineChecks() + MainActor.assumeIsolated { keyChecks() }
        if failures > 0 {
            print("\(failures) calculator checks failed")
            exit(1)
        }
        print("Calculator checks passed")
    }
}

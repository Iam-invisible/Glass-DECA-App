//
//  Formula.swift
//  LCVI DECA Study App
//
//  The formulas from the concept pages, and the drill built from them. Nothing
//  is authored here but the wording of a few prompts: a formula has one home,
//  its concept page.
//

import Foundation

struct Formula: Identifiable, Hashable {
    let concept: Concept
    /// What it works out, as a prompt can ask for it.
    let name: String
    /// How, without the name.
    let working: String

    var id: String { concept.id }
    var area: ConceptArea { concept.area }

    init?(_ concept: Concept) {
        guard let formula = concept.formula else { return nil }
        // Two pages carry a second formula or a second way to say it. The
        // sheet shows the whole line; the drill asks about the first.
        let first = formula.components(separatedBy: "; ")[0]
        let separators = [" = ", " ≈ "]
        guard let separator = separators.first(where: first.contains) else { return nil }
        let sides = first.components(separatedBy: separator)
        guard sides.count >= 2 else { return nil }
        self.concept = concept
        name = Self.names[concept.id] ?? sides[0]
        working = sides[1]
    }

    static let all: [Formula] = ConceptLibrary.all.compactMap { Formula($0) }

    /// Prompts for formulas whose own left side is too short to stand alone.
    static let names: [String: String] = [
        "amortization": "Interest in one loan payment",
        "balance-sheet": "Total assets",
        "bond": "Annual interest on a bond",
        "budget": "Budget surplus or deficit",
        "budget-variance": "Budget variance",
        "cac": "Customer acquisition cost",
        "adr": "Average daily rate",
        "customer-lifetime-value": "Customer lifetime value",
        "deductible": "What the insurer pays",
        "exchange-rate": "Foreign amount in your home currency",
        "gic": "Value of a GIC at maturity",
        "line-of-credit": "Interest on a line of credit",
        "npv": "Net present value",
        "roi": "Return on investment",
        "rrsp": "Tax saved by an RRSP contribution",
        "stock": "Value of your shares"
    ]

    /// Formulas that say the same thing in other words. One is never offered
    /// as a wrong answer to another, because it would be right.
    static let equivalents: [Set<String>] = [
        ["compound-interest", "time-value", "gic"],
        ["interest-rate", "line-of-credit", "amortization"],
        ["gross-margin", "markup"],
        ["balance-sheet", "equity"],
        ["burn-rate", "cash-flow"],
        ["net-income", "budget", "payroll-deductions"]
    ]

    func isEquivalent(to other: Formula) -> Bool {
        id == other.id || name == other.name || working == other.working
            || Self.equivalents.contains { $0.contains(id) && $0.contains(other.id) }
    }
}

/// One question of the drill.
struct FormulaRound: Identifiable {
    let formula: Formula
    /// The working for a name, or the name for a working.
    let asksForWorking: Bool
    let choices: [Formula]

    var id: String { formula.id }
    var correctIndex: Int { choices.firstIndex(of: formula) ?? 0 }
    var question: String { asksForWorking ? "How do you work it out?" : "What does this work out?" }
    var prompt: String { asksForWorking ? formula.name : formula.working }
    func text(_ choice: Formula) -> String { asksForWorking ? choice.working : choice.name }

    /// Ten rounds from `areas`, the ones missed last time first.
    static func set(from areas: Set<ConceptArea>, missed: Set<String>, count: Int = 10) -> [FormulaRound] {
        var rng = SystemRandomNumberGenerator()
        return set(from: areas, missed: missed, count: count, using: &rng)
    }

    static func set<R: RandomNumberGenerator>(from areas: Set<ConceptArea>, missed: Set<String>,
                                              count: Int, using rng: inout R) -> [FormulaRound] {
        let pool = Formula.all.filter { areas.contains($0.area) }.shuffled(using: &rng)
        var chosen: [Formula] = []
        for formula in pool.filter({ missed.contains($0.id) }) + pool.filter({ !missed.contains($0.id) })
        where chosen.count < count {
            // Two that say the same thing would ask one question twice.
            guard !chosen.contains(where: { $0.isEquivalent(to: formula) }) else { continue }
            chosen.append(formula)
        }
        return chosen.shuffled(using: &rng).map { formula in
            let asksForWorking = Bool.random(using: &rng)
            let choices = ([formula] + wrong(for: formula, using: &rng)).shuffled(using: &rng)
            return FormulaRound(formula: formula, asksForWorking: asksForWorking, choices: choices)
        }
    }

    /// Three from the same area, the closest in wording first, so the choices
    /// have to be told apart by reading them. A small area is topped up from
    /// the rest.
    private static func wrong<R: RandomNumberGenerator>(for formula: Formula, using rng: inout R) -> [Formula] {
        func words(_ text: String) -> Set<String> {
            Set(text.lowercased().split { !$0.isLetter }.map(String.init).filter { $0.count > 3 })
        }
        let own = words(formula.working)
        let ranked = Formula.all
            .map { other -> (formula: Formula, score: Double) in
                let close = Double(own.intersection(words(other.working)).count)
                return (other, (other.area == formula.area ? 10 : 0) + close + Double.random(in: 0..<2, using: &rng))
            }
            .sorted { $0.score > $1.score }
        var picked: [Formula] = []
        for candidate in ranked.map(\.formula) where picked.count < 3 {
            guard !candidate.isEquivalent(to: formula),
                  !picked.contains(where: { $0.isEquivalent(to: candidate) }) else { continue }
            picked.append(candidate)
        }
        return picked
    }
}

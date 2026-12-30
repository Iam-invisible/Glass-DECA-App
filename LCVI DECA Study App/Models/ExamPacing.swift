//
//  ExamPacing.swift
//  LCVI DECA Study App
//
//  Where the time went on one exam. The real paper allows 42 seconds a
//  question.
//

import Foundation

struct ExamPacing {
    struct Block: Identifiable {
        /// Question numbers, from 1.
        let first: Int
        let last: Int
        let average: Double
        var id: Int { first }
    }

    let blocks: [Block]
    /// Seconds a question for an even pace. Nil when the exam had no clock.
    let even: Double?
    let average: Double
    /// What to take from it, most useful first. Two at most.
    let notes: [String]

    /// Nil when there is too little to read a pace from.
    init?(seconds: [Int], answered: [Bool], timeLimit: Double?) {
        guard seconds.count >= 10, seconds.count == answered.count else { return nil }
        let count = seconds.count
        let total = Double(seconds.reduce(0, +))
        guard total >= Double(count) * 2 else { return nil }

        let size = max(5, count / 10)
        blocks = stride(from: 0, to: count, by: size).map { start in
            let end = min(count, start + size)
            let sum = seconds[start..<end].reduce(0, +)
            return Block(first: start + 1, last: end, average: Double(sum) / Double(end - start))
        }
        average = total / Double(count)
        even = timeLimit.map { $0 / Double(count) }

        let target = even ?? average
        var found: [String] = []

        // The end of the paper: left blank, or hurried.
        let tail = count / 5
        let trailingBlanks = answered.reversed().prefix { !$0 }.count
        let tailAverage = Double(seconds.suffix(tail).reduce(0, +)) / Double(tail)
        let headAverage = Double(seconds.dropLast(tail).reduce(0, +)) / Double(count - tail)
        let ranOut = timeLimit.map { total >= $0 - 5 } ?? false
        if ranOut, trailingBlanks > 0 {
            found.append("Time ran out with the last \(trailingBlanks == 1 ? "question" : "\(trailingBlanks) questions") blank.")
        } else if trailingBlanks < tail, tailAverage < headAverage * 0.55, tailAverage < target * 0.75 {
            found.append("You rushed the last \(tail), at about \(Self.spoken(tailAverage)) each.")
        }

        // One question that took far longer than its share.
        if let slowest = seconds.enumerated().max(by: { $0.element < $1.element }),
           Double(slowest.element) >= max(75, target * 2.2) {
            found.append("You spent \(Self.spoken(Double(slowest.element))) on question \(slowest.offset + 1). On the day, flag one like that and come back to it.")
        }

        if found.isEmpty, let timeLimit, timeLimit - total >= max(300, timeLimit * 0.2), trailingBlanks == 0 {
            found.append("You finished with \(Self.spoken(timeLimit - total)) left. That is enough to go back over the ones you weren't sure of.")
        }
        if found.isEmpty { found.append("Your pace was steady from start to finish.") }
        notes = Array(found.prefix(2))
    }

    static func spoken(_ seconds: Double) -> String {
        let whole = Int(seconds.rounded())
        if whole < 60 { return "\(whole) second\(whole == 1 ? "" : "s")" }
        let minutes = Double(whole) / 60
        // To the half minute under ten, which is as fine as anyone recalls.
        let halves = (minutes * 2).rounded() / 2
        if halves < 10, halves != halves.rounded() { return "\(Int(halves))½ minutes" }
        let rounded = Int((halves < 10 ? halves : minutes).rounded())
        return "\(rounded) minute\(rounded == 1 ? "" : "s")"
    }
}

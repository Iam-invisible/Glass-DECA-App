//
//  SpeechReport.swift
//  LCVI DECA Study App
//
//  What a recording says about how a student spoke: their pace, the words they
//  leaned on and the indicators they mentioned. All counting, no judgement:
//  whether it was any good is for the student and their advisor.
//
//  `Scripts/check_speech.swift` checks it.
//

import Foundation

struct SpeechReport: Codable, Equatable {
    /// What the phone heard.
    let text: String
    let seconds: Double

    /// Too short to say anything about pace.
    static let shortest: Double = 20
    static let comfortable = 120...160

    private static let leanedOn = ["um", "uh", "like", "basically", "actually", "literally",
                                   "you know", "kind of", "sort of", "i mean"]

    struct Filler: Equatable, Identifiable {
        let phrase: String
        let count: Int
        var id: String { phrase }
    }

    var words: [String] { Self.words(in: text) }

    /// Pauses included, because a listener sits through those too.
    var wordsPerMinute: Int { seconds > 0 ? Int((Double(words.count) * 60 / seconds).rounded()) : 0 }

    /// Phrases used three times or more, the most used first. Fewer than that
    /// is how anyone talks, and "like" is often the right word.
    var fillers: [Filler] {
        let words = words
        return Self.leanedOn
            .map { Filler(phrase: $0, count: Self.count(of: Self.words(in: $0), in: words)) }
            .filter { $0.count >= 3 }
            .sorted { ($0.count, $1.phrase) > ($1.count, $0.phrase) }
    }

    /// The cues that were said, in the order given. The last word of a cue
    /// matches the start of a spoken one, so "segment" finds "segmentation".
    func heard(_ cues: [String]) -> [String] {
        let words = words
        return cues.filter { cue in
            let parts = Self.words(in: cue)
            guard let last = parts.last, words.count >= parts.count else { return false }
            return (0...(words.count - parts.count)).contains { start in
                words[start..<(start + parts.count - 1)].elementsEqual(parts.dropLast())
                    && Self.matches(words[start + parts.count - 1], cue: last)
            }
        }
    }

    /// Short words match whole, or "will" would find "willing".
    private static func matches(_ word: String, cue: String) -> Bool {
        cue.count < 5 ? word == cue || word == cue + "s" : word.hasPrefix(cue)
    }

    private static func count(of phrase: [String], in words: [String]) -> Int {
        guard words.count >= phrase.count else { return 0 }
        return (0...(words.count - phrase.count)).filter { words[$0..<($0 + phrase.count)].elementsEqual(phrase) }.count
    }

    static func words(in text: String) -> [String] {
        text.lowercased()
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: "'", with: "")
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
    }
}

/// Joins what the phone hears into one text. On-device recognition can start
/// over after a pause, handing back only the words since it, so the last
/// result on its own may be the last sentence of a five-minute talk.
struct TranscriptAssembler {
    private var kept: [String] = []
    private var current = ""
    /// The phone has marked the end of a stretch of speech.
    private var ended = false

    var text: String { (kept + [current]).filter { !$0.isEmpty }.joined(separator: " ") }

    mutating func add(_ next: String, endsStretch: Bool = false) {
        let next = next.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !next.isEmpty else { return }
        if !kept.isEmpty, continues(next, text) {
            // The whole talk so far, not the latest stretch.
            kept = []
        } else if !current.isEmpty, startsOver(next) {
            kept.append(current)
        }
        current = next
        ended = endsStretch
    }

    private func startsOver(_ next: String) -> Bool {
        let old = SpeechReport.words(in: current), new = SpeechReport.words(in: next)
        // The phone revises the last few words as it goes. It does not take
        // back half of them.
        if old.count >= 3 && new.count * 2 < old.count { return true }
        // Nor does it change every one of them.
        if old.count >= 3 && Set(old).isDisjoint(with: new) { return true }
        return ended && !Self.sameOpening(old, new)
    }

    /// `next` opens like `whole` and is about as long, so it replaces it.
    private func continues(_ next: String, _ whole: String) -> Bool {
        let old = SpeechReport.words(in: whole), new = SpeechReport.words(in: next)
        return new.count * 10 >= old.count * 8 && Self.sameOpening(old, new)
    }

    /// Two of the first three words in common.
    private static func sameOpening(_ a: [String], _ b: [String]) -> Bool {
        let pairs = zip(a.prefix(3), b.prefix(3))
        return pairs.filter { $0 == $1 }.count >= min(2, a.count, b.count)
    }
}

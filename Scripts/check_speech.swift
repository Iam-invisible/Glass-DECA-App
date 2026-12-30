// Checks Models/SpeechReport.swift.
//
//   swiftc "LCVI DECA Study App/Models/SpeechReport.swift" Scripts/check_speech.swift -o /tmp/speech && /tmp/speech

import Foundation

@main
struct CheckSpeech {
    static func main() {
        var failures = 0
        var checks = 0
        func expect<T: Equatable>(_ got: T, _ wanted: T, _ name: String) {
            checks += 1
            if got != wanted { failures += 1; print("FAIL \(name): got \(got), wanted \(wanted)") }
        }
        func report(_ text: String, _ seconds: Double = 60) -> SpeechReport { SpeechReport(text: text, seconds: seconds) }

        // Pace and words.
        expect(report(String(repeating: "word ", count: 140)).wordsPerMinute, 140, "pace")
        expect(report(String(repeating: "word ", count: 140), 120).wordsPerMinute, 70, "slow pace")
        expect(report("").wordsPerMinute, 0, "silence")
        expect(report("Don’t we've it's").words, ["dont", "weve", "its"], "apostrophes")

        // Leaned-on words: whole phrases, three or more.
        let filled = report("Um, so like we would, you know, like cut costs. Like, um, you know. Um. Likely. You know.")
        expect(filled.fillers.map(\.phrase), ["um", "like", "you know"].sorted { a, b in a < b }.sorted { _, _ in false }, "fillers")
        expect(filled.fillers.map(\.count), [3, 3, 3], "filler counts")
        expect(report("I like it and you like it").fillers.isEmpty, true, "two is not leaning")

        // Cues.
        let talk = report("We would use market segmentation, then set a break-even point. Willing buyers pay on time.")
        expect(talk.heard(["segment", "break even", "target market"]), ["segment", "break even"], "cues")
        expect(talk.heard(["will"]), [], "a short cue is a whole word")
        expect(talk.heard(["on time", "time value"]), ["on time"], "phrases")
        expect(report("a").heard(["break even"]), [], "shorter than the cue")
        expect(report("").heard(["risk"]), [], "nothing said")
        expect(report("two loans and a loan").heard(["loan"]), ["loan"], "plurals")

        // Joining. Each list is what the phone reports, in order.
        func joined(_ parts: [(String, Bool)]) -> String {
            var assembler = TranscriptAssembler()
            for part in parts { assembler.add(part.0, endsStretch: part.1) }
            return assembler.text
        }
        expect(joined([("our", false), ("our plan", false), ("our plan is simple", false)]), "our plan is simple", "growing")
        expect(joined([("our plan", false), ("are plan is", false), ("our plan is simple", false)]), "our plan is simple", "revised")
        expect(joined([("our plan is simple", false), ("first", false), ("first we cut costs", false)]),
               "our plan is simple first we cut costs", "starts over")
        expect(joined([("our plan is simple", true), ("then we hire two people", false)]),
               "our plan is simple then we hire two people", "starts over after a marked end")
        expect(joined([("our plan is simple", true), ("our plan is simple and cheap", false)]),
               "our plan is simple and cheap", "carries on after a marked end")
        expect(joined([("our plan is simple", false), ("first we cut costs", true), ("then", false), ("then we hire", false),
                       ("Our plan is simple. First, we cut costs. Then we hire.", false)]),
               "Our plan is simple. First, we cut costs. Then we hire.", "the whole talk at the end")
        expect(joined([("our plan is simple", false), ("", false)]), "our plan is simple", "an empty last result")
        expect(joined([("a b c d e f", false), ("g", false), ("g h i", true), ("j", false), ("j k l m", true)]),
               "a b c d e f g h i j k l m", "three stretches")

        print("\(checks) checks, \(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}

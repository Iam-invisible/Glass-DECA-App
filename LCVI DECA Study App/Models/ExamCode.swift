//
//  ExamCode.swift
//  LCVI DECA Study App
//
//  Eight characters that name one cluster exam, so two students can sit the
//  same paper. Everything needed to build it is in the code: nothing is sent
//  or looked up.
//

import Foundation

/// The settings behind a code.
struct ExamCode: Equatable {
    /// The lengths a code can ask for. Each gets the real exam's pace.
    static let lengths = [25, 50, 100]
    static let tracks: [StudyTrack] = StudyTrack.allTracks + [.undecided]

    let track: StudyTrack
    let questionCount: Int
    /// Picks the questions, their order and the order of their choices.
    let seed: UInt16
    /// The bank the paper was drawn from.
    let bankVersion: Int

    /// 100 questions in 70 minutes, scaled.
    var timeLimitMinutes: Int { Int((Double(questionCount) * 0.7).rounded(.up)) }

    init(track: StudyTrack, questionCount: Int, seed: UInt16 = .random(in: .min ... .max),
         bankVersion: Int = QuestionBankService.seedVersion) {
        self.track = track
        self.questionCount = questionCount
        self.seed = seed
        self.bankVersion = bankVersion & 31
    }

    enum Problem: Error, Equatable {
        case unreadable
        case otherVersion
    }

    // MARK: Text

    /// No I, L, O or U, so nothing reads as a 1, a 0 or a word.
    private static let alphabet = Array("0123456789ABCDEFGHJKMNPQRSTVWXYZ")

    /// `paper` is a digest of the questions the code produced on this phone.
    /// The other phone compares its own, because a built-in question that was
    /// edited or deleted there would otherwise change the paper unnoticed.
    func text(paper: UInt8) -> String {
        let trackIndex = UInt64(Self.tracks.firstIndex(of: track) ?? 0)
        let lengthIndex = UInt64(Self.lengths.firstIndex(of: questionCount) ?? 0)
        // 16 seed, 5 version, 4 track, 2 length, 8 paper.
        var body = UInt64(seed)
        body = body << 5 | UInt64(bankVersion)
        body = body << 4 | trackIndex
        body = body << 2 | lengthIndex
        body = body << 8 | UInt64(paper)
        let bits = body << 5 | Self.check(body)
        let characters = (0..<8).map { Self.alphabet[Int(bits >> UInt64(35 - $0 * 5) & 31)] }
        return String(characters[0..<4]) + "-" + String(characters[4..<8])
    }

    static func read(_ text: String,
                     bankVersion: Int = QuestionBankService.seedVersion) -> Result<(code: ExamCode, paper: UInt8), Problem> {
        var bits: UInt64 = 0
        var count = 0
        for character in text.uppercased() where character != "-" && !character.isWhitespace {
            let typed: Character
            switch character {
            case "O":      typed = "0"
            case "I", "L": typed = "1"
            default:       typed = character
            }
            guard let value = alphabet.firstIndex(of: typed) else { return .failure(.unreadable) }
            count += 1
            guard count <= 8 else { return .failure(.unreadable) }
            bits = bits << 5 | UInt64(value)
        }
        let body = bits >> 5
        let trackIndex = Int(body >> 10 & 15)
        let lengthIndex = Int(body >> 8 & 3)
        guard count == 8, bits & 31 == check(body),
              tracks.indices.contains(trackIndex), lengths.indices.contains(lengthIndex)
        else { return .failure(.unreadable) }
        let version = Int(body >> 14 & 31)
        guard version == bankVersion & 31 else { return .failure(.otherVersion) }
        let code = ExamCode(track: tracks[trackIndex], questionCount: lengths[lengthIndex],
                            seed: UInt16(body >> 19 & 0xFFFF), bankVersion: version)
        return .success((code, UInt8(body & 0xFF)))
    }

    /// Catches a mistyped character before it can name a different exam.
    private static func check(_ body: UInt64) -> UInt64 {
        var rng = SplitMix64(seed: body)
        return rng.next() & 31
    }

    // MARK: Order

    /// Where a question falls in this paper's draw. It depends on the question
    /// and the seed alone, so a question missing from one phone changes the
    /// paper only if it would have been on it.
    func rank(of id: UUID, round: UInt64) -> UInt64 {
        var rng = SplitMix64(seed: id.stableSeed ^ (UInt64(seed) << 32) ^ round)
        return rng.next()
    }

    var choiceSalt: UInt64 { UInt64(seed) &* 0x9E37_79B9_7F4A_7C15 }

    /// A digest of the paper: which questions, in which order.
    static func digest(_ questions: [QuestionData]) -> UInt8 {
        var hash: UInt64 = 0xCBF2_9CE4_8422_2325
        for question in questions { hash = (hash ^ question.id.stableSeed) &* 0x0000_0100_0000_01B3 }
        return UInt8(truncatingIfNeeded: hash ^ hash >> 24 ^ hash >> 48)
    }
}

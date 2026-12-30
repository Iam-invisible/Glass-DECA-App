//
//  LocalCoachEngine.swift
//  LCVI DECA Study App
//
//  Inference interface for the optional downloaded model. Implementations load
//  lazily, unload in the background and treat supplied answer keys as fact.
//

import Foundation

/// One part of an answer. A model this small loses a layout it is only told
/// about, and loops when it is left to write at length. So each part is a short
/// question of its own, and the label and the numbering are written for it.
nonisolated struct CoachPart: Sendable {
    /// What the app calls this part, with its colon. Never shown to the model.
    let label: String
    /// The question put to the model. Empty for a part the app has written
    /// itself, whose text is all in `label`. The first part must have one.
    let ask: String
    /// The first words of the reply, written for the model and kept. They point
    /// it at the right kind of answer. More than one makes a numbered list, with
    /// one sentence to an item.
    var openings = [""]
    /// The part ends after this many sentences.
    var sentences = 1

    /// The most one sentence may run to, so a part that never ends is cut.
    static let sentenceTokens = 56

    var mostTokens: Int { Self.sentenceTokens * max(sentences, openings.count) }
}

/// Anything that can turn one of the app's prompts into prose on-device.
protocol LocalCoachEngine: AnyObject {
    /// True when a model is loaded, or could be loaded on demand.
    var isReady: Bool { get }

    /// Loads the model and reads the instructions ahead of a request, so the
    /// first answer does not wait for either. Does nothing if already warm.
    func warm(instructions: String)

    /// Asks about `prompt` one part at a time and returns every part under its
    /// label. Returns nil on any failure, which the caller treats as "no AI".
    /// `onText` is handed everything written so far, several times a second and
    /// off the main thread. Cancelling the task stops the model.
    func respond(instructions: String, prompt: String, parts: [CoachPart],
                 onText: (@Sendable (String) -> Void)?) async -> String?

    /// Called when the app leaves the foreground so the weights can be freed.
    func unload()
}

/// The placeholder engine. Reports not-ready and generates nothing, so the
/// app behaves exactly as it does on a device without Apple Intelligence.
final class StubCoachEngine: LocalCoachEngine {
    var isReady: Bool { false }

    func warm(instructions: String) {}

    func respond(instructions: String, prompt: String, parts: [CoachPart],
                 onText: (@Sendable (String) -> Void)?) async -> String? {
        nil
    }

    func unload() {}
}

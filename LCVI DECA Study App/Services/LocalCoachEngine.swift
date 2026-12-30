//
//  LocalCoachEngine.swift
//  LCVI DECA Study App
//
//  Inference interface for the optional downloaded model. Implementations load
//  lazily, unload in the background and treat supplied answer keys as fact.
//

import Foundation

/// Anything that can turn one of the app's prompts into prose on-device.
protocol LocalCoachEngine: AnyObject {
    /// True when a model is loaded, or could be loaded on demand.
    var isReady: Bool { get }

    /// Loads the model and reads the instructions ahead of a request, so the
    /// first answer does not wait for either. Does nothing if already warm.
    func warm(instructions: String)

    /// Returns nil on any failure, which the caller treats as "no AI".
    /// `onText` is handed everything written so far, several times a second and
    /// off the main thread. Cancelling the task stops the model.
    func respond(instructions: String, prompt: String, maxTokens: Int,
                 onText: (@Sendable (String) -> Void)?) async -> String?

    /// Called when the app leaves the foreground so the weights can be freed.
    func unload()
}

/// The placeholder engine. Reports not-ready and generates nothing, so the
/// app behaves exactly as it does on a device without Apple Intelligence.
final class StubCoachEngine: LocalCoachEngine {
    var isReady: Bool { false }

    func warm(instructions: String) {}

    func respond(instructions: String, prompt: String, maxTokens: Int,
                 onText: (@Sendable (String) -> Void)?) async -> String? {
        nil
    }

    func unload() {}
}

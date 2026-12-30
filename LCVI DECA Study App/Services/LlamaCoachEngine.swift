//
//  LlamaCoachEngine.swift
//  LCVI DECA Study App
//
//  Optional GGUF inference engine. Supports the `LlamaSwift` package product
//  or a direct `llama` XCFramework and returns nil when neither is linked.
//

import Foundation

// `LlamaSwift` is the product mattt/llama.swift vends; `llama` is the module
// name you get from adding llama.cpp's XCFramework directly. Supporting both
// means the choice of route is not baked into the source.
#if canImport(LlamaSwift)
import LlamaSwift
#elseif canImport(llama)
import llama
#endif

// MARK: - Factory

/// Creates the local engine supported by this build.
enum CoachEngineFactory {

    /// True when this build can actually run a GGUF.
    static var canRunLocalModel: Bool {
        #if canImport(LlamaSwift) || canImport(llama)
        return true
        #else
        return false
        #endif
    }

    /// Returns a live engine for the model at `url`, or nil when this build
    /// has no runtime, the file is absent, or the phone is too small to hold
    /// the weights.
    static func makeEngine(modelURL: URL) -> LocalCoachEngine? {
        guard FileManager.default.fileExists(atPath: modelURL.path) else { return nil }
        #if canImport(LlamaSwift) || canImport(llama)
        return LlamaCoachEngine(modelURL: modelURL)
        #else
        return nil
        #endif
    }
}

#if canImport(LlamaSwift) || canImport(llama)

// MARK: - Engine

/// llama.cpp engine. Model pointers stay on `queue`; readiness uses `readyLock`.
/// `nonisolated` prevents default main-actor isolation during inference.
nonisolated final class LlamaCoachEngine: LocalCoachEngine, @unchecked Sendable {

    private let modelURL: URL
    private let queue = DispatchQueue(label: "com.shailpatel.glass.llama", qos: .userInitiated)

    /// Owned by `queue`. `OpaquePointer?` rather than the typed handles so the
    /// property declarations don't need the C types at file scope.
    private var model: OpaquePointer?
    private var context: OpaquePointer?
    private var vocab: OpaquePointer?

    /// The tokens the context has already read, in order. The next prompt
    /// starts from wherever it stops matching these. Owned by `queue`.
    private var held: [llama_token] = []

    /// Read from any thread, so these get their own lock rather than riding on
    /// `queue`; `isReady` is called from SwiftUI during layout.
    private let readyLock = NSLock()
    private var _isLoaded = false
    private var _loadFailed = false
    /// Goes up on every `unload()`. Work that started under an older number
    /// stops, because iOS does not let a backgrounded app use the GPU.
    private var _era = 0

    /// Checks file size once at init. The download already verifies the digest,
    /// while repeating that work during layout would block the UI.
    private let modelFileIsComplete: Bool

    /// Ready when loaded or when a complete file can be loaded on demand.
    /// A failed load remains unavailable until the engine is recreated.
    var isReady: Bool {
        readyLock.lock(); defer { readyLock.unlock() }
        if _isLoaded { return true }
        return modelFileIsComplete && !_loadFailed
    }

    private func setLoaded(_ value: Bool) {
        readyLock.lock(); _isLoaded = value; readyLock.unlock()
    }

    private func setLoadFailed() {
        readyLock.lock(); _loadFailed = true; readyLock.unlock()
    }

    private var era: Int {
        readyLock.lock(); defer { readyLock.unlock() }
        return _era
    }

    init(modelURL: URL) {
        self.modelURL = modelURL
        let size = (try? modelURL.resourceValues(forKeys: [.fileSizeKey]))?.fileSize
        self.modelFileIsComplete = Int64(size ?? 0) == LocalModelCatalog.expectedBytes
    }

    deinit { teardown() }

    // MARK: Lifecycle

    /// Loads lazily. A 1B Q4 model is roughly 1 GB resident once the KV cache
    /// is allocated, so it is never held before it is asked for.
    private func loadIfNeeded() -> Bool {
        if context != nil { return true }

        llama_backend_init()

        var modelParams = llama_model_default_params()
        // Metal is fine for a 1B model and dramatically cheaper thermally
        // than CPU decode. 0 would force CPU.
        modelParams.n_gpu_layers = 99

        guard let loaded = llama_model_load_from_file(modelURL.path, modelParams) else {
            NSLog("LlamaCoachEngine: model failed to load at \(modelURL.lastPathComponent)")
            setLoadFailed()
            return false
        }
        model = loaded
        vocab = llama_model_get_vocab(loaded)

        var contextParams = llama_context_default_params()
        // A long roleplay transcript plus its instructions runs past 1,000
        // tokens, so 2048 is the working size, and every token of context is
        // KV cache the phone has to hold. `n_batch` is the most tokens one
        // `llama_decode` may carry: llama.cpp aborts the process (not an error
        // return) when a batch is larger, so it matches the context. The
        // physical `n_ubatch` stays at its default, which is what sizes the
        // compute buffer, and `read` feeds the prompt in chunks of that size.
        contextParams.n_ctx = 2048
        contextParams.n_batch = 2048
        let cores = ProcessInfo.processInfo.activeProcessorCount
        // Leave a core for the UI; more threads than performance cores costs
        // more in contention than it buys in throughput.
        contextParams.n_threads = Int32(max(2, min(4, cores - 2)))
        contextParams.n_threads_batch = contextParams.n_threads

        guard let ctx = llama_init_from_model(loaded, contextParams) else {
            NSLog("LlamaCoachEngine: context creation failed")
            llama_model_free(loaded)
            model = nil
            vocab = nil
            setLoadFailed()
            return false
        }
        context = ctx
        setLoaded(true)
        return true
    }

    /// Frees the weights. Called when the app backgrounds; holding ~1 GB
    /// across a suspend is the fastest way to be jetsammed on a 4 GB phone.
    func unload() {
        readyLock.lock(); _era += 1; readyLock.unlock()
        queue.async { [weak self] in self?.teardown() }
    }

    private func teardown() {
        // Only clears *loaded*. The model is still on disk and still loadable,
        // so availability must survive a backgrounding.
        setLoaded(false)
        if let context { llama_free(context) }
        if let model { llama_model_free(model) }
        context = nil
        model = nil
        vocab = nil
        held = []
    }

    // MARK: Generation

    /// A request the student has walked away from. The queue is serial, so one
    /// left running holds up the next question's answer until it finishes.
    private final class StopFlag: @unchecked Sendable {
        private let lock = NSLock()
        private var stopped = false
        var isSet: Bool { lock.lock(); defer { lock.unlock() }; return stopped }
        func set() { lock.lock(); stopped = true; lock.unlock() }
    }

    func warm(instructions: String) {
        let started = era
        queue.async { [weak self] in
            guard let self, self.era == started, self.loadIfNeeded(),
                  let context = self.context, let vocab = self.vocab else { return }
            let opening = self.openingTokens(instructions: instructions, vocab: vocab)
            // Already read, by an earlier warm-up or an earlier answer.
            guard !self.held.starts(with: opening) else { return }
            _ = self.read(opening, into: context) { self.era != started }
        }
    }

    func respond(instructions: String, prompt: String, maxTokens: Int,
                 onText: (@Sendable (String) -> Void)?) async -> String? {
        let flag = StopFlag()
        let started = era
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                queue.async { [weak self] in
                    guard let self else { return continuation.resume(returning: nil) }
                    let text = self.generateOnQueue(instructions: instructions, prompt: prompt,
                                                    maxTokens: maxTokens, onText: onText) {
                        flag.isSet || self.era != started
                    }
                    continuation.resume(returning: text)
                }
            }
        } onCancel: {
            flag.set()
        }
    }

    private func generateOnQueue(instructions: String, prompt: String, maxTokens: Int,
                                 onText: (@Sendable (String) -> Void)?,
                                 shouldStop: () -> Bool) -> String? {
        guard !shouldStop(), loadIfNeeded(), let context, let vocab else { return nil }

        let tokens = promptTokens(instructions: instructions, user: prompt, vocab: vocab)
        guard !tokens.isEmpty else { return nil }

        // Reject prompts that do not fit; truncation could remove the supplied answer.
        let budget = Int(llama_n_ctx(context))
        guard tokens.count + maxTokens < budget else {
            NSLog("LlamaCoachEngine: prompt of \(tokens.count) tokens does not fit in \(budget)")
            return nil
        }

        guard read(tokens, into: context, shouldStop: shouldStop) else { return nil }

        guard let sampler = makeSampler() else { return nil }
        defer { llama_sampler_free(sampler) }

        var batch = llama_batch_init(1, 0, 1)
        defer { llama_batch_free(batch) }

        // Bytes, not text: one character can span two tokens, and decoding
        // each token on its own turns the halves into replacement glyphs.
        var output: [UInt8] = []
        var lastShown = DispatchTime.now().uptimeNanoseconds

        for written in 0..<maxTokens {
            if shouldStop() { return nil }
            let token = llama_sampler_sample(sampler, context, -1)
            if llama_vocab_is_eog(vocab, token) { break }

            output += pieceBytes(for: token, vocab: vocab)

            // Ten times a second is as often as reading needs.
            let now = DispatchTime.now().uptimeNanoseconds
            if let onText, now - lastShown > 100_000_000 {
                lastShown = now
                onText(String(decoding: output, as: UTF8.self))
            }

            // The last token allowed has nothing written after it.
            if written == maxTokens - 1 { break }
            batch.n_tokens = 0
            batchAdd(&batch, token: token, position: Int32(held.count), logits: true)
            guard llama_decode(context, batch) == 0 else {
                forget(context)
                break
            }
            held.append(token)
        }

        let trimmed = String(decoding: output, as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Brings the context to exactly `tokens`, keeping what it already holds.
    ///
    /// Every request opens with the same instructions, so only the part after
    /// them is read again. The rest of the last request is removed first, so
    /// one answer can never lean on the one before it.
    private func read(_ tokens: [llama_token], into context: OpaquePointer,
                      shouldStop: () -> Bool) -> Bool {
        // The last token is always read, because the next word is picked from
        // the scores that reading it leaves behind.
        var start = min(zip(held, tokens).prefix { $0 == $1 }.count, tokens.count - 1)
        if !llama_memory_seq_rm(llama_get_memory(context), 0, Int32(start), -1) {
            forget(context)
            start = 0
        }
        held.removeSubrange(min(start, held.count)...)

        // One oversized batch is a GGML_ASSERT, which ends the app. A chunk is
        // also the most that is read after the student has moved on.
        let chunk = max(1, min(Int(llama_n_batch(context)), Int(llama_n_ubatch(context))))
        var batch = llama_batch_init(Int32(chunk), 0, 1)
        defer { llama_batch_free(batch) }

        while start < tokens.count {
            if shouldStop() { return false }
            let end = min(start + chunk, tokens.count)
            batch.n_tokens = 0
            for i in start..<end {
                batchAdd(&batch, token: tokens[i], position: Int32(i), logits: i == tokens.count - 1)
            }
            guard llama_decode(context, batch) == 0 else {
                forget(context)
                return false
            }
            held.append(contentsOf: tokens[start..<end])
            start = end
        }
        return true
    }

    /// Empties the context. After a failed decode nothing says how much of the
    /// batch went in, so the next request starts clean.
    private func forget(_ context: OpaquePointer) {
        llama_memory_clear(llama_get_memory(context), true)
        held = []
    }

    // MARK: Sampling

    /// Uses conservative sampling to keep the small model accurate and on format.
    private func makeSampler() -> UnsafeMutablePointer<llama_sampler>? {
        var params = llama_sampler_chain_default_params()
        params.no_perf = true
        guard let chain = llama_sampler_chain_init(params) else { return nil }
        llama_sampler_chain_add(chain, llama_sampler_init_top_k(40))
        llama_sampler_chain_add(chain, llama_sampler_init_top_p(0.9, 1))
        llama_sampler_chain_add(chain, llama_sampler_init_temp(0.3))
        llama_sampler_chain_add(chain, llama_sampler_init_dist(LLAMA_DEFAULT_SEED))
        return chain
    }

    // MARK: Tokens

    private func batchAdd(_ batch: inout llama_batch, token: llama_token, position: Int32, logits: Bool) {
        let i = Int(batch.n_tokens)
        batch.token[i] = token
        batch.pos[i] = position
        batch.n_seq_id[i] = 1
        batch.seq_id[i]?[0] = 0
        batch.logits[i] = logits ? 1 : 0
        batch.n_tokens += 1
    }

    /// The chat template's markers are parsed as special tokens; the
    /// instructions and the student's text are not. Parsing specials in typed
    /// text would let a roleplay answer containing `<|start_header_id|>` open
    /// a new turn and write its own instructions.
    private func promptTokens(instructions: String, user: String, vocab: OpaquePointer) -> [llama_token] {
        let t = Self.llama32Template
        return openingTokens(instructions: instructions, vocab: vocab)
            + tokenize(user, vocab: vocab, parseSpecial: false)
            + tokenize(t.tail, vocab: vocab, parseSpecial: true)
    }

    /// The part every request shares: the instructions, up to where the
    /// student's own turn begins.
    private func openingTokens(instructions: String, vocab: OpaquePointer) -> [llama_token] {
        let t = Self.llama32Template
        return tokenize(t.head, vocab: vocab, parseSpecial: true)
            + tokenize(instructions, vocab: vocab, parseSpecial: false)
            + tokenize(t.middle, vocab: vocab, parseSpecial: true)
    }

    private func tokenize(_ text: String, vocab: OpaquePointer, parseSpecial: Bool) -> [llama_token] {
        let utf8Count = text.utf8.count
        guard utf8Count > 0 else { return [] }
        // Worst case is roughly one token per byte plus the specials.
        let capacity = utf8Count + 16
        var result = [llama_token](repeating: 0, count: capacity)
        // add_special is false: the template writes <|begin_of_text|> itself,
        // and adding it again would give the model two.
        let count = llama_tokenize(vocab, text, Int32(utf8Count),
                                   &result, Int32(capacity),
                                   /* add_special */ false,
                                   /* parse_special */ parseSpecial)
        guard count > 0 else { return [] }
        return Array(result.prefix(Int(count)))
    }

    /// Detokenises one token. The two-pass call is required: the first tells
    /// us the length, which is negative when the buffer was too small.
    /// Special tokens render as nothing rather than as their marker text.
    private func pieceBytes(for token: llama_token, vocab: OpaquePointer) -> [UInt8] {
        var buffer = [CChar](repeating: 0, count: 32)
        var written = llama_token_to_piece(vocab, token, &buffer, 32, 0, false)
        if written < 0 {
            buffer = [CChar](repeating: 0, count: Int(-written) + 1)
            written = llama_token_to_piece(vocab, token, &buffer, Int32(buffer.count), 0, false)
        }
        guard written > 0 else { return [] }
        return buffer.prefix(Int(written)).map { UInt8(bitPattern: $0) }
    }

    // MARK: Prompt template

    /// Llama 3.2 Instruct's chat template. Getting this wrong does not fail
    /// loudly. It just makes the model answer as if it were completing a
    /// document, which reads as "the AI is bad" rather than "the prompt is
    /// malformed".
    static let llama32Template = (
        head: "<|begin_of_text|><|start_header_id|>system<|end_header_id|>\n\n",
        middle: "<|eot_id|><|start_header_id|>user<|end_header_id|>\n\n",
        tail: "<|eot_id|><|start_header_id|>assistant<|end_header_id|>\n\n"
    )
}

#endif

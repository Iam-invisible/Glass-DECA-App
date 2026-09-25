//
//  LocalModelService.swift
//  LCVI DECA Study App
//
//  Optional local model for devices without Apple Intelligence. The download
//  is opt-in, uses Wi-Fi only, sends no personal data, and is not required for
//  any study feature. Inference stays on the phone after installation.
//

import Combine
import CryptoKit
import Foundation
import UIKit

// MARK: - Catalogue

/// Pinned 1B model sized for supported 4 GB devices. `nonisolated` lets download
/// delegates and detached verification tasks read these immutable values.
nonisolated enum LocalModelCatalog {
    static let displayName = "Llama 3.2 1B Instruct"
    static let quantisation = "Q4_K_M"

    static let remoteURL = URL(string:
        "https://huggingface.co/hugging-quants/Llama-3.2-1B-Instruct-Q4_K_M-GGUF/resolve/main/llama-3.2-1b-instruct-q4_k_m.gguf")!

    /// Exact byte count, used to show a truthful size before downloading and
    /// to reject a truncated file early.
    static let expectedBytes: Int64 = 807_690_656

    /// SHA-256 of the file. A model is executable content, so it is verified
    /// before it is ever kept; a corrupted or substituted file is discarded.
    static let sha256 = "1d0e9419ec4e12aef73ccf4ffd122703e94c48344a96bc7c5f0f2772c2152ce3"

    static let fileName = "llama-3.2-1b-instruct-q4_k_m.gguf"

    /// Required by the Llama 3.2 Community License, and shown wherever the
    /// download is offered.
    static let attribution = "Built with Llama"
    static let licenceNote = """
        \(displayName) is provided by Meta under the Llama 3.2 Community \
        License. It runs entirely on this phone once downloaded.
        """

    static var approximateMegabytes: Int { Int(expectedBytes / 1_000_000) }
}

// MARK: - State

enum LocalModelState: Equatable {
    /// Not enough memory to load a model without the system killing the app.
    case deviceTooSmall
    case notDownloaded
    case downloading(progress: Double, receivedBytes: Int64)
    case verifying
    case ready
    case failed(String)

    var isReady: Bool { self == .ready }

    var isBusy: Bool {
        switch self {
        case .downloading, .verifying: return true
        default: return false
        }
    }
}

// MARK: - Service

@MainActor
final class LocalModelService: NSObject, ObservableObject {

    @Published private(set) var state: LocalModelState = .notDownloaded

    private var session: URLSession?
    private var task: URLSessionDownloadTask?
    private var backgroundAssertion: UIBackgroundTaskIdentifier = .invalid

    /// A 1B model at Q4 needs roughly 1 GB resident once the KV cache is
    /// allocated. Devices reporting under ~3.5 GB of RAM; the iPhone 8 and
    /// everything of that era; would be terminated trying, so they are never
    /// offered the download in the first place.
    private static let minimumPhysicalMemory: UInt64 = 3_758_096_384

    static var deviceCanRunLocalModel: Bool {
        ProcessInfo.processInfo.physicalMemory >= minimumPhysicalMemory
    }

    /// Whether the download is offered at all.
    ///
    /// Offered only when this build includes a runtime that can load GGUF files.
    static var isOffered: Bool { CoachEngineFactory.canRunLocalModel }

    override init() {
        super.init()
        // The card is the only route to `deleteModel()`, so hiding it without
        // this would strand 808 MB on a phone that accepted the offer in an
        // earlier build, with nothing in the UI left to reclaim it.
        if !Self.isOffered {
            try? FileManager.default.removeItem(at: Self.modelDirectory)
        }
        refreshState()
    }

    // MARK: Location

    /// Application Support, not Documents: this is a cache-like asset the user
    /// did not author, and it must not show up in the Files app.
    private static var modelDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory,
                                            in: .userDomainMask)[0]
        return base.appendingPathComponent("LocalModel", isDirectory: true)
    }

    static var modelURL: URL {
        modelDirectory.appendingPathComponent(LocalModelCatalog.fileName)
    }

    /// Present and the right size. The digest is checked once at download
    /// time rather than on every launch; re-hashing 770 MB on a cold start
    /// would cost seconds for no benefit.
    static var isModelPresent: Bool {
        let url = modelURL
        guard let values = try? url.resourceValues(forKeys: [.fileSizeKey]),
              let size = values.fileSize else { return false }
        return Int64(size) == LocalModelCatalog.expectedBytes
    }

    func refreshState() {
        guard Self.deviceCanRunLocalModel else { state = .deviceTooSmall; return }
        if case .downloading = state { return }
        if case .verifying = state { return }
        state = Self.isModelPresent ? .ready : .notDownloaded
    }

    // MARK: Download

    func startDownload() {
        guard Self.deviceCanRunLocalModel else { state = .deviceTooSmall; return }
        guard !state.isBusy, !Self.isModelPresent else { return }

        guard hasRoomOnDisk() else {
            state = .failed("Not enough free space. This needs about \(LocalModelCatalog.approximateMegabytes) MB.")
            return
        }

        let config = URLSessionConfiguration.default
        // Wi-Fi only, enforced at the socket rather than trusted to the UI.
        config.allowsCellularAccess = false
        config.allowsExpensiveNetworkAccess = false   // hotspots, cellular-backed
        config.allowsConstrainedNetworkAccess = false // Low Data Mode
        config.waitsForConnectivity = false
        config.timeoutIntervalForResource = 60 * 60

        let session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
        self.session = session

        state = .downloading(progress: 0, receivedBytes: 0)
        beginBackgroundAssertion()

        let task = session.downloadTask(with: LocalModelCatalog.remoteURL)
        self.task = task
        task.resume()
    }

    func cancelDownload() {
        task?.cancel()
        task = nil
        session?.invalidateAndCancel()
        session = nil
        endBackgroundAssertion()
        // Set directly: `refreshState()` deliberately leaves a download or a
        // verification alone, which is the state being cancelled here. Late
        // callbacks from the old session are ignored (`isCurrent`).
        guard Self.deviceCanRunLocalModel else { state = .deviceTooSmall; return }
        state = Self.isModelPresent ? .ready : .notDownloaded
    }

    /// Every delegate callback names its session. Only the session this
    /// service is still running may change state or write the model, so a
    /// cancel, delete or erase stays final even with callbacks in flight.
    private func isCurrent(_ session: URLSession) -> Bool {
        self.session === session
    }

    func deleteModel() {
        cancelDownload()
        try? FileManager.default.removeItem(at: Self.modelURL)
        state = Self.deviceCanRunLocalModel ? .notDownloaded : .deviceTooSmall
    }

    private func hasRoomOnDisk() -> Bool {
        let needed = LocalModelCatalog.expectedBytes + 150_000_000  // slack for the move
        guard let values = try? URL(fileURLWithPath: NSHomeDirectory())
            .resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
              let free = values.volumeAvailableCapacityForImportantUsage else { return true }
        return free > needed
    }

    // MARK: Backgrounding
    //
    // A plain session is cancelled when the app is suspended. The assertion
    // buys the few minutes iOS grants, which covers switching apps briefly.
    // The UI tells the student to keep the app open regardless; this is a
    // safety net, not a promise.

    private func beginBackgroundAssertion() {
        endBackgroundAssertion()
        backgroundAssertion = UIApplication.shared.beginBackgroundTask(withName: "ModelDownload") { [weak self] in
            Task { @MainActor in self?.endBackgroundAssertion() }
        }
    }

    private func endBackgroundAssertion() {
        guard backgroundAssertion != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundAssertion)
        backgroundAssertion = .invalid
    }

    // MARK: Verification

    /// Streams the file through SHA-256 in chunks. Hashing 770 MB in one
    /// `Data` would be a guaranteed termination on a 4 GB phone.
    nonisolated private static func digest(of url: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        var hasher = SHA256()
        while autoreleasepool(invoking: {
            guard let chunk = try? handle.read(upToCount: 4 * 1024 * 1024), !chunk.isEmpty else {
                return false
            }
            hasher.update(data: chunk)
            return true
        }) {}
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}

// MARK: - Download delegate

extension LocalModelService: URLSessionDownloadDelegate {

    nonisolated func urlSession(_ session: URLSession,
                                downloadTask: URLSessionDownloadTask,
                                didWriteData bytesWritten: Int64,
                                totalBytesWritten: Int64,
                                totalBytesExpectedToWrite: Int64) {
        let total = totalBytesExpectedToWrite > 0
            ? totalBytesExpectedToWrite
            : LocalModelCatalog.expectedBytes
        let fraction = min(max(Double(totalBytesWritten) / Double(total), 0), 1)
        Task { @MainActor [weak self] in
            guard let self, self.isCurrent(session), self.state.isBusy else { return }
            self.state = .downloading(progress: fraction, receivedBytes: totalBytesWritten)
        }
    }

    nonisolated func urlSession(_ session: URLSession,
                                downloadTask: URLSessionDownloadTask,
                                didFinishDownloadingTo location: URL) {
        // A 404 or a server error still arrives here, with the error page as
        // the file. Say what happened rather than blaming the Wi-Fi.
        if let status = (downloadTask.response as? HTTPURLResponse)?.statusCode,
           !(200..<300).contains(status) {
            Task { @MainActor [weak self] in
                self?.finish(.failed("The model could not be downloaded right now (error \(status)). Try again later."),
                             for: session)
            }
            return
        }

        // The delegate's temp file is deleted the moment this returns, so the
        // move has to happen here, synchronously, off the main actor.
        let fm = FileManager.default
        let staging = fm.temporaryDirectory
            .appendingPathComponent("model-staging-\(UUID().uuidString).gguf")
        do {
            try fm.moveItem(at: location, to: staging)
        } catch {
            Task { @MainActor [weak self] in
                self?.finish(.failed("Could not save the download."), for: session)
            }
            return
        }

        Task { @MainActor [weak self] in
            guard let self, self.isCurrent(session) else { return }
            self.state = .verifying
        }

        Task.detached(priority: .utility) { [weak self] in
            defer { try? FileManager.default.removeItem(at: staging) }

            let size = (try? staging.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
            guard Int64(size) == LocalModelCatalog.expectedBytes else {
                await self?.finish(.failed("The download was incomplete. Try again on a stable Wi-Fi network."),
                                   for: session)
                return
            }
            guard let hash = LocalModelService.digest(of: staging),
                  hash == LocalModelCatalog.sha256 else {
                await self?.finish(.failed("The downloaded file did not match its checksum and was discarded."),
                                   for: session)
                return
            }
            await self?.install(from: staging, for: session)
        }
    }

    nonisolated func urlSession(_ session: URLSession,
                                task: URLSessionTask,
                                didCompleteWithError error: Error?) {
        guard let error = error as NSError? else { return }
        // A success path also lands here with a nil error; only react to real
        // failures, and say something useful about the Wi-Fi-only rule.
        let message: String
        switch error.code {
        case NSURLErrorCancelled:
            return
        case NSURLErrorNotConnectedToInternet,
             NSURLErrorNetworkConnectionLost,
             NSURLErrorDataNotAllowed:
            message = "Wi-Fi is needed for this download. Connect to Wi-Fi and try again."
        default:
            message = "The download failed. Connect to Wi-Fi and try again."
        }
        Task { @MainActor [weak self] in
            guard let self, self.state.isBusy else { return }
            self.finish(.failed(message), for: session)
        }
    }

    private func install(from staging: URL, for session: URLSession) {
        // Checked on the main actor, in the same turn as the write, so a
        // cancel or an erase during verification cannot be undone by it.
        guard isCurrent(session) else { return }
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: Self.modelDirectory,
                                   withIntermediateDirectories: true)
            if fm.fileExists(atPath: Self.modelURL.path) {
                try fm.removeItem(at: Self.modelURL)
            }
            try fm.copyItem(at: staging, to: Self.modelURL)

            // 770 MB has no business in an iCloud backup. It is re-downloadable.
            var url = Self.modelURL
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try? url.setResourceValues(values)

            finish(.ready, for: session)
        } catch {
            finish(.failed("Could not save the model to this device."), for: session)
        }
    }

    private func finish(_ newState: LocalModelState, for origin: URLSession) {
        guard isCurrent(origin) else { return }
        task = nil
        session?.finishTasksAndInvalidate()
        session = nil
        endBackgroundAssertion()
        state = newState
    }
}

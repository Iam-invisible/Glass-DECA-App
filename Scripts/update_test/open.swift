// Opens a student's old data with the current app and reports what it finds. Built and run by
// Scripts/check_update.py.
import Foundation
import CoreData
@main struct Open {
    @MainActor static func main() {
        let started = Date()
        let store = AppStore()
        let took = Date().timeIntervalSince(started)
        let s = store.settings
        // Read what Progress, the wallet, the exam history and the review read, so a crash there shows here.
        _ = store.profileSummary(); _ = store.indicators.stats()
        _ = store.sessions.accuracyByCluster(); _ = store.sessions.accuracyByTag(cluster: nil)
        for exam in store.mocks.summaries() { _ = store.mocks.outcomes(for: exam.id) }
        var mistakes: [String: [Int]] = [:]
        for m in store.persistence.viewContext.fetchAll(CDMistake.self, entity: AppModel.entityNames.mistake) {
            guard let id = m.questionID else { continue }
            mistakes[id.uuidString] = [Int(m.selectedIndex), Int(m.correctIndex), store.bank.question(for: id)?.correctIndex ?? -1]
        }
        let facts: [String: Any] = ["took": took, "mistakes": mistakes, "recovered": store.persistence.recoveryInfo != nil,
                                    "streak": store.streakStore.state.current, "longest": store.streakStore.state.longest,
                                    "coins": s.coins, "answered": store.sr.totalAnswered(), "exams": store.mocks.attemptCount(),
                                    "questions": store.bank.questionCount(), "onboarded": s.hasOnboarded,
                                    "theme": s.themeID, "icon": s.appIconID]
        SharedDefaults.suite.synchronize(); UserDefaults.standard.synchronize()
        try! JSONSerialization.data(withJSONObject: facts).write(to: URL(fileURLWithPath: ProcessInfo.processInfo.environment["UPDATE_TEST_OUT"]!))
        exit(0)
    }
}

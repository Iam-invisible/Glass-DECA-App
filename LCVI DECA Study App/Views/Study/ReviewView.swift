//
//  ReviewView.swift
//  LCVI DECA Study App
//
//  Everything a student goes back over: questions due again, mistakes and
//  bookmarks. Pushed from the Review row on Study.
//

import SwiftUI

struct ReviewView: View {
    @EnvironmentObject private var store: AppStore

    /// Study owns the session cover, so it starts these.
    let startDue: () -> Void
    let startBookmarks: () -> Void

    @State private var pushMistakes = false

    private var dash: DashboardState { store.dashboard }

    var body: some View {
        ScrollView {
            PlainList(rows: [
                PlainRow(title: "Due now",
                         value: "\(dash.dueForReview.formatted())",
                         detail: "Questions you have answered before that are ready to try again.",
                         isEnabled: dash.dueForReview > 0,
                         symbol: "clock.arrow.circlepath",
                         action: startDue),
                PlainRow(title: "Mistakes",
                         value: "\(dash.openMistakes.formatted())",
                         detail: "Your Mistake Notebook. Wrong answers are saved here.",
                         symbol: "book.closed",
                         action: { pushMistakes = true }),
                PlainRow(title: "Bookmarks",
                         value: "\(dash.bookmarkedQuestions.formatted())",
                         detail: "Questions you saved.",
                         isEnabled: dash.bookmarkedQuestions > 0,
                         symbol: "bookmark",
                         action: startBookmarks)
            ])
            .padding(.horizontal, Metrics.tileGap)
            .padding(.vertical, Metrics.tileGap)
        }
        .appCanvas()
        .bluePage("Review")
        .navigationDestination(isPresented: $pushMistakes) { MistakeNotebookView() }
    }
}

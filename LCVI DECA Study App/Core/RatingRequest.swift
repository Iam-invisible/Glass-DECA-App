//
//  RatingRequest.swift
//  LCVI DECA Study App
//
//  Asks for an App Store rating with Apple's own prompt, once per version, and
//  only after a 7-day streak or a best exam score. This is the one use of
//  StoreKit in Glass: it reads nothing, sells nothing and iOS decides whether
//  the prompt is shown at all.
//

import Combine
import StoreKit
import SwiftUI

private struct RatingRequest: ViewModifier {
    @EnvironmentObject private var store: AppStore
    @Environment(\.requestReview) private var requestReview

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: store.fullScreenLayers) { layers in if layers == 0 { ask() } }
            .onChange(of: store.eventQueue.isEmpty) { isEmpty in if isEmpty { ask() } }
    }

    /// Waits for the coins to land and any badge to be put away first.
    private func ask() {
        guard store.wantsReview, store.settings.reviewAskedVersion != version else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            guard store.wantsReview, store.settings.reviewAskedVersion != version,
                  store.fullScreenLayers == 0, store.eventQueue.isEmpty,
                  !store.showGuide, !store.showWhatsNew, !store.showProfile else { return }
            store.wantsReview = false
            store.settings.reviewAskedVersion = version
            requestReview()
        }
    }
}

extension View {
    func asksForRating() -> some View { modifier(RatingRequest()) }
}

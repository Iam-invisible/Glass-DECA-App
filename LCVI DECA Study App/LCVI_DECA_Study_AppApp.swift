//
//  LCVI_DECA_Study_AppApp.swift
//  LCVI DECA Study App
//
//  Offline-first DECA Ontario study companion.
//  No sign-in, no network, no analytics; everything lives on this device.
//

import SwiftUI

@main
struct LCVI_DECA_Study_AppApp: App {
    @StateObject private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .resolvedAccessibilityPreferences(store.settings)
                .tint(Palette.accent)
                .task {
                    #if DEBUG
                    // Debug only, and only when the capture script asks for it.
                    // See PreviewSeed.captureLaunchFlag.
                    store.applyPreviewSeedIfLaunchedForCapture()
                    #endif
                }
                .onOpenURL { url in
                    // Widget deep links. Keep in step with WidgetLink in
                    // DECAStudyWidget/WidgetShared.swift; the widget builds
                    // these URLs and this is the only thing that reads them.
                    let link: AppStore.DeepLink
                    switch url.host?.lowercased() {
                    case "practice":   link = .dailyPractice
                    case "cram":       link = .examCram
                    case "review":     link = .reviewDue
                    case "mistakes":   link = .mistakes
                    case "quickthink": link = .quickThink
                    default:           return
                    }
                    // Nothing a widget opens can run before setup is done;
                    // held until then, it would fire unasked the moment Study
                    // first appeared. A session already on screen wins too:
                    // the student is mid-work, and a held link would start
                    // another one later without being asked.
                    guard store.settings.hasOnboarded,
                          store.settings.hasAcceptedCurrentPrivacyPolicy,
                          store.fullScreenLayers == 0 else { return }
                    // StudyView is the only reader, so bring it forward from
                    // whichever tab or overlay is showing. Cleared and set a
                    // turn later so a second tap of the same widget still
                    // reads as a change.
                    store.showProfile = false
                    store.showCoinGuide = false
                    store.pendingDeepLink = nil
                    store.requestedTab = .study
                    DispatchQueue.main.async { store.pendingDeepLink = link }
                }
        }
    }
}

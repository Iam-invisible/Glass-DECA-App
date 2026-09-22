//
//  IntroView.swift
//  LCVI DECA Study App
//
//  Selects the saved launch animation. Both styles remain available in Settings.
//

import SwiftUI

struct IntroView: View {
    var onFinish: () -> Void

    @EnvironmentObject private var store: AppStore

    var body: some View {
        switch style {
        case .script:  IntroScriptView(onFinish: onFinish)
        case .classic: IntroClassicView(onFinish: onFinish)
        }
    }

    /// Falls back to the classic animation if the script glyphs are unavailable.
    private var style: IntroStyle {
        WordGlyphs.glassScript.glyphs.isEmpty ? .classic : store.settings.introStyle
    }
}

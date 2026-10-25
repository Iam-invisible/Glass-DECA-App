//
//  IntroView.swift
//  LCVI DECA Study App
//
//  Selects the saved launch animation. Every style is chosen in Settings.
//

import SwiftUI

struct IntroView: View {
    var onFinish: () -> Void

    @EnvironmentObject private var store: AppStore

    var body: some View {
        switch style {
        case .script:  IntroScriptView(onFinish: onFinish)
        case .classic: IntroClassicView(onFinish: onFinish)
        case .serif:   IntroSerifView(onFinish: onFinish)
        case .liquid:  IntroLiquidView(view: store.settings.poolView, onFinish: onFinish)
        }
    }

    /// Falls back to the classic animation if a style's font failed to load.
    private var style: IntroStyle {
        let chosen = store.settings.introStyle
        switch chosen {
        case .script where WordGlyphs.glassScript.glyphs.isEmpty: return .classic
        case .serif where SerifMark.word.glyphs.count < 2:          return .classic
        case .liquid where PoolMark.word.glyphs.isEmpty:            return .classic
        default: return chosen
        }
    }
}

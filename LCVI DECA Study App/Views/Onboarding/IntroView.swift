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
        case .logo:    IntroLogoView(onFinish: onFinish)
        case .script:  IntroScriptView(onFinish: onFinish)
        case .classic: IntroClassicView(onFinish: onFinish)
        case .serif:   IntroSerifView(onFinish: onFinish)
        case .liquid:  IntroLiquidView(onFinish: onFinish)
        }
    }

    /// Falls back to the Logo intro if a style's font failed to load, because
    /// that one is drawn without a font.
    private var style: IntroStyle {
        let chosen = store.settings.introStyle
        switch chosen {
        case .script where WordGlyphs.glassScript.glyphs.isEmpty: return .standard
        case .serif where SerifMark.word.glyphs.count < 2:          return .standard
        case .liquid where PoolMark.word.glyphs.isEmpty:            return .standard
        case .classic where WordGlyphs.glass.glyphs.isEmpty:        return .standard
        default: return chosen
        }
    }
}

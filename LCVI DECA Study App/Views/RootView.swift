//
//  RootView.swift
//  LCVI DECA Study App
//
//  App shell: onboarding gate, the floating action bar, celebration overlays.
//
//  Four panes — Study, Progress, Shop, Settings — in one floating pill. Mock
//  Exams and Roleplay keep their entire screens; they are pushed from Study's
//  cards rather than owning panes.
//

import SwiftUI

enum AppTab: Int, CaseIterable, Identifiable {
    case study, progress, shop, settings

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .study:     return "Study"
        case .progress:  return "Progress"
        case .shop:      return "Shop"
        case .settings:  return "Settings"
        }
    }

    var accessibilityTitle: String { title }

    /// Filled, for the selected tab. Solid against outline is the signal —
    /// weight alone is not enough once the labels are gone.
    var symbol: String {
        switch self {
        case .study:     return "book.fill"
        case .progress:  return "chart.bar.fill"
        case .shop:      return "bag.fill"
        case .settings:  return "gearshape.fill"
        }
    }

    var outlineSymbol: String {
        switch self {
        case .study:     return "book"
        case .progress:  return "chart.bar"
        case .shop:      return "bag"
        case .settings:  return "gearshape"
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var tab: AppTab = .study
    /// +1 when moving to a tab on the right, -1 to the left. Set before the
    /// tab changes so the transition knows which way to travel.
    @State private var direction: CGFloat = 1
    /// True once any screen's content has moved under the status bar.
    @State private var scrolled = false
    /// The coin guide, opened by tapping the balance.
    @State private var showCoinGuide = false

    var body: some View {
        Group {
            if store.showIntro {
                IntroView { store.showIntro = false }
                    .transition(.opacity)
            } else if !store.settings.hasAcceptedCurrentPrivacyPolicy {
                // After the intro so its choreography is never interrupted,
                // and before onboarding because onboarding's first act has the
                // student answering a real question — which is using the app.
                // A bump to PrivacyPolicy.version brings this back for
                // everyone, which is how a material change is re-consented.
                PrivacyConsentView { }
                    .transition(.opacity)
            } else if store.settings.hasOnboarded {
                main
            } else {
                OnboardingView()
                    .transition(.opacity)
            }
        }
        // Sits at the very top of the hierarchy, before anything downstream
        // ignores the safe area, because that is the only place a
        // `GeometryReader` can still read the real status-bar inset. The intro
        // is exempt: it is a full-bleed scene with nothing scrolling under the
        // clock, and a bar across it would break the reveal.
        .overlay(alignment: .top) {
            if !store.showIntro { StatusBarScrim(isActive: scrolled) }
        }
        .onPreferenceChange(ScrollOffsetKey.self) { offset in
            // A couple of points of slack: rubber-banding and rounding both
            // wobble the offset at rest, and a scrim that flickers on a
            // stationary screen is worse than one that is always on.
            let now = offset < -3
            if now != scrolled { scrolled = now }
        }
        // A new tab starts at the top, so the scrim should not linger from
        // wherever the last one was left.
        .onChange(of: tab) { _ in scrolled = false }
        // This is a native app, not a web page — no scroll position bars.
        // `scrollIndicators` is environment-based, so one call covers every
        // descendant scroll view, including pushed and presented screens.
        .scrollIndicators(.hidden)
        // The system switch was redrawn between iOS 16 and 26. `ToggleStyle`
        // propagates through the environment, so setting it once here covers
        // every Toggle in the app — including ones written later, which is the
        // part a per-call-site fix would not survive.
        .toggleStyle(.app)
        .preferredColorScheme(store.settings.appearance.colorScheme)
        .animation(reduceMotion ? nil : Motion.gentle, value: store.settings.hasOnboarded)
        .animation(reduceMotion ? nil : Motion.gentle, value: store.showIntro)
        .onAppear { store.onAppear() }
        .onChange(of: store.requestedTab) { requested in
            guard let requested else { return }
            store.requestedTab = nil
            select(requested)
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                store.onForeground()
                store.greetBunny()
            }
            // .background rather than .inactive: inactive fires for the app
            // switcher and for control centre, and dropping a gigabyte of
            // weights every time someone swipes down would be worse than
            // holding them.
            if phase == .background { store.onBackground() }
        }
        .celebrationLayer()
    }

    private var main: some View {
        ZStack(alignment: .bottom) {
            Palette.canvas.ignoresSafeArea()

            ZStack {
                content
                    .id(tab)
                    .transition(pageTransition)
            }
            .environment(\.bottomBarInset, AppTabBar.contentHeight)

            AppTabBar(selection: tab, onSelect: select)
                .guideAnchor(.tabBar)
        }
        // The balance used to be pinned here as a HUD on three panes. It is
        // now the Credits pill in each screen's own brand row, which is where
        // the reference puts it — one pill in that corner, not a badge floating
        // over whatever the screen already has there.
        // Above the HUD and the tab bar, so the panel covers the whole app
        // rather than appearing beside the thing that opened it.
        .overlay {
            if showCoinGuide {
                CoinGuideOverlay(coins: store.settings.coins) { showCoinGuide = false }
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : Motion.quick, value: showCoinGuide)
        // Resolved here rather than inside any screen so the spotlight can
        // reach the tab bar and the Study content in the same pass.
        .overlayPreferenceValue(GuideAnchorKey.self) { anchors in
            GeometryReader { proxy in
                if store.showGuide {
                    GuideOverlay(anchors: anchors,
                                 proxy: proxy,
                                 onTarget: { store.guideFocus = $0 }) {
                        store.guideFocus = nil
                        store.showGuide = false
                        store.settings.hasSeenGuide = true
                    }
                }
            }
            // Full screen, so anchors resolve in the same space the
            // spotlight draws in — including under the status bar and
            // around the floating tab bar.
            .ignoresSafeArea()
        }
        .animation(reduceMotion ? nil : Motion.gentle, value: store.showGuide)
        // The coin collect, resolved here for the same reason the guide is:
        // the wallet is in Study's brand row and the coins come from the middle
        // of the window, so both ends have to land in one space (§8.19). Above
        // the tab bar, and it must never take a touch — a full-screen overlay
        // that forgets `allowsHitTesting(false)` makes the whole app inert.
        .overlayPreferenceValue(CoinWalletAnchorKey.self) { anchor in
            GeometryReader { proxy in
                CoinCollectHost(anchor: anchor, proxy: proxy)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
        // Hosted by `main` rather than by the outer Group on purpose: the
        // Group also contains the intro, the privacy gate and onboarding, and
        // a companion has no business sitting on a launch reveal or on a legal
        // consent screen. An owner sees the intro on every cold launch, so
        // this is not a first-run-only concern.
        .bunnyLayer()
    }

    private var pageTransition: AnyTransition {
        // Reduce Motion gets a plain cross-fade rather than travel and depth.
        reduceMotion ? .opacity : .page(direction: direction)
    }

    private func select(_ item: AppTab) {
        guard item != tab else { return }
        Haptics.select()
        direction = item.rawValue > tab.rawValue ? 1 : -1
        store.react(.tabChanged)
        withAnimation(reduceMotion ? .easeOut(duration: 0.16) : Motion.page) {
            tab = item
        }
    }

    @ViewBuilder
    private var content: some View {
        switch tab {
        case .study:
            StudyView()
        case .progress:
            ProgressDashboardView()
        case .shop:
            ShopView()
        case .settings:
            SettingsView()
        }
    }
}

// MARK: - Floating tab bar

/// One wide pill carrying four drawn marks — the reference's bar.
///
/// It replaced a three-part action bar (a white **+**, a grid button and a CTA
/// pill) that put three of the four panes two taps away. This puts all four
/// back at one tap, which is what a tab bar is for, and the primary actions it
/// was carrying live on the screens that own them.
///
/// The marks are **the app's own SF Symbols** — `book`, `chart.bar`, `bag`,
/// `gearshape` — which is what this bar carried before a set of hand-drawn
/// shapes replaced them. The drawn ones were a closer copy of a reference bar
/// and a worse fit here: a pentagon, a tray and a six-lobe bloom name nothing
/// in a study app, so three of the four panes were identified by a shape a
/// student had to learn. A book, a bar chart, a bag and a gear say what they
/// are.
///
/// What the drawn set was actually buying was *size and weight*, and that is
/// kept: 30pt glyphs in a 70pt bar, `.light` when unselected so the outline
/// reads as drawn rather than as a filled shape with a hole in it, and the
/// selected one struck from metal.
struct AppTabBar: View {
    /// Every number here is measured off the reference rather than chosen.
    /// Its bar is 70.5pt tall on a 393x852 screen, its marks are 34.1pt — 48%
    /// of the bar, not the 40% this shipped with — it sits 19pt off the bottom
    /// edge, and it is 332pt wide, so roughly 30pt of air each side.
    private static let barHeight: CGFloat = 70
    private static let glyphSize: CGFloat = 34
    /// Not a true capsule (35 at this height). A few points shy reads as a
    /// surface; fully round reads as a pill control.
    private static let barRadius: CGFloat = 30
    /// 19pt, from the reference, measured from the **physical** bottom edge —
    /// which is why the bar ignores the safe-area inset below.
    ///
    /// This was 10, chosen for the previous theme on the argument that a bar
    /// reading too high was the complaint. On a home-indicator phone 10pt puts
    /// the indicator inside the capsule's lower edge; 19 clears it and gives
    /// the bar somewhere to float, which is what the reference does.
    private static let bottomClearance: CGFloat = 19
    private static let sideInset: CGFloat = 30

    /// Height scrollable screens reserve. See the note in `appCanvas()`.
    static let contentHeight: CGFloat = barHeight + 12

    let selection: AppTab
    let onSelect: (AppTab) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { item in
                Button {
                    onSelect(item)
                } label: {
                    tabGlyph(for: item)
                        .scaleEffect(selection == item && !reduceMotion ? 1.05 : 1)
                        .frame(maxWidth: .infinity)
                        .frame(height: Self.barHeight - 8)
                        .contentShape(Rectangle())
                        .animation(reduceMotion ? nil : Motion.pop, value: selection)
                }
                .buttonStyle(TabGlyphPressStyle())
                .accessibilityLabel(item.accessibilityTitle)
                .accessibilityAddTraits(selection == item ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(.horizontal, 6)
        .frame(height: Self.barHeight)
        .background(
            RoundedRectangle(cornerRadius: Self.barRadius, style: .continuous)
                .fill(Palette.card)
                .shadow(color: Palette.shadow.opacity(0.22), radius: 22, y: 8)
        )
        .metalRim(cornerRadius: Self.barRadius, strength: 0.18)
        .padding(.horizontal, Self.sideInset)
        .padding(.bottom, Self.bottomClearance)
        .ignoresSafeArea(.container, edges: .bottom)
    }

    /// Selected is filled and struck from steel; unselected is the outline at
    /// `.light`, which is what stops an SF outline reading as a solid shape
    /// with a hole punched in it at this size.
    ///
    /// A small accent diamond sat under the live pane for a while, doing the
    /// job a tab label used to. Removed on request, so fill-against-outline
    /// plus the metal is the whole selection signal.
    ///
    /// **The metal is `.glyph`, not `.steel`, and that is not interchangeable.**
    /// `.steel` is chrome — it swings dark as well as light — and on a ~2pt
    /// stroke drawn on `Palette.card` its darkest stops measured 1.01:1 in
    /// light and 1.05:1 in dark against the bar itself. The selected icon was
    /// broken up by gaps that read as the glyph being damaged rather than lit.
    /// `.glyph` runs one way only and its worst stop is 5.32:1. If the bar's
    /// fill ever changes, that ramp has to be re-measured against the new one.
    @ViewBuilder
    private func tabGlyph(for item: AppTab) -> some View {
        let active = selection == item
        Image(systemName: active ? item.symbol : item.outlineSymbol)
            .font(.system(size: Self.glyphSize, weight: active ? .semibold : .light))
            .symbolRenderingMode(.monochrome)
            .foregroundStyle(
                active
                ? AnyShapeStyle(LinearGradient(gradient: MetalTone.glyph.ramp,
                                               startPoint: .topLeading,
                                               endPoint: .bottomTrailing))
                : AnyShapeStyle(Palette.textSecondary))
            // Only the live one is seated. A shadow under all four would read
            // as four raised marks and take the selection signal with it.
            .shadow(color: Palette.shadow.opacity(active ? 0.45 : 0), radius: 6, y: 2)
    }
}

/// What a tab mark does under a finger.
///
/// `.plain` gave the bar no press state at all — the only feedback was the
/// selection changing *after* the touch ended, so a tap that landed felt
/// identical to one that missed. This answers on contact: the mark dips, a soft
/// disc blooms under it, and both spring back loose on release.
///
/// The disc is drawn behind the glyph rather than as a highlight over it,
/// because a solid mark at full text colour has nothing an overlay could
/// brighten.
private struct TabGlyphPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed && !reduceMotion
        return configuration.label
            .background {
                Circle()
                    .fill(Palette.cardSunken)
                    .frame(width: 52, height: 52)
                    .scaleEffect(down ? 1 : 0.6)
                    .opacity(down ? 1 : 0)
            }
            .scaleEffect(down ? 0.86 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.52),
                       value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { pressed in
                if pressed { Haptics.select() }
            }
    }
}

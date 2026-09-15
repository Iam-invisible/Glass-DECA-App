//
//  RootView.swift
//  LCVI DECA Study App
//
//  App shell: onboarding gate, the floating action bar, celebration overlays.
//
//  Four panes — Study, Progress, Shop, Settings — in one floating pill, each
//  carrying a drawn mark rather than an SF Symbol (see `PaneGlyphs`). Mock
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

    /// The drawn mark. Solid when selected, the same outline when not —
    /// weight alone is not enough of a signal once the labels are gone.
    var glyph: PaneGlyph {
        switch self {
        case .study:     return .home
        case .progress:  return .chart
        case .shop:      return .tray
        case .settings:  return .bloom
        }
    }

    /// SF names, still needed by the pane switcher in the guide and by
    /// anything that wants a symbol rather than a drawn shape.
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
/// The marks are drawn rather than SF Symbols — see `PaneGlyphs`. At this size
/// that is the whole difference between a bar that looks designed and one that
/// looks assembled.
struct AppTabBar: View {
    /// Big, because the marks are the only content and the reference's run
    /// about 40% of the bar height.
    private static let barHeight: CGFloat = 68
    private static let glyphSize: CGFloat = 27
    /// Not a true capsule (34 at this height). A few points shy reads as a
    /// surface; fully round reads as a pill control.
    private static let barRadius: CGFloat = 30
    private static let bottomClearance: CGFloat = 10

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
                    PaneGlyphView(glyph: item.glyph,
                                  isSelected: selection == item,
                                  size: Self.glyphSize,
                                  tint: selection == item ? Palette.textPrimary : Palette.textSecondary)
                        .scaleEffect(selection == item && !reduceMotion ? 1.06 : 1)
                        .frame(maxWidth: .infinity)
                        .frame(height: Self.barHeight - 10)
                        .contentShape(Rectangle())
                        .animation(reduceMotion ? nil : Motion.pop, value: selection)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.accessibilityTitle)
                .accessibilityAddTraits(selection == item ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: Self.barHeight)
        .background(
            RoundedRectangle(cornerRadius: Self.barRadius, style: .continuous)
                .fill(Palette.card)
                .shadow(color: Palette.shadow.opacity(0.22), radius: 22, y: 8)
        )
        .padding(.horizontal, 16)
        .padding(.bottom, Self.bottomClearance)
        .ignoresSafeArea(.container, edges: .bottom)
    }
}

//
//  RootView.swift
//  LCVI DECA Study App
//
//  App shell: onboarding gate, the floating action bar, celebration overlays.
//
//  Four panes — Study, Progress, Shop, Settings — reached through the bar's
//  grid button rather than a tab bar. See `AppActionBar` for why, and for what
//  that costs. Mock Exams and Roleplay keep their entire screens; they are
//  pushed from Study's cards rather than owning panes.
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

    /// Filled, for the selected tab.
    var symbol: String {
        switch self {
        case .study:     return "book.fill"
        case .progress:  return "chart.bar.fill"
        case .shop:      return "bag.fill"
        case .settings:  return "gearshape.fill"
        }
    }

    /// Hollow, for every other tab. Weight alone is not enough of a signal
    /// once the labels are gone — outline against solid is.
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
    /// The four-pane switcher, opened by the bar's grid button.
    @State private var showsPanes = false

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
            .environment(\.bottomBarInset, AppActionBar.contentHeight)

            VStack(spacing: 10) {
                if showsPanes {
                    PaneSwitcher(selection: tab) { item in
                        withAnimation(reduceMotion ? nil : Motion.snappy) { showsPanes = false }
                        select(item)
                    }
                    .transition(reduceMotion ? .opacity
                                : .move(edge: .bottom).combined(with: .opacity))
                }

                AppActionBar(selection: tab,
                             onSelect: select,
                             onCompose: { store.pendingDeepLink = .examCram; select(.study) },
                             onPrimary: { store.pendingDeepLink = .dailyPractice; select(.study) },
                             showsPanes: $showsPanes)
                    .guideAnchor(.tabBar)
            }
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
        if showsPanes {
            withAnimation(reduceMotion ? nil : Motion.snappy) { showsPanes = false }
        }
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

// MARK: - Floating action bar

/// The reference has no tab bar. It has a floating action bar: a white round
/// **+**, a square grid button, and a wide pill carrying the screen's primary
/// action. This is that, with the grid opening the four panes.
///
/// The trade is real and worth stating. Four tabs put every pane one tap away;
/// this puts three of them two taps away and spends the reclaimed width on the
/// thing a student is most likely to want, which is to start studying. It is
/// the reference's own bargain — its bar spends the same width on "Start
/// progress with Ordoc".
///
/// The CTA is deliberately **constant across panes** rather than per-screen.
/// A primary action that changes under you every time you switch tab is not a
/// primary action, it is a fourth navigation control; and on Settings there is
/// no honest candidate at all, so a per-screen CTA would have to disappear
/// there and leave the bar visibly lopsided.
struct AppActionBar: View {
    /// The round button, the square button and the pill all share this so the
    /// three read as one object rather than three that happen to be adjacent.
    private static let barHeight: CGFloat = 58
    private static let bottomClearance: CGFloat = 10

    /// Height scrollable screens reserve. See the note in `appCanvas()`.
    static let contentHeight: CGFloat = barHeight + 12

    let selection: AppTab
    let onSelect: (AppTab) -> Void
    let onCompose: () -> Void
    let onPrimary: () -> Void

    @Binding var showsPanes: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 9) {
            compose
            panesButton
            primary
        }
        .padding(.horizontal, 14)
        .padding(.bottom, Self.bottomClearance)
        .ignoresSafeArea(.container, edges: .bottom)
    }

    /// White on both schemes, which is the one place in the app a colour does
    /// not invert. In the reference it is the only pure-white object on a black
    /// screen and that is what makes it read as *the* button.
    private var compose: some View {
        Button {
            Haptics.tap()
            onCompose()
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(Color.black)
                .frame(width: Self.barHeight, height: Self.barHeight)
                .background(Circle().fill(Color.white))
        }
        .buttonStyle(PressableButtonStyle(scale: 0.92, haptic: false))
        .accessibilityLabel("Build a session")
    }

    private var panesButton: some View {
        Button {
            Haptics.tap()
            withAnimation(reduceMotion ? nil : Motion.snappy) { showsPanes.toggle() }
        } label: {
            Image(systemName: showsPanes ? "xmark" : "square.grid.2x2")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(Palette.textPrimary)
                .frame(width: Self.barHeight, height: Self.barHeight)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(Palette.cardSunken)
                )
        }
        .buttonStyle(PressableButtonStyle(scale: 0.92, haptic: false))
        .accessibilityLabel(showsPanes ? "Close panes" : "Switch pane")
        .accessibilityAddTraits(showsPanes ? [.isButton, .isSelected] : .isButton)
    }

    private var primary: some View {
        Button {
            Haptics.tap()
            onPrimary()
        } label: {
            Text("Start practice")
                .font(.appCallout.weight(.medium))
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .frame(height: Self.barHeight)
                .background(
                    Capsule(style: .continuous).fill(Palette.cardSunken)
                )
        }
        .buttonStyle(PressableButtonStyle(scale: 0.97, haptic: false))
    }
}

/// The four panes, shown above the bar when the grid button is tapped.
///
/// A row of labelled chips rather than a sheet: a sheet for four destinations
/// costs a presentation, a dismissal and a scrim, and puts the panes further
/// away than the tab bar they replaced. This is one animation and lands where
/// the thumb already is.
struct PaneSwitcher: View {
    let selection: AppTab
    let onSelect: (AppTab) -> Void

    var body: some View {
        HStack(spacing: 8) {
            ForEach(AppTab.allCases) { item in
                let active = item == selection
                Button {
                    onSelect(item)
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: active ? item.symbol : item.outlineSymbol)
                            .font(.system(size: 19, weight: active ? .semibold : .light))
                        Text(item.title)
                            .font(.appCaption)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .foregroundStyle(active ? Palette.textPrimary : Palette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 64)
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(active ? Palette.cardRaised : Palette.card)
                    )
                }
                .buttonStyle(PressableButtonStyle(scale: 0.95, haptic: false))
                .accessibilityAddTraits(active ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(.horizontal, 14)
    }
}

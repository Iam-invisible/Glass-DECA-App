//
//  RootView.swift
//  LCVI DECA Study App
//
//  App shell: onboarding gate, the three-pane tab bar, celebration overlays.
//
//  Three panes — Study, Progress, Settings — because the app has three jobs:
//  do the work, see how it's going, manage the machine. Mock Exams and
//  Roleplay kept their entire screens; they are pushed from Study's tiles
//  rather than owning tabs, which turns six cramped bar targets into three
//  comfortable ones.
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
        // Pinned here rather than inside each screen so it does not scroll
        // away — the point of a HUD is that the number is always there.
        //
        // It clears the screen titles on all three: Study and Progress open on
        // a short event tag and put the long title beneath it, and Shop's title
        // is one word. This comment used to claim every root header carried an
        // eyebrow, which stopped being true when they were removed and is true
        // again for a different reason.
        //
        // Settings is excluded: nothing there earns coins, and a balance
        // following you into the preferences screen reads as a nag.
        .overlay(alignment: .topTrailing) {
            if tab != .settings {
                Button {
                        Haptics.tap()
                        showCoinGuide = true
                    } label: {
                        CoinBadge(coins: store.settings.coins)
                    }
                .buttonStyle(PressableButtonStyle(scale: 0.94, haptic: false))
                .accessibilityHint("Shows how coins are earned")
                .padding(.trailing, Metrics.gutter)
                .padding(.top, 2)
                .transition(.opacity)
            }
        }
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

// MARK: - Custom tab bar

/// A floating tab bar: a solid rounded pill, detached from the screen edges.
///
/// It used to be translucent — `glassEffect` on iOS 26, `.ultraThinMaterial`
/// below it — so the bar refracted whatever scrolled underneath. Both went with
/// the monochrome palette, and the reason is not only that the reference's bar
/// is opaque. A translucent bar takes its colour from the content behind it, so
/// on a near-white page it is near-white and on a dark image it is dark; that
/// is a bar with no fixed relationship to the surface it floats on, which is
/// exactly what a neutral two-tone palette cannot absorb. Solid also retires
/// the last iOS 16 / iOS 26 divergence in the app's own chrome.
struct AppTabBar: View {
    /// 56 → 66, measured off the reference rather than guessed. Its bar is
    /// 175px tall on a frame where the phone's own screen gives ~2.65 px/pt,
    /// and its glyphs run 39% of that height — both of which the old 56pt bar
    /// with 20pt icons undershot badly. The icons are the tab bar's only
    /// content; making them small to make the bar small got the ratio wrong in
    /// both directions at once.
    private static let capsuleHeight: CGFloat = 66
    /// Not a true capsule (which would be 33 at this height). The reference's
    /// bar is a squircle a few points shy of fully round, and the difference is
    /// visible at this size — a full capsule reads as a pill control, this
    /// reads as a surface.
    private static let barRadius: CGFloat = 28
    /// 39% of the bar height, from the reference.
    private static let glyphSize: CGFloat = 26

    /// Clearance measured from the **physical** bottom edge, not from the safe
    /// area — which is why the bar ignores the bottom inset below.
    ///
    /// It used to float 10pt above the safe-area bottom. On a home-indicator
    /// phone that inset is 34pt, so the bar actually sat 44pt off the edge with
    /// a band of dead space underneath it that no content could use. Measuring
    /// from the edge instead drops it to 16pt there. On a device with no
    /// indicator — iPhone 8 — the inset is 0, so the bar moves *up* by 6pt
    /// rather than down; that is the cost of one constant serving both, and
    /// 16pt is a normal resting place for a floating bar either way.
    ///
    /// The home indicator is the thing this number is negotiating with. It is a
    /// 5pt bar sitting about 8pt off the bottom, so it occupies roughly 8–13pt,
    /// and the system draws it *over* app content rather than under it:
    ///
    ///   20  clear gap above the indicator
    ///   16  3pt gap — where this sat before
    ///   14  the last value that clears it at all
    ///   10  indicator's top ~3pt crosses the capsule's bottom edge
    ///    8  indicator sits inside the capsule's lower edge
    ///
    /// 10 is chosen deliberately over 14: 14 buys 2pt, which is not a visible
    /// change, and the bar reading as too high is the actual complaint. The
    /// cost is that the indicator grazes the capsule instead of floating below
    /// it — worth an eye on device, and one number to move either way.
    private static let bottomClearance: CGFloat = 10

    /// Height scrollable screens reserve, still measured from the safe-area
    /// bottom. Deliberately left at the old value: content is *meant* to flow
    /// under the translucent capsule, so this only has to keep the last row
    /// reachable, and it is now conservative on indicator phones rather than
    /// tight. Re-deriving it per device would mean reading the safe-area inset,
    /// which would put a second GeometryReader around `main` — exactly the
    /// coordinate-space mix-up that put the guide's spotlight in the wrong
    /// place once already.
    static let contentHeight: CGFloat = capsuleHeight + 10

    let selection: AppTab
    let onSelect: (AppTab) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { item in
                tabButton(item)
            }
        }
        .padding(.horizontal, 8)
        .frame(height: Self.capsuleHeight)
        .background(
            RoundedRectangle(cornerRadius: Self.barRadius, style: .continuous)
                .fill(Palette.card)
                .shadow(color: Palette.shadow.opacity(0.10), radius: 20, y: 8)
        )
        .padding(.horizontal, 14)
        .padding(.bottom, Self.bottomClearance)
        .ignoresSafeArea(.container, edges: .bottom)
    }

    private func tabButton(_ item: AppTab) -> some View {
        Button {
            onSelect(item)
        } label: {
            // Icon only, and the selected state is the glyph itself — solid
            // against outline, at full text colour against mid grey.
            //
            // The inactive weight is `.light`, not `.regular`. The reference's
            // unselected glyphs are drawn strokes with rounded caps and a lot of
            // air inside them; at `.regular` an SF outline is closer to a
            // filled shape with a hole in it, and the bar reads as four heavy
            // marks rather than one solid one and three quiet ones.
            //
            // Grey is `textSecondary` (#818181), which is what the reference's
            // inactive strokes actually measure — `textTertiary` was too faint
            // to read as a control at all.
            //
            // There used to be a tinted capsule travelling behind the selected
            // icon on a `matchedGeometryEffect`. It went with the accent: on a
            // monochrome bar a soft-tinted pill is the one coloured object in
            // the chrome, and it was doing a job the fill state already does.
            // VoiceOver still gets the title and the selected trait.
            Image(systemName: selection == item ? item.symbol : item.outlineSymbol)
                .font(.system(size: Self.glyphSize,
                              weight: selection == item ? .semibold : .light))
                .scaleEffect(selection == item && !reduceMotion ? 1.08 : 1)
                .foregroundStyle(selection == item ? Palette.textPrimary : Palette.textSecondary)
                .frame(maxWidth: .infinity)
                .frame(height: Self.capsuleHeight - 12)
                .contentShape(Rectangle())
                .animation(reduceMotion ? nil : Motion.pop, value: selection)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.accessibilityTitle)
        .accessibilityAddTraits(selection == item ? [.isSelected, .isButton] : .isButton)
    }
}

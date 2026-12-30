//
//  RootView.swift
//  LCVI DECA Study App
//
//  App shell: onboarding gate, the floating action bar, celebration overlays.
//
//  Two panes, Today and You, in one floating pill, with the concept cards
//  between them. The Shop, Settings and the wallet are pushed from You.
//

import SwiftUI

enum AppTab: Int, CaseIterable, Identifiable {
    case study, progress

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .study:    return "Today"
        case .progress: return "You"
        }
    }

    /// The outline. The page you are on shows the filled one.
    var symbol: String {
        switch self {
        case .study:    return "sun.max"
        case .progress: return "person"
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.glassReduceMotion) private var reduceMotion

    @State private var tab: AppTab = .study
    @State private var showingConceptFeed = false
    /// +1 when moving to a tab on the right, -1 to the left. Set before the
    /// tab changes so the transition knows which way to travel.
    @State private var direction: CGFloat = 1
    /// Presented once when this launch had to preserve an unreadable store.
    @State private var recoverySheet: PersistenceRecoveryInfo?
    @State private var didOfferRecovery = false

    var body: some View {
        Group {
            if store.showIntro {
                IntroView { store.showIntro = false }
                    .transition(.opacity)
            } else if !store.settings.hasAcceptedCurrentPrivacyPolicy {
                // After the intro so its choreography is never interrupted,
                // and before onboarding because onboarding's first act has the
                // student answering a real question, which is using the app.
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
        // This is a native app, not a web page; no scroll position bars.
        // `scrollIndicators` is environment-based, so one call covers every
        // descendant scroll view, including pushed and presented screens.
        .scrollIndicators(.hidden)
        // Also through the environment, so it reaches pushed pages and covers.
        .systemTopEdgeHidden()
        // The system switch was redrawn between iOS 16 and 26. `ToggleStyle`
        // propagates through the environment, so setting it once here covers
        // every Toggle in the app, including ones written later, which is the
        // part a per-call-site fix would not survive.
        .toggleStyle(.app)
        .preferredColorScheme(store.settings.appearance.colorScheme)
        .animation(reduceMotion ? nil : Motion.gentle, value: store.settings.hasOnboarded)
        .animation(reduceMotion ? nil : Motion.gentle, value: store.showIntro)
        .onAppear {
            store.onAppear()
            offerRecoveryIfNeeded()
        }
        // Erase everything sends the student back through onboarding from
        // Settings; they should come out of it on Study, as a new student does.
        .onChange(of: store.settings.hasOnboarded) { onboarded in
            if !onboarded { tab = .study }
        }
        // The intro plays through; the recovery sheet waits for it to end.
        .onChange(of: store.showIntro) { showing in
            if !showing { offerRecoveryIfNeeded() }
        }
        .sheet(item: $recoverySheet) { recovery in
            NavigationStack {
                DataRecoveryView(info: recovery, showsDoneButton: true)
            }
        }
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
            // The page's own ground, drawn again behind the tab content.
            //
            // A screen's `appCanvas()` background ignores the safe area, but the
            // page transition puts the whole screen through a scale and a 3D
            // rotation, and a transform composites its subtree at the subtree's
            // *layout* bounds — so for the length of every tab change the
            // full-bleed ground is clipped back to the safe area and whatever
            // sits behind it is what shows at the edges. A flat `Palette.canvas`
            // is pure black in dark mode, so that read as a bar across the top:
            // measured mid-transition, the top strip fell from 20.7 to 9.6 and
            // the leading edge from 16.8 to 7.2.
            //
            // Drawing the real ground here costs nothing visually, because
            // `AmbientTexture` fills `Palette.canvas` opaquely before its pools.
            // A screen's own copy hides this one completely wherever it reaches,
            // and this one only shows in the gap the transform opens.
            AmbientTexture()

            ZStack {
                content
                    .id(tab)
                    .transition(pageTransition)
            }
            .environment(\.bottomBarInset, AppTabBar.contentHeight)

            PushAwareTabBar(selection: tab, onSelect: select) {
                Haptics.select()
                showingConceptFeed = true
            }
        }
        // Kept off the intro, the privacy gate and onboarding by living on
        // `main`, and applied before the overlays below so the tour, the
        // profile and What's new all draw over it.
        .bunnyLayer()
        .asksForRating()
        // The middle of the tab bar. A cover rather than a pane, so a card
        // keeps the whole height of the screen, as a reel does.
        .fullScreenCover(isPresented: $showingConceptFeed) {
            ConceptFeedView().environmentObject(store)
        }
        // Cover the full app, including the tab bar.
        .overlay {
            if store.showCoinGuide {
                CoinGuideOverlay(coins: store.settings.coins) { store.showCoinGuide = false }
                    .transition(.opacity)
            }
            if store.showProfile {
                ProfileOverlay { store.showProfile = false }
                    .transition(.opacity)
            }
            if store.showWhatsNew {
                WhatsNewOverlay(startsWithList: store.whatsNewFromSettings,
                                onTour: {
                                    closeWhatsNew()
                                    // Study has to be the page the guide finds
                                    // its anchors on; give the tab change a beat.
                                    store.requestedTab = .study
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                        store.showGuide = true
                                    }
                                },
                                onClose: closeWhatsNew)
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : Motion.quick, value: store.showCoinGuide)
        .animation(reduceMotion ? nil : Motion.quick, value: store.showProfile)
        .animation(reduceMotion ? nil : Motion.gentle, value: store.showWhatsNew)
        // After an update, ask once. `main` only mounts past the intro, the
        // privacy gate and onboarding, so this never lands on any of them, and
        // the pause lets the Study screen finish its entrance first.
        .onAppear { offerWhatsNew(after: 1.2) }
        // A launch straight into a session, from a widget or a quick tap, holds
        // the question back under the cover. It is asked once the cover has
        // gone, after the coins have landed in the wallet.
        .onChange(of: store.fullScreenLayers) { layers in
            if layers == 0 { offerWhatsNew(after: 1.8) }
        }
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
            // spotlight draws in, including under the status bar and
            // around the floating tab bar.
            .ignoresSafeArea()
        }
        .animation(reduceMotion ? nil : Motion.gentle, value: store.showGuide)
        // Resolve the wallet and coin origins in one coordinate space. Keep the
        // full-screen overlay above the tab bar but outside hit testing.
        .overlayPreferenceValue(CoinWalletAnchorKey.self) { anchor in
            GeometryReader { proxy in
                CoinCollectHost(anchor: anchor, proxy: proxy)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
    }

    private func closeWhatsNew() {
        store.settings.seenWhatsNewVersion = WhatsNew.version
        store.showWhatsNew = false
    }

    /// Asks about the update if it is still owed and nothing else holds the
    /// screen when the pause ends: a session cover, the tour or the profile.
    private func offerWhatsNew(after delay: Double) {
        guard store.settings.hasUnseenWhatsNew else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            guard store.settings.hasUnseenWhatsNew, !store.showWhatsNew,
                  !store.showGuide, !store.showProfile, !store.showCoinGuide,
                  store.fullScreenLayers == 0 else { return }
            store.whatsNewFromSettings = false
            store.showWhatsNew = true
        }
    }

    /// Offers the recovery screen once, after the intro, when this launch had
    /// to set an unreadable store aside.
    private func offerRecoveryIfNeeded() {
        guard !store.showIntro, !didOfferRecovery,
              let recovery = store.persistence.recoveryInfo,
              recovery.createdThisLaunch else { return }
        didOfferRecovery = true
        recoverySheet = recovery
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
        }
    }
}

// MARK: - Floating tab bar

/// The bar, out of the way while a page is pushed over the tab.
private struct PushAwareTabBar: View {
    let selection: AppTab
    let onSelect: (AppTab) -> Void
    let onConcepts: () -> Void
    @ObservedObject private var pages = PushedPages.shared
    @Environment(\.glassReduceMotion) private var reduceMotion

    var body: some View {
        AppTabBar(selection: selection, onSelect: onSelect, onConcepts: onConcepts)
            .guideAnchor(.tabBar)
            .offset(y: pages.isPushed ? 180 : 0)
            .animation(reduceMotion ? nil : Motion.gentle, value: pages.isPushed)
            .accessibilityHidden(pages.isPushed)
    }
}

/// One pill with three places, each an icon over its name. The page you are on
/// is a filled pill. Concepts opens the cards over everything, so it is never
/// that page, and its icon sits on a small plate of the app's blue instead.
struct AppTabBar: View {
    private static let itemHeight: CGFloat = 58
    private static let iconHeight: CGFloat = 27
    private static let padding: CGFloat = 5
    /// Clears the home indicator while the bar ignores the bottom safe area.
    private static let bottomClearance: CGFloat = 24

    /// Height scrollable screens reserve, past the fade behind the bar.
    static let contentHeight: CGFloat = itemHeight + padding * 2 + 26

    let selection: AppTab
    let onSelect: (AppTab) -> Void
    let onConcepts: () -> Void
    @Environment(\.glassReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            tabButton(.study)
            conceptsButton
                .accessibilityHint("Opens short concept cards to swipe through")
            tabButton(.progress)
        }
        // One pill behind all three, so it slides between Today and You.
        .background(alignment: .leading) {
            GeometryReader { geo in
                Capsule(style: .continuous)
                    .fill(Palette.textPrimary)
                    .frame(width: geo.size.width / 3)
                    .offset(x: selection == .study ? 0 : geo.size.width * 2 / 3)
                    .animation(reduceMotion ? nil : Motion.gentle, value: selection)
            }
            .accessibilityHidden(true)
        }
        .padding(Self.padding)
        .background {
            Capsule(style: .continuous)
                .fill(Palette.card)
                .shadow(color: Palette.shadow.opacity(0.18), radius: 17, y: 10)
                .overlay(Capsule(style: .continuous).strokeBorder(Palette.stroke, lineWidth: 1))
        }
        .padding(.horizontal, 24)
        .padding(.bottom, Self.bottomClearance)
        // The page fades out before it reaches the bar.
        .background(alignment: .bottom) {
            LinearGradient(stops: [.init(color: Palette.canvas.opacity(0), location: 0),
                                   .init(color: Palette.canvas, location: 0.6)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: Self.itemHeight + Self.bottomClearance + 60)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .ignoresSafeArea(.container, edges: .bottom)
        // The bar has a fixed height. Past this size, holding a finger on an
        // item shows it large in the middle of the screen.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private func tabButton(_ tab: AppTab) -> some View {
        let isOn = selection == tab
        return Button { onSelect(tab) } label: {
            item(tab.title) {
                Image(systemName: isOn ? tab.symbol + ".fill" : tab.symbol)
                    .font(.system(size: 19, weight: .semibold))
            }
            .foregroundStyle(isOn ? Palette.canvas : Palette.textSecondary)
            .animation(reduceMotion ? nil : Motion.snappy, value: isOn)
        }
        .buttonStyle(PressableButtonStyle(scale: 0.95, haptic: false))
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isOn ? [.isSelected, .isButton] : .isButton)
        .accessibilityShowsLargeContentViewer {
            Label(tab.title, systemImage: tab.symbol)
        }
    }

    private var conceptsButton: some View {
        Button(action: onConcepts) {
            item("Concepts") {
                Image(systemName: "rectangle.stack.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: Self.iconHeight)
                    .background(Capsule(style: .continuous)
                        .fill(Palette.cobaltGradient))
            }
            .foregroundStyle(Palette.textPrimary)
        }
        .buttonStyle(PressableButtonStyle(scale: 0.95, haptic: false))
        .accessibilityLabel("Concepts")
        .accessibilityShowsLargeContentViewer {
            Label("Concepts", systemImage: "rectangle.stack.fill")
        }
    }

    private func item<Icon: View>(_ title: String, @ViewBuilder icon: () -> Icon) -> some View {
        VStack(spacing: 2) {
            icon()
                .frame(height: Self.iconHeight)
                .decorative()
            Text(title)
                .font(.appCaptionBold)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.itemHeight)
        .contentShape(Capsule())
    }
}

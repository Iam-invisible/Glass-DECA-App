//
//  RootView.swift
//  LCVI DECA Study App
//
//  App shell: onboarding gate, the floating action bar, celebration overlays.
//
//  Four panes (Study, Progress, Shop, Settings) in one floating pill, with
//  the concept feed's button raised in the middle of it. Mock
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
    @Environment(\.glassReduceMotion) private var reduceMotion

    @State private var tab: AppTab = .study
    @State private var showingConceptFeed = false
    /// +1 when moving to a tab on the right, -1 to the left. Set before the
    /// tab changes so the transition knows which way to travel.
    @State private var direction: CGFloat = 1
    /// True once any screen's content has moved under the status bar.
    @State private var scrolled = false
    /// The latest scroll reading, kept in a box so storing it on every frame of
    /// every scroll does not re-evaluate the root. Only `scrolled` is state.
    @State private var reading = ScrollReading()
    /// True from a tab tap until the page animation has settled. See `select`.
    @State private var switchingTab = false
    @State private var switchToken = 0
    /// True while a screen that is not a root tab is mounted. Those are all
    /// pushed and all carry a native navigation bar, which does the scrim's
    /// job for it — and sits exactly where the scrim would paint over it.
    @State private var navigationBarShowing = false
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
        // Read the status-bar inset before child views ignore the safe area.
        // The full-bleed intro does not need a scrim.
        .overlay(alignment: .top) {
            if !store.showIntro {
                StatusBarScrim(isActive: scrolled && !navigationBarShowing && !modalShowing)
            }
        }
        .onPreferenceChange(ScrollOffsetKey.self) { offset in
            // Kept as a `Bool` rather than storing the offset in state: this
            // fires every frame of every scroll, and re-evaluating the whole
            // root for each one is not something to hand an iPhone 8.
            reading.offset = offset ?? 0
            // Nothing read during a tab change is trusted. See `select`.
            guard !switchingTab else { return }
            updateScrim()
        }
        .onPreferenceChange(ScreenChromeKey.self) { tally in
            let now = tally.showsNavigationBar
            if now != navigationBarShowing { navigationBarShowing = now }
        }
        // This is a native app, not a web page; no scroll position bars.
        // `scrollIndicators` is environment-based, so one call covers every
        // descendant scroll view, including pushed and presented screens.
        .scrollIndicators(.hidden)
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
            GrainOverlay()

            ZStack {
                content
                    .id(tab)
                    .transition(pageTransition)
            }
            .environment(\.bottomBarInset, AppTabBar.contentHeight)

            AppTabBar(selection: tab, onSelect: select) { showingConceptFeed = true }
                .guideAnchor(.tabBar)
        }
        // Kept off the intro, the privacy gate and onboarding by living on
        // `main`, and applied before the overlays below so the tour, the
        // profile and What's new all draw over it.
        .bunnyLayer()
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

    /// Something drawn over the whole app. The scrim is drawn above all of
    /// them, so it stands down while one is up rather than lie across its dim.
    private var modalShowing: Bool {
        store.showCoinGuide || store.showGuide || store.showProfile || store.showWhatsNew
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

        // The scrim stands down for the whole page change and decides again
        // once the new page has settled. It is a solid slab of canvas drawn
        // above everything, grain included, so in dark mode any moment it
        // lights reads as a black bar across the Dynamic Island.
        //
        // Taking the maximum offset (see `ScrollOffsetKey`) protects this only
        // once the new page has reported. For the frame before it does, the
        // page being left is the only reading there is, and if it was scrolled
        // the scrim lit for that frame and then faded over 0.22s: a bar that
        // appears and goes away. Ignoring every reading until the animation
        // has settled covers that frame and anything else a page does while it
        // is still arriving, without having to know which of them it was.
        scrolled = false
        switchingTab = true
        switchToken += 1
        let token = switchToken
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0.2 : 0.6)) {
            // A second tap inside the window owns the next decision.
            guard token == switchToken else { return }
            switchingTab = false
            updateScrim()
        }

        withAnimation(reduceMotion ? .easeOut(duration: 0.16) : Motion.page) {
            tab = item
        }
    }

    /// A couple of points of slack: rubber-banding and rounding both wobble
    /// the offset at rest, and a scrim that flickers on a stationary screen is
    /// worse than one that is always on.
    private func updateScrim() {
        let now = reading.offset < -3
        if now != scrolled { scrolled = now }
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

/// The root's last scroll reading. A class so writing it is not a state change.
final class ScrollReading {
    var offset: CGFloat = 0
}

// MARK: - Floating tab bar

/// Floating four-tab bar using familiar SF Symbols, with the concept feed's
/// button in the middle. That button is not a tab: it opens the feed full
/// screen, so it is drawn differently from the four it sits between.
struct AppTabBar: View {
    /// Geometry tuned for a 393-point-wide phone and scaled by layout.
    private static let barHeight: CGFloat = 66
    /// 34 when the bar held four. Five glyphs at 34 left 27pt between them on
    /// an iPhone 8 and read as crowded; 27 with the wider bar below leaves 38.
    private static let glyphSize: CGFloat = 27
    /// Not a true capsule (35 at this height). A few points shy reads as a
    /// surface; fully round reads as a pill control.
    private static let barRadius: CGFloat = 30
    /// Clears the home indicator while the bar ignores the bottom safe area.
    private static let bottomClearance: CGFloat = 19
    /// 30 when the bar held four. 18 gives each of the five slots 65pt on an
    /// iPhone 8, against 61 at 30.
    private static let sideInset: CGFloat = 18

    /// Height scrollable screens reserve. See the note in `appCanvas()`.
    /// Clears the fade behind the bar too, so a screen scrolled to its end
    /// does not leave its last line in the fade.
    static let contentHeight: CGFloat = barHeight + 30

    let selection: AppTab
    let onSelect: (AppTab) -> Void
    let onConcepts: () -> Void
    @Environment(\.glassReduceMotion) private var reduceMotion
    @Environment(\.glassReduceTransparency) private var reduceTransparency

    var body: some View {
        HStack(spacing: 0) {
            tabButton(.study)
            tabButton(.progress)
            conceptsButton
            tabButton(.shop)
            tabButton(.settings)
        }
        .padding(.horizontal, 8)
        .frame(height: Self.barHeight)
        .background(
            RoundedRectangle(cornerRadius: Self.barRadius, style: .continuous)
                .fill(Palette.card)
                .shadow(color: Palette.shadow.opacity(0.22), radius: 22, y: 8)
        )
        .metalRim(cornerRadius: Self.barRadius, strength: 0.18)
        // A blurred glow in the accent round the bar, so it reads as its own
        // layer floating over the page rather than as one more card on it.
        // A background, so it costs no layout and cannot widen the bar (§8.71).
        .background {
            if !reduceTransparency {
                RoundedRectangle(cornerRadius: Self.barRadius, style: .continuous)
                    .fill(Palette.accent)
                    .padding(-4)
                    .blur(radius: 18)
                    .opacity(0.4)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, Self.sideInset)
        .padding(.bottom, Self.bottomClearance)
        // The page fades out before it reaches the bar, so cards no longer
        // run into it at the bottom of the screen.
        .background(alignment: .bottom) {
            // Solid by the bar's top edge: at 0.92 a line of text still showed
            // through in the gap under the bar.
            LinearGradient(stops: [.init(color: Palette.canvas.opacity(0), location: 0),
                                   .init(color: Palette.canvas.opacity(0.85), location: 0.35),
                                   .init(color: Palette.canvas, location: 0.6)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: Self.barHeight + Self.bottomClearance + 56)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .ignoresSafeArea(.container, edges: .bottom)
    }

    private func tabButton(_ item: AppTab) -> some View {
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

    /// The concept feed, highlighted the way a reel app marks its middle
    /// button: a filled plate in the accent with a turning metal edge, where
    /// the tabs either side are bare glyphs. Page ink on the filled accent is
    /// the pairing §5a measured for every filled button.
    private var conceptsButton: some View {
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        return Button(action: onConcepts) {
            Image(systemName: "play.rectangle.on.rectangle.fill")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(Palette.canvas)
                .frame(width: 52, height: 38)
                .background(shape.fill(Palette.accent))
                .overlay(RotatingMetalBorder(shape: shape, lineWidth: 2.5))
                .metalRim(cornerRadius: 13, strength: 0.3)
                .shadow(color: Palette.accent.opacity(0.35), radius: 10, y: 4)
                .frame(maxWidth: .infinity)
                .frame(height: Self.barHeight - 8)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle(scale: 0.9))
        .accessibilityLabel("Swipe through concepts")
        .accessibilityHint("Opens short concept cards to swipe through")
    }

    /// Active tabs use the high-contrast glyph metal; inactive tabs use outlines.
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

/// Press state for a tab glyph.
private struct TabGlyphPressStyle: ButtonStyle {
    @Environment(\.glassReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed && !reduceMotion
        return configuration.label
            .background {
                Circle()
                    .fill(Palette.cardSunken)
                    .frame(width: 46, height: 46)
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

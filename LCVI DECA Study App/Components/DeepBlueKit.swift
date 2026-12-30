//
//  DeepBlueKit.swift
//  LCVI DECA Study App
//
//  The shared pieces every screen is built from: the blue at the top of a
//  page, the figure set in two tones on it, the deck of cards, the tiles and
//  lists underneath, and the band that carries a pushed page's title.
//

import SwiftUI
import UIKit

// MARK: - The blue

/// Dark under the clock, bright at the foot, with a soft glow on the right.
struct HeroBackground: View {
    /// The gradient ends a little brighter on a page that is blue throughout.
    var fullPage = false

    var body: some View {
        (fullPage ? Palette.heroFullGradient : Palette.heroGradient)
            .overlay {
                EllipticalGradient(colors: [Palette.heroGlow.opacity(0.42), Palette.heroGlow.opacity(0)],
                                   center: UnitPoint(x: 0.88, y: 0.34),
                                   startRadiusFraction: 0,
                                   endRadiusFraction: 0.6)
            }
            .accessibilityHidden(true)
    }
}

/// True while the blue is under the clock, which is what decides whether the
/// clock is drawn in white and whether the scrim is needed.
enum HeroUnderStatusKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

extension View {
    /// Sets this content on the blue at the top of a scrolling page. The blue
    /// reaches up behind the clock and past it, so pulling the page down never
    /// shows the page colour above it.
    func blueHero(bottom: CGFloat = 16) -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, bottom)
            .background {
                GeometryReader { geo in
                    let above: CGFloat = 62
                    let bounce: CGFloat = 700
                    ZStack(alignment: .bottom) {
                        Palette.heroTop
                        HeroBackground().frame(height: geo.size.height + above)
                    }
                    .frame(width: geo.size.width, height: geo.size.height + bounce)
                    .clipShape(RoundedRectangle(cornerRadius: Metrics.heroRadius, style: .continuous))
                    .offset(y: -bounce)
                    .preference(key: HeroUnderStatusKey.self,
                                value: geo.frame(in: .global).maxY > 44)
                }
                .accessibilityHidden(true)
            }
    }
}

// MARK: - The clock's colour

/// Draws the clock in white while a page is blue behind it. SwiftUI only lets
/// a whole screen be light or dark, so a clear window above the app answers
/// the question instead. It takes no touches and holds nothing to read out.
@MainActor
enum StatusBarInk {
    private static var pages: [(id: UUID, light: Bool)] = []
    private static var window: UIWindow?

    static func set(_ id: UUID, light: Bool) {
        if let i = pages.firstIndex(where: { $0.id == id }) {
            guard pages[i].light != light else { return }
            pages[i].light = light
        } else {
            pages.append((id, light))
        }
        apply()
    }

    static func remove(_ id: UUID) {
        pages.removeAll { $0.id == id }
        apply()
    }

    private static func apply() {
        guard let page = pages.last else {
            window?.isHidden = true
            window = nil
            return
        }
        if window == nil {
            guard let scene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first(where: { $0.activationState != .unattached }) else { return }
            let new = UIWindow(windowScene: scene)
            new.windowLevel = .normal + 1
            new.isUserInteractionEnabled = false
            new.backgroundColor = .clear
            new.rootViewController = StatusBarInkController()
            new.isHidden = false
            window = new
        }
        guard let controller = window?.rootViewController as? StatusBarInkController else { return }
        controller.light = page.light
        controller.setNeedsStatusBarAppearanceUpdate()
    }
}

private final class StatusBarInkController: UIViewController {
    var light = true
    override var preferredStatusBarStyle: UIStatusBarStyle { light ? .lightContent : .darkContent }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        view.accessibilityElementsHidden = true
    }
}

private struct StatusInkModifier: ViewModifier {
    let overBlue: Bool
    @Environment(\.colorScheme) private var scheme
    @State private var id = UUID()

    func body(content: Content) -> some View {
        let light = overBlue || scheme == .dark
        content
            .onAppear { StatusBarInk.set(id, light: light) }
            .onDisappear { StatusBarInk.remove(id) }
            .onChange(of: light) { StatusBarInk.set(id, light: $0) }
    }
}

extension View {
    /// The clock is white while this page is on screen and `overBlue` holds.
    func statusInk(overBlue: Bool) -> some View {
        modifier(StatusInkModifier(overBlue: overBlue))
    }
}

// MARK: - Pages without the system bar

/// Set by a page that keeps a blue band above its content for good.
private struct BlueBandKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    var hasBlueBand: Bool {
        get { self[BlueBandKey.self] }
        set { self[BlueBandKey.self] = newValue }
    }
}

/// Keeps the swipe back from the left edge, which iOS turns off with the bar.
private struct SwipeBack: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController {
        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            view.isUserInteractionEnabled = false
            guard let gesture = navigationController?.interactivePopGestureRecognizer else { return }
            gesture.delegate = Gate.shared
            gesture.isEnabled = true
        }
    }

    /// Outlives every page. A gesture left with no delegate at the first page
    /// of a stack locks the whole stack up when it is swiped.
    private final class Gate: NSObject, UIGestureRecognizerDelegate {
        static let shared = Gate()
        func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            guard let stack = gesture.view?.next as? UINavigationController else { return false }
            return stack.viewControllers.count > 1 && stack.transitionCoordinator == nil
        }
    }
}

extension View {
    /// A pushed page that draws its own way back.
    fileprivate func pushedChrome() -> some View {
        toolbar(.hidden, for: .navigationBar)
            .navigationBarBackButtonHidden(true)
            .background(SwipeBack().frame(width: 0, height: 0).accessibilityHidden(true))
            .environment(\.bottomBarInset, 0)
            .modifier(PushedPageMarker())
    }
}

/// The title band of a page that is mostly a list or a form.
struct BlueBand<Trailing: View>: View {
    let title: String
    /// Nil on a page that cannot go back from here.
    var symbol: String? = "chevron.left"
    var label = "Back"
    let close: () -> Void
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 12) {
            if let symbol {
                RoundButton(symbol: symbol, label: label, ink: .white, fill: .white.opacity(0.16), action: close)
            }
            Text(title)
                .font(.appTitle)
                .tracking(-0.6)
                .foregroundStyle(.white)
                .axLineLimit(2, accessibility: 4)
                .axScale(0.75)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            trailing()
        }
        .frame(minHeight: 46)
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .padding(.bottom, 16)
        .background {
            HeroBackground()
                .clipShape(BottomRounded(radius: 28))
                .ignoresSafeArea(edges: .top)
        }
    }
}

/// A rectangle with only its lower corners rounded.
struct BottomRounded: Shape {
    var radius: CGFloat
    func path(in rect: CGRect) -> Path {
        Path(UIBezierPath(roundedRect: rect, byRoundingCorners: [.bottomLeft, .bottomRight],
                          cornerRadii: CGSize(width: radius, height: radius)).cgPath)
    }
}

private struct BluePage<Trailing: View>: ViewModifier {
    let title: String
    let symbol: String?
    let label: String
    let onClose: (() -> Void)?
    @ViewBuilder var trailing: () -> Trailing
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        content
            .environment(\.hasBlueBand, true)
            .safeAreaInset(edge: .top, spacing: 0) {
                BlueBand(title: title, symbol: symbol, label: label,
                         close: { if let onClose { onClose() } else { dismiss() } },
                         trailing: trailing)
            }
            .pushedChrome()
    }
}

extension View {
    /// Titles a pushed page with a blue band and a way back, in place of the
    /// system's bar.
    func bluePage<Trailing: View>(_ title: String,
                                  symbol: String? = "chevron.left",
                                  label: String = "Back",
                                  onClose: (() -> Void)? = nil,
                                  @ViewBuilder trailing: @escaping () -> Trailing) -> some View {
        modifier(BluePage(title: title, symbol: symbol, label: label, onClose: onClose, trailing: trailing))
    }

    func bluePage(_ title: String,
                  symbol: String? = "chevron.left",
                  label: String = "Back",
                  onClose: (() -> Void)? = nil) -> some View {
        bluePage(title, symbol: symbol, label: label, onClose: onClose) { EmptyView() }
    }

    /// The buttons over a page whose blue scrolls away. They stay put, white
    /// on the blue and in ink once a list is behind them.
    func pinnedBar<Trailing: View>(symbol: String = "chevron.left",
                                   label: String = "Back",
                                   onClose: (() -> Void)? = nil,
                                   @ViewBuilder trailing: @escaping () -> Trailing) -> some View {
        modifier(PinnedBar(symbol: symbol, label: label, onClose: onClose, trailing: trailing))
    }

    func pinnedBar(symbol: String = "chevron.left",
                   label: String = "Back",
                   onClose: (() -> Void)? = nil) -> some View {
        pinnedBar(symbol: symbol, label: label, onClose: onClose) { EmptyView() }
    }
}

private struct PinnedBar<Trailing: View>: ViewModifier {
    let symbol: String
    let label: String
    let onClose: (() -> Void)?
    @ViewBuilder var trailing: () -> Trailing
    @Environment(\.dismiss) private var dismiss
    @State private var overBlue = true

    /// The room a hero leaves at its top for these buttons.
    func body(content: Content) -> some View {
        content
            .onPreferenceChange(HeroUnderStatusKey.self) { overBlue = $0 }
            .overlay(alignment: .top) {
                HStack {
                    RoundButton(symbol: symbol, label: label,
                                ink: overBlue ? .white : Palette.textPrimary,
                                fill: overBlue ? .white.opacity(0.16) : Palette.card) {
                        if let onClose { onClose() } else { dismiss() }
                    }
                    Spacer(minLength: 0)
                    if overBlue { trailing() }
                }
                .padding(.horizontal, 18)
                .padding(.top, 6)
            }
            .pushedChrome()
    }
}

/// What a hero under a `pinnedBar` leaves clear at its top.
let pinnedBarHeight: CGFloat = 70

/// What a card over the page dims the page with: the dark end of the blue.
/// Tapping it closes the card. Solid when Reduce Transparency is on.
struct ModalDim: View {
    let reduceTransparency: Bool
    let close: () -> Void

    var body: some View {
        Palette.heroTop.opacity(reduceTransparency ? 1 : 0.62)
            .ignoresSafeArea()
            .onTapGesture(perform: close)
            .accessibilityLabel("Close")
            .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Figures

/// A large number with its unit in a quieter tone: 7/10, 74%, 23 days.
struct TwoTone: View {
    let value: String
    var unit = ""
    var size: CGFloat = 40
    var ink: Color = Palette.textPrimary
    var quiet: Color = Palette.textTertiary
    var weight: Font.Weight = .medium
    /// Rolls the digits when the value changes, for a figure a control sets.
    var rolls = false
    @Environment(\.glassReduceMotion) private var reduceMotion

    /// A word is set small; a mark or a second number keeps the figure's size.
    private var unitSize: CGFloat {
        unit.contains(where: \.isLetter) ? min(24, size * 0.5) : size
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            if rolls {
                Text(value).foregroundStyle(ink)
                    .contentTransition(.numericText())
                    .animation(reduceMotion ? nil : Motion.snappy, value: value)
            } else {
                Text(value).foregroundStyle(ink)
            }
            Text(unit)
                .font(.appSans(unitSize, weight: weight))
                .tracking(unitSize < size ? -0.3 : -size * 0.045)
                .foregroundStyle(quiet)
                .padding(.leading, unitSize < size ? 5 : 0)
        }
        .font(.appSans(size, weight: weight))
        .tracking(-size * 0.045)
        .lineLimit(1)
        .minimumScaleFactor(0.55)
        .accessibilityElement(children: .combine)
    }
}

extension TwoTone {
    /// On the blue.
    static func hero(_ value: String, _ unit: String = "", size: CGFloat = 72, rolls: Bool = false) -> TwoTone {
        TwoTone(value: value, unit: unit, size: size, ink: .white, quiet: Palette.heroQuiet, weight: .regular, rolls: rolls)
    }
}

/// A `TwoTone` on the blue that counts to its value. `Animatable`, or it
/// would jump to the end (§8.10).
struct CountingFigure: View, Animatable {
    var value: Double
    let unit: String
    var size: CGFloat = 72

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View { TwoTone.hero(Int(value.rounded()).formatted(), unit, size: size) }
}

extension String {
    /// "break-even" to "Break-even", and "CRM" left alone. `capitalized` would
    /// give "Crm".
    var sentenceCased: String { prefix(1).uppercased() + dropFirst() }
}

/// The small line over a large figure at the top of a page.
struct HeroLabel: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text)
            .font(.appBodyMedium)
            .foregroundStyle(.white)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Chips

struct BlueChip: View {
    let text: String
    var symbol: String? = nil
    /// Draws the coin in front, for a figure in coins on the blue.
    var isCoins = false
    /// Nil sits the chip on the blue.
    var ink: Color? = nil
    var fill: Color? = nil

    var body: some View {
        HStack(spacing: 5) {
            if isCoins {
                CoinFace(size: 18, onBlue: true).padding(.leading, -4)
            } else if let symbol {
                Image(systemName: symbol).font(.system(size: 12, weight: .semibold)).decorative()
            }
            Text(text)
                .font(.appFootnote.weight(.medium))
                .axLineLimit(1)
        }
        .foregroundStyle(ink ?? .white)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Capsule(style: .continuous).fill(fill ?? .white.opacity(0.16)))
    }
}

/// How a topic is going, in a word. Amber rather than red below the middle,
/// because a topic to work on is not a wrong answer.
struct StandingChip: View {
    /// 0...1.
    let score: Double

    private var look: (String, Color, Color) {
        switch score {
        case 0.8...:     return ("Strong", Palette.successInk, Palette.successSoft)
        case 0.55..<0.8: return ("Improving", Palette.textPrimary, Palette.markAccentSoft)
        default:         return ("Practise", Palette.practiseInk, Palette.practiseSoft)
        }
    }

    var body: some View {
        BlueChip(text: look.0, ink: look.1, fill: look.2)
    }
}

// MARK: - Progress

/// A row of blocks, one for each thing in a set. The current one is lighter.
struct SegmentBar: View {
    let total: Int
    let done: Int
    var current: Int? = nil
    var lit: Color = .white
    var unlit: Color = .white.opacity(0.26)
    var height: CGFloat = 8

    var body: some View {
        if total > 24 {
            // Too many to draw apart on a phone.
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(unlit)
                    Capsule().fill(lit)
                        .frame(width: max(height, geo.size.width * CGFloat(done) / CGFloat(max(1, total))))
                        .opacity(done == 0 ? 0 : 1)
                }
            }
            .frame(height: height)
            .decorative()
        } else {
            HStack(spacing: total > 14 ? 2 : 4) {
                ForEach(0..<max(1, total), id: \.self) { i in
                    Capsule()
                        .fill(i < done ? lit : i == current ? Palette.heroQuiet : unlit)
                        .frame(height: height)
                        // The block that has just been earned swells once.
                        .bump(on: i < done, peak: 1.9, widePeak: 1.05) { _, isLit in isLit }
                }
            }
            .decorative()
        }
    }
}

/// Fine ticks across a card, lit from the left.
struct Meter: View {
    /// 0...1.
    let value: Double
    /// A share of answers marked right, which uses the marking colour.
    var isScore = false
    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var shown = false

    var body: some View {
        TickRow(progress: shown || reduceMotion ? value : 0, lit: isScore ? Palette.markAccent : Palette.meterLit,
                unlit: Palette.strokeStrong, height: 20)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.5), value: value)
            // After the card it is on has arrived.
            .onceLaidOut { withAnimation(.easeOut(duration: 0.7).delay(0.25)) { shown = true } }
            .decorative()
    }
}

// MARK: - The deck

struct DeckItem: Identifiable, Equatable {
    let id: String
    let title: String
    let value: String
}

/// The card on top, with the next ones showing behind it.
struct Deck<Front: View>: View {
    /// Nearest first. At most two are named; the rest are only edges.
    let behind: [DeckItem]
    var edges = 3
    let action: () -> Void
    /// Puts another card on top: 1 for the next, -1 for the last, 2 for the
    /// one after next. Nil where the deck is a picture and does not turn.
    var onTurn: ((Int) -> Void)? = nil
    @ViewBuilder var front: () -> Front

    @StateObject private var dealer = CardDealer()
    @Environment(\.glassReduceMotion) private var reduceMotion
    /// How far the front card has been pulled. It springs back by itself, also
    /// when the page takes the finger for a scroll.
    @GestureState(resetTransaction: Transaction(animation: Motion.snappy)) private var pull: CGFloat = 0
    /// When the card last moved under a finger, so letting go is not a tap.
    @State private var pulledAt: Date?

    private var turns: Bool { onTurn != nil && !behind.isEmpty }

    private static var named: CGFloat { 36 }
    private static var bare: CGFloat { 12 }

    var body: some View {
        let shown = Array(behind.prefix(2))
        let count = shown.count + edges
        VStack(spacing: 0) {
            ForEach(Array((0..<count).reversed()), id: \.self) { depth in
                let item = depth < shown.count ? shown[depth] : nil
                card(depth: depth, item: item)
                    .padding(.horizontal, 22 + CGFloat(depth) * 8)
                    .frame(height: item == nil ? Self.bare : Self.named, alignment: .top)
                    .zIndex(Double(count - depth))
            }
            Button {
                guard pulledAt.map({ Date().timeIntervalSince($0) > 0.3 }) ?? true else { return }
                Haptics.tap()
                action()
            } label: {
                front()
                    .padding(.horizontal, 20)
                    .padding(.vertical, 18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background {
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .fill(LinearGradient(stops: [.init(color: Palette.card, location: 0.5),
                                                         .init(color: Palette.deckFoot, location: 1)],
                                                 startPoint: .top, endPoint: .bottom))
                            .shadow(color: Palette.heroTop.opacity(0.28), radius: 16, y: 8)
                    }
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle(scale: 0.985, haptic: false))
            .rotationEffect(.degrees(reduceMotion ? 0 : Double(pull) / 40), anchor: .bottom)
            .offset(x: reduceMotion ? 0 : pull)
            .dealt(by: dealer)
            // Beside the page's own scroll, and only for a sideways pull.
            .simultaneousGesture(swipe, including: turns ? .all : .subviews)
            .modifier(DeckActions(turns: turns) { turn(by: $0, side: $0 > 0 ? -1 : 1) })
            .padding(.horizontal, 14)
            .zIndex(Double(count + 1))
        }
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 16)
            .updating($pull) { drag, pull, _ in
                guard abs(drag.translation.width) > abs(drag.translation.height) else { return }
                pull = drag.translation.width
            }
            .onChanged { drag in
                if abs(drag.translation.width) > abs(drag.translation.height) { pulledAt = Date() }
            }
            .onEnded { drag in
                let x = drag.translation.width
                guard abs(x) > abs(drag.translation.height),
                      abs(x) > 70 || abs(drag.predictedEndTranslation.width) > 180 else { return }
                turn(by: x < 0 ? 1 : -1, side: x < 0 ? -1 : 1)
            }
    }

    private func turn(by step: Int, side: CGFloat) {
        guard turns, let onTurn else { return }
        Haptics.select()
        if reduceMotion {
            onTurn(step)
        } else {
            dealer.toss(side) { onTurn(step) }
        }
    }

    private func card(depth: Int, item: DeckItem?) -> some View {
        let tones = Palette.deckTones
        return RoundedRectangle(cornerRadius: 24, style: .continuous)
            .fill(tones[min(depth, tones.count - 1)])
            .frame(height: 90)
            .shadow(color: Palette.heroTop.opacity(0.18), radius: 7, y: -4)
            .overlay(alignment: .top) {
                if let item {
                    HStack(spacing: 10) {
                        Text(item.title)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(item.value).monospacedDigit()
                    }
                    .font(.appSans(15, weight: .medium))
                    .foregroundStyle(Palette.textPrimary)
                    .padding(.horizontal, 20)
                    .padding(.top, 9)
                }
            }
            .contentShape(Rectangle())
            // A named card comes to the top when it is tapped.
            .onTapGesture { if item != nil { turn(by: depth + 1, side: -1) } }
            .accessibilityElement(children: .combine)
            .accessibilityHidden(item == nil)
            .accessibilityAddTraits(turns ? .isButton : [])
            .accessibilityAction { turn(by: depth + 1, side: -1) }
    }
}

/// VoiceOver's way through a deck that turns.
private struct DeckActions: ViewModifier {
    let turns: Bool
    let turn: (Int) -> Void

    func body(content: Content) -> some View {
        if turns {
            content
                .accessibilityAction(named: "Next topic") { turn(1) }
                .accessibilityAction(named: "Previous topic") { turn(-1) }
        } else {
            content
        }
    }
}

// MARK: - Tiles and lists

/// The front card of a deck on its own, with two edges of the cards behind it
/// showing above. They stand `reach` over the card, so leave that much room.
struct DeckCardBackground: View {
    static let reach: CGFloat = 20

    var body: some View {
        RoundedRectangle(cornerRadius: 28, style: .continuous)
            .fill(LinearGradient(stops: [.init(color: Palette.card, location: 0.5),
                                         .init(color: Palette.deckFoot, location: 1)],
                                 startPoint: .top, endPoint: .bottom))
            .shadow(color: Palette.heroTop.opacity(0.28), radius: 16, y: 8)
            .background(alignment: .top) {
                ZStack(alignment: .top) {
                    edge(tone: 2, inset: 32, lift: Self.reach)
                    edge(tone: 0, inset: 16, lift: Self.reach / 2)
                }
            }
            .decorative()
    }

    private func edge(tone: Int, inset: CGFloat, lift: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 24, style: .continuous)
            .fill(Palette.deckTones[tone])
            .frame(height: 60)
            .padding(.horizontal, inset)
            .offset(y: -lift)
    }
}

/// A white block on the page: a name, one figure and one small picture.
struct Tile<Content: View>: View {
    let title: String
    let symbol: String
    var minHeight: CGFloat = 160
    let action: () -> Void
    @ViewBuilder var content: () -> Content

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Text(title)
                        .font(.appCallout.weight(.medium))
                        .foregroundStyle(Palette.textPrimary)
                        .multilineTextAlignment(.leading)
                        .axLineLimit(1)
                        .axScale(0.8)
                    Spacer(minLength: 0)
                    Image(systemName: symbol)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(Palette.textSecondary)
                        .decorative()
                }
                Spacer(minLength: 0)
                content()
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, minHeight: minHeight, maxHeight: .infinity, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).fill(Palette.card))
        }
        .buttonStyle(PressableButtonStyle(scale: 0.98, haptic: false))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// Two tiles side by side, or one over the other at the largest text sizes.
struct TilePair<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        AdaptiveStack(horizontalSpacing: Metrics.tileGap, verticalSpacing: Metrics.tileGap, content: content)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A round well with a symbol in it, at the start of a row.
struct IconWell: View {
    let symbol: String
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 16, weight: .medium))
            .foregroundStyle(Palette.textPrimary)
            .frame(width: 40, height: 40)
            .background(Circle().fill(Palette.cardSunken.opacity(0.7)))
            .decorative()
    }
}

/// A white section of a page, with an optional heading and a note beside it.
struct PageSection<Content: View>: View {
    var title: String? = nil
    var note: String? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(title)
                        .font(.appSectionTitle)
                        .tracking(-0.4)
                        .foregroundStyle(Palette.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    if let note {
                        Text(note).font(.appFootnote).foregroundStyle(Palette.textSecondary)
                    }
                }
                .padding(.top, 12)
                .padding(.bottom, 6)
            }
            content()
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).fill(Palette.card))
    }
}

/// A line of explanation on the page itself, lined up with the text in the
/// cards around it.
struct PageNote: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.appFootnote)
            .foregroundStyle(Palette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
    }
}

/// One option among a few in a card, in ink once it is picked.
struct PickChip: View {
    let title: String
    let selected: Bool
    /// Off where chips of different widths share a line.
    var stretches = true
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.select()
            withAnimation(Motion.quick) { action() }
        } label: {
            Text(title)
                .font(.appFootnote.weight(.semibold))
                .axLineLimit(1)
                .foregroundStyle(selected ? Palette.canvas : Palette.textPrimary)
                .padding(.horizontal, stretches ? 6 : 16)
                .frame(maxWidth: stretches ? .infinity : nil)
                .relaxedFrame(height: 44)
                .background(Capsule(style: .continuous)
                    .fill(selected ? Palette.textPrimary : Palette.cardSunken))
        }
        .buttonStyle(PressableButtonStyle(haptic: false))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A switch as a row of a card, with an optional line saying what it changes.
struct SwitchRow: View {
    let title: String
    var detail: String? = nil
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.appBodyMedium)
                    .foregroundStyle(Palette.textPrimary)
                if let detail {
                    Text(detail)
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.vertical, 11)
        .frame(minHeight: 60)
    }
}

/// A name with its share answered right. Not a button.
struct ScoreRow: View {
    let title: String
    let correct: Int
    let total: Int

    private var score: Double { total == 0 ? 0 : Double(correct) / Double(total) }

    var body: some View {
        AdaptiveStack(horizontalSpacing: 10, verticalSpacing: 6) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.appBodyMedium)
                    .foregroundStyle(Palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(correct.formatted()) of \(total.formatted()) correct")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            StandingChip(score: score)
            AXGate { isAX in
                TwoTone(value: "\(Int((score * 100).rounded()))", unit: "%", size: 22)
                    .fixedSize()
                    .frame(width: isAX ? nil : 62, alignment: .trailing)
            }
        }
        .padding(.vertical, 10)
        .frame(minHeight: 60)
        .accessibilityElement(children: .combine)
    }
}

/// A sideways choice on the blue: 5, 10, 20.
struct HeroChoice<Value: Hashable>: View {
    let title: String
    @Binding var selection: Value
    let options: [Value]
    let label: (Value) -> String
    @Environment(\.glassReduceMotion) private var reduceMotion
    @Namespace private var pill

    var body: some View {
        AdaptiveStack(horizontalSpacing: 4, verticalSpacing: 4) {
            ForEach(options, id: \.self) { option in
                let on = option == selection
                Button {
                    guard !on else { return }
                    Haptics.select()
                    selection = option
                } label: {
                    Text(label(option))
                        .font(.appBodyMedium)
                        .foregroundStyle(on ? Palette.heroInk : .white)
                        .axLineLimit(1)
                        .axScale(0.8)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background {
                            if on {
                                // One pill, so it slides to the new choice.
                                Capsule(style: .continuous).fill(.white)
                                    .matchedGeometryEffect(id: "pill", in: pill)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        // Only the control. What the choice changes on the page is not moved.
        .animation(reduceMotion ? nil : Motion.snappy, value: selection)
        .padding(5)
        .background(RoundedRectangle(cornerRadius: 29, style: .continuous).fill(Palette.heroTop.opacity(0.42)))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

/// Main action pinned at the foot of a page, over a fade of the page colour.
struct FootBar<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        content()
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 10)
            .background {
                LinearGradient(colors: [Palette.canvas.opacity(0), Palette.canvas],
                               startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.4))
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
    }
}

// MARK: - Blue behind a question

extension View {
    /// The fixed bar over a question. Its blue ends on the shade that
    /// `questionBlue` starts from, so the two meet without a line.
    func questionBar() -> some View {
        background {
            LinearGradient(stops: [.init(color: Palette.heroTop, location: 0),
                                   .init(color: Palette.accentTheme.heroDeep, location: 0.45),
                                   .init(color: Palette.accentTheme.heroMid, location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .top)
                .accessibilityHidden(true)
        }
    }

    /// The rest of the blue, behind the top of the content and moving with it.
    func questionBlue(height: CGFloat = 130) -> some View {
        background(alignment: .top) {
            ZStack(alignment: .bottom) {
                Palette.accentTheme.heroMid
                LinearGradient(colors: [Palette.accentTheme.heroMid, Palette.heroBase],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: height)
            }
            .frame(height: height + 600)
            .clipShape(BottomRounded(radius: Metrics.heroRadius))
            .offset(y: -600)
            .accessibilityHidden(true)
        }
    }
}

/// A panel that rises from the foot of a question once it is marked.
struct FootPanel<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        content()
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                Palette.card
                    .clipShape(TopRounded(radius: Metrics.heroRadius))
                    .shadow(color: Palette.heroTop.opacity(0.14), radius: 18, y: -6)
                    .ignoresSafeArea(edges: .bottom)
            }
    }
}

struct TopRounded: Shape {
    var radius: CGFloat
    func path(in rect: CGRect) -> Path {
        Path(UIBezierPath(roundedRect: rect, byRoundingCorners: [.topLeft, .topRight],
                          cornerRadii: CGSize(width: radius, height: radius)).cgPath)
    }
}

/// A few scores as a line, with a dot on the latest. The line is drawn from
/// the oldest score, with the dot at its tip.
struct Sparkline: View {
    let values: [Double]
    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var shown = false

    var body: some View {
        SparkStroke(values: values, drawn: shown || reduceMotion ? 1 : 0)
            .onceLaidOut { withAnimation(.easeInOut(duration: 0.8).delay(0.3)) { shown = true } }
    }
}

/// `Animatable`, or the line would appear whole (§8.10).
private struct SparkStroke: View, Animatable {
    let values: [Double]
    var drawn: Double

    var animatableData: Double {
        get { drawn }
        set { drawn = newValue }
    }

    var body: some View {
        Canvas { context, size in
            guard values.count > 1, let low = values.min(), let high = values.max() else { return }
            let inset: CGFloat = 5
            let points = values.enumerated().map { i, v in
                CGPoint(x: inset + (size.width - inset * 2) * CGFloat(i) / CGFloat(values.count - 1),
                        y: size.height - inset - (size.height - inset * 2) * CGFloat(high == low ? 0.5 : (v - low) / (high - low)))
            }
            var line = Path()
            line.addLines(points)
            let part = line.trimmedPath(from: 0, to: min(1, max(0, drawn)))
            context.stroke(part, with: .color(Palette.markAccent),
                           style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            let tip = drawn >= 1 ? points[points.count - 1] : part.currentPoint ?? points[0]
            context.fill(Path(ellipseIn: CGRect(x: tip.x - 5, y: tip.y - 5, width: 10, height: 10)),
                         with: .color(Palette.markAccent))
        }
    }
}

// MARK: - Steps

/// The fixed bar over a page that is one of several in a row: the way back,
/// how far along this is, and the way out.
struct StepBar: View {
    let step: Int
    let total: Int
    let label: String
    var onBack: (() -> Void)?
    let exit: String
    let exitHint: String
    let onExit: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            if let onBack {
                RoundButton(symbol: "chevron.left", label: "Back", ink: .white,
                            fill: .white.opacity(0.16), action: onBack)
            }
            SegmentBar(total: total, done: step)
                .overlay {
                    Color.clear
                        .accessibilityElement()
                        .accessibilityLabel(label)
                }
            Button {
                Haptics.tap()
                onExit()
            } label: {
                Text(exit)
                    .font(.appCallout.weight(.medium))
                    .foregroundStyle(.white)
                    .hitTarget()
            }
            .buttonStyle(.plain)
            .accessibilityHint(exitHint)
        }
        .frame(minHeight: 46)
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .padding(.bottom, 8)
        .questionBar()
        // Over the page, whose blue reaches up behind it.
        .zIndex(1)
    }
}

extension View {
    /// The blue under a step's heading. It continues the shade `StepBar` ends
    /// on and scrolls away with the page.
    func stepBlue() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 28)
            .background(alignment: .top) {
                Palette.accentTheme.heroMid.frame(height: 600).offset(y: -598)
                    .accessibilityHidden(true)
            }
            .background {
                LinearGradient(colors: [Palette.accentTheme.heroMid, Palette.heroBase],
                               startPoint: .top, endPoint: .bottom)
                    .clipShape(BottomRounded(radius: Metrics.heroRadius))
                    .accessibilityHidden(true)
            }
    }
}

/// One answer in a short list: a full-width capsule that fills when chosen.
struct ChoiceRow: View {
    let title: String
    var symbol: String? = nil
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(selected ? Palette.markFill : Palette.textPrimary)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(selected ? Palette.markFillInk : Palette.cardSunken.opacity(0.7)))
                        .decorative()
                }
                Text(title)
                    .font(.appBodyMedium)
                    .foregroundStyle(selected ? Palette.markFillInk : Palette.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Palette.markFillInk)
                        .decorative()
                }
            }
            .padding(.leading, symbol == nil ? 22 : 12)
            .padding(.trailing, 20)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, minHeight: 62, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 31, style: .continuous)
                .fill(selected ? Palette.markFill : Palette.card))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle(scale: 0.985, haptic: false))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

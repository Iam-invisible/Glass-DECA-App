//
//  GuideOverlay.swift
//  LCVI DECA Study App
//
//  First-run guide for the live interface. Tagged views provide anchor frames,
//  and the root overlay moves a spotlight between them. Students can skip the
//  guide or replay it from Settings.
//

import SwiftUI

// MARK: - Anchors

enum GuideTarget: Int, CaseIterable {
    case coins, clusterQuiz, goalCard, streak, waysToStudy, tabBar
}

struct GuideAnchorKey: PreferenceKey {
    static var defaultValue: [GuideTarget: Anchor<CGRect>] = [:]
    static func reduce(value: inout [GuideTarget: Anchor<CGRect>],
                       nextValue: () -> [GuideTarget: Anchor<CGRect>]) {
        value.merge(nextValue()) { _, new in new }
    }
}

extension View {
    /// Marks this view as a stop on the app guide.
    func guideAnchor(_ target: GuideTarget) -> some View {
        anchorPreference(key: GuideAnchorKey.self, value: .bounds) { [target: $0] }
    }
}

// MARK: - Steps

/// One place the widget can be added, and the taps that get it there.
private struct HowTo: Identifiable {
    let place: String
    let steps: [String]
    var id: String { place }
}

private struct GuideStep {
    /// A nil target centres the card without a spotlight. The widget step uses
    /// this because its controls are outside the app.
    let target: GuideTarget?
    let title: String
    let body: String
    var howTo: [HowTo] = []
}

/// In the order they sit on the Study screen, so the tour only ever scrolls
/// down. A step whose anchor is not on screen is dropped, which is how the
/// cluster quiz step appears only for a student who has not chosen yet.
private let guideSteps: [GuideStep] = [
    GuideStep(target: .coins,
              title: "Coins",
              body: "Every answer earns coins, and a correct one earns more. Daily goals and achievements pay extra. Tap your balance to see what each is worth."),
    GuideStep(target: .clusterQuiz,
              title: "Not sure of your cluster?",
              body: "This quiz ranks the clusters for you in 8 short questions. Until you choose one, practice mixes all six."),
    GuideStep(target: .goalCard,
              title: "Your day",
              body: "The arc fills as you work toward today's goal. Meet it and your streak goes up by one."),
    GuideStep(target: .streak,
              title: "Your streak",
              body: "The fire grows with each day in a row you meet your goal, up to 7 days. A streak freeze covers a missed day, if you have one. When questions are due for review, a button here starts them."),
    GuideStep(target: .waysToStudy,
              title: "Ways to study",
              body: "Tap a tile to start. A number shows how many items are waiting. An arrow means the activity opens full screen."),
    // Keep this count in sync with the tab bar.
    GuideStep(target: .tabBar,
              title: "The four tabs",
              body: "Study is where you practise. Progress has your stats and your profile card. In the Shop, coins buy new looks such as colour themes and app icons. Settings has your reminders and accessibility options, and you can replay this guide from there."),
    // Achievements and the wallet live outside the Study screen, so this step
    // has no anchor, like the widget step.
    GuideStep(target: nil,
              title: "Your wallet",
              body: "When you earn an achievement, tap its badge to put it in your wallet as a card. To see your cards, tap Profile on the Progress tab, then swipe your profile card down."),
    // The widget step comes last because its controls are outside Glass.
    GuideStep(target: nil,
              title: "Add a widget",
              // Do not state a count because the widget list can change.
              body: "Glass has Home Screen widgets and a Daily fact Lock Screen widget. They update from your saved progress without opening the app.",
              howTo: [
                HowTo(place: "Home Screen", steps: [
                    "Touch and hold an empty part of the screen until the icons wobble.",
                    "Tap the plus button, then search for Glass.",
                    "Choose the widget you want and add it.",
                ]),
                // Only the daily fact declares accessory families, so there is
                // one clear choice here, and naming it saves a search.
                HowTo(place: "Lock Screen", steps: [
                    "Touch and hold the Lock Screen, then tap Customise.",
                    "Tap the space under the clock.",
                    "Pick Glass, then Daily fact.",
                ]),
              ]),
]

// MARK: - Spotlight shape

/// Full-screen dim with an animated rounded cutout.
private struct Spotlight: Shape {
    var rect: CGRect
    var corner: CGFloat = 24

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>,
                                       AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(AnimatablePair(rect.origin.x, rect.origin.y),
                             AnimatablePair(rect.size.width, rect.size.height)) }
        set {
            rect = CGRect(x: newValue.first.first, y: newValue.first.second,
                          width: newValue.second.first, height: newValue.second.second)
        }
    }

    func path(in bounds: CGRect) -> Path {
        var p = Path()
        p.addRect(bounds)
        p.addRoundedRect(in: rect, cornerSize: CGSize(width: corner, height: corner),
                         style: .continuous)
        return p
    }
}

// MARK: - Overlay

struct GuideOverlay: View {
    let anchors: [GuideTarget: Anchor<CGRect>]
    let proxy: GeometryProxy
    /// Lets the underlying screen scroll the next target into view.
    var onTarget: ((GuideTarget) -> Void)? = nil
    let onFinish: () -> Void

    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var stepIndex = 0
    /// The guide asks before starting. Declining still marks it as seen.
    @State private var accepted = false

    /// Includes visible targets and every step that does not need an anchor.
    private var steps: [GuideStep] {
        guideSteps.filter { $0.target == nil || anchors[$0.target!] != nil }
    }

    var body: some View {
        let available = steps
        if available.isEmpty {
            Color.clear.onAppear(perform: onFinish)
        } else if !accepted {
            invitation
        } else {
            let step = available[min(stepIndex, available.count - 1)]
            let rect: CGRect? = step.target
                .flatMap { anchors[$0] }
                .map { proxy[$0].insetBy(dx: -6, dy: -6) }

            ZStack {
                // The host already spans the screen. Expanding this shape would
                // move it out of the coordinate space used by the anchors.
                // A step without an anchor uses a solid dim instead of a zero
                // cutout at the origin.
                Spotlight(rect: rect ?? .zero)
                    .fill(Color.black.opacity(0.55),
                          style: FillStyle(eoFill: rect != nil))
                    .animation(reduceMotion ? nil : Motion.gentle, value: rect)
                    // The dim advances by touch; the card buttons remain the
                    // accessible controls.
                    .contentShape(Rectangle())
                    .onTapGesture { advance(in: available) }

                card(for: step, near: rect, in: available)
            }
            .transition(.opacity)
        }
    }

    /// Shows the invitation before the spotlight starts.
    private var invitation: some View {
        ZStack {
            Color.black.opacity(0.55)
            VStack(alignment: .leading, spacing: 10) {
                Text("Quick tour?")
                    .font(.appTitle)
                    .foregroundStyle(Palette.textPrimary)
                // No step count: the cluster quiz step only shows for some
                // students, so the number changes.
                Text("This short tour shows you around the home screen and the tabs. You can replay it from Settings.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                PrimaryButton(title: "Start the tour", systemImage: "arrow.right") {
                    Haptics.tap()
                    if let first = steps.first?.target { onTarget?(first) }
                    withAnimation(reduceMotion ? nil : Motion.gentle) { accepted = true }
                }
                .padding(.top, 2)
                Button("Not now") { onFinish() }
                    .font(.appFootnote.weight(.medium))
                    .foregroundStyle(Palette.textTertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 2)
            }
            .padding(17)
            .background(
                RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                    .fill(Palette.card)
                    .shadow(color: Palette.shadow.opacity(0.3), radius: 24, y: 8)
            )
            .padding(.horizontal, 34)
        }
        .transition(.opacity)
    }

    private func card(for step: GuideStep, near rect: CGRect?, in available: [GuideStep]) -> some View {
        let screen = proxy.size
        // No rect means no element to sit beside, so the card takes the middle.
        let below = rect.map { $0.midY < screen.height * 0.55 }
        let index = available.firstIndex(where: { $0.title == step.title }) ?? 0

        return VStack {
            if let rect, below == true { Spacer().frame(height: min(rect.maxY + 18, screen.height - 260)) }
            else { Spacer() }

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 5) {
                    ForEach(available.indices, id: \.self) { i in
                        Capsule()
                            .fill(i <= index ? Palette.emphasis : Palette.cardSunken)
                            .frame(width: i == index ? 18 : 8, height: 4)
                            .animation(reduceMotion ? nil : Motion.snappy, value: stepIndex)
                    }
                    Spacer()
                    Button("Skip guide") { finish() }
                        .font(.appFootnote.weight(.medium))
                        .foregroundStyle(Palette.textTertiary)
                }

                Text(step.title)
                    .font(.appTitle)
                    .foregroundStyle(Palette.textPrimary)
                Text(step.body)
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                ForEach(step.howTo) { how in
                    VStack(alignment: .leading, spacing: 7) {
                        Text(how.place.uppercased())
                            // Matches the app's eyebrow style.
                            .font(.appCaptionBold)
                            .tracking(0.8)
                            .foregroundStyle(Palette.accent)
                        ForEach(Array(how.steps.enumerated()), id: \.offset) { i, line in
                            HStack(alignment: .top, spacing: 9) {
                                Text("\(i + 1)")
                                    .font(.appCaption.weight(.semibold))
                                    .foregroundStyle(Palette.accent)
                                    .frame(width: 20, height: 20)
                                    .background(Circle().fill(Palette.accentSoft))
                                Text(line)
                                    .font(.appCaption)
                                    .foregroundStyle(Palette.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                        }
                    }
                    .padding(.top, 3)
                    .accessibilityElement(children: .combine)
                }

                PrimaryButton(title: index == available.count - 1 ? "Got it" : "Next",
                              systemImage: index == available.count - 1 ? "checkmark" : "arrow.right") {
                    advance(in: available)
                }
                .padding(.top, 2)
            }
            .padding(17)
            .background(
                RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                    .fill(Palette.card)
                    .shadow(color: Palette.shadow.opacity(0.3), radius: 24, y: 8)
            )
            .padding(.horizontal, Metrics.gutter)
            .accessibilityElement(children: .contain)

            if let rect, below == false { Spacer().frame(height: max(screen.height - rect.minY + 18, 120)) }
            else { Spacer() }
        }
        .animation(reduceMotion ? nil : Motion.gentle, value: stepIndex)
    }

    private func advance(in available: [GuideStep]) {
        if stepIndex >= available.count - 1 {
            finish()
        } else {
            Haptics.tap()
            // Only ask the screen to scroll when the next stop is something on
            // it. The widget step has nothing to bring into view.
            if let next = available[stepIndex + 1].target { onTarget?(next) }
            withAnimation(reduceMotion ? nil : Motion.gentle) { stepIndex += 1 }
        }
    }

    private func finish() {
        Haptics.success()
        onFinish()
    }
}

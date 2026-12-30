//
//  StatusBarScrim.swift
//  LCVI DECA Study App
//
//  Canvas-colour fade that keeps status-bar items readable while content
//  scrolls underneath. A preference probe provides the offset on iOS 16.
//

import Combine
import SwiftUI

// MARK: - Scroll reporting

enum ScrollOffsetKey: PreferenceKey {
    /// The name every scrolling screen gives its coordinate space.
    static let space = "app.scroll"
    /// Distance the content has travelled up. 0 at rest, negative scrolling.
    /// `nil` means no screen has reported one, which is not the same as a
    /// screen reporting 0 and is what lets the reduce below take a maximum.
    static var defaultValue: CGFloat? = nil

    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) {
        guard let next = nextValue() else { return }
        // More than one screen is mounted during a tab change and for as long
        // as a pushed screen sits over its parent, and **the frontmost one is
        // always the least scrolled**: a tab you have just selected and a
        // screen you have just pushed both start at the top. So the largest
        // value — the one closest to 0 — is the screen being looked at.
        //
        // This took the minimum, which is the screen you have just left. On
        // every tab change the outgoing screen's offset flipped the scrim back
        // on part-way through the page animation, which is the bar that
        // flashes at the top of the screen.
        value = value.map { Swift.max($0, next) } ?? next
    }
}

// MARK: - Which pages are pushed

/// The pages pushed over a tab, so the tab bar can step away from them. Kept
/// here rather than in a preference, because a preference set on a pushed page
/// is not promised to reach a view outside its stack.
@MainActor
final class PushedPages: ObservableObject {
    static let shared = PushedPages()
    @Published private(set) var isPushed = false
    private var ids: Set<UUID> = []

    func add(_ id: UUID) { ids.insert(id); update() }
    func remove(_ id: UUID) { ids.remove(id); update() }
    /// Called when a tab's own page is in front, so a page that never said it
    /// had gone cannot keep the bar away.
    func clear() { ids.removeAll(); update() }

    private func update() {
        if isPushed != !ids.isEmpty { isPushed = !ids.isEmpty }
    }
}

struct PushedPageMarker: ViewModifier {
    @State private var id = UUID()
    func body(content: Content) -> some View {
        content
            .onAppear { PushedPages.shared.add(id) }
            .onDisappear { PushedPages.shared.remove(id) }
    }
}

/// Reports where the content sits inside its scroll view.
///
/// Attach through `.scrollOffsetProbe()` so stack spacing does not affect layout.
struct ScrollOffsetProbe: View {
    var body: some View {
        GeometryReader { geo in
            Color.clear.preference(
                key: ScrollOffsetKey.self,
                value: geo.frame(in: .named(ScrollOffsetKey.space)).minY
            )
        }
        .frame(height: 0)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Names a `ScrollView`'s coordinate space so probes inside it resolve.
    func reportsScrollOffset() -> some View {
        coordinateSpace(name: ScrollOffsetKey.space)
    }

    /// Measures this stack's position without joining its layout. Apply to the
    /// content stack *before* its padding, so the probe sits exactly where a
    /// first child would have.
    func scrollOffsetProbe() -> some View {
        overlay(alignment: .top) { ScrollOffsetProbe() }
    }
}

// MARK: - The system's own edge

private struct SystemTopEdgeHidden: ViewModifier {
    func body(content: Content) -> some View {
        // The answer never changes while the app runs, so this branch cannot
        // rebuild what is under it.
        if #available(iOS 26.0, *) {
            content.scrollEdgeEffectHidden(true, for: .top)
        } else {
            content
        }
    }
}

extension View {
    /// From iOS 26 the system covers the top of every scroll view with a strip
    /// in the page's colour. Over the blue that is a bar cut off from the rest
    /// of the page, black in dark mode. `StatusBarScrim` keeps the clock
    /// readable here, and only once a page has scrolled past its blue.
    func systemTopEdgeHidden() -> some View { modifier(SystemTopEdgeHidden()) }
}

// MARK: - Scrim

struct StatusBarScrim: View {
    /// How far past the status bar the fade runs before it reaches nothing.
    var falloff: CGFloat = 16
    /// Fades in once content is actually passing underneath.
    var isActive: Bool = true

    @Environment(\.glassReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let inset = geo.safeAreaInsets.top
            LinearGradient(
                stops: [
                    // Stay solid across the status bar, then fade quickly.
                    .init(color: Palette.canvas, location: 0),
                    .init(color: Palette.canvas.opacity(0.96),
                          location: inset > 0 ? inset / (inset + falloff) : 0.55),
                    .init(color: Palette.canvas.opacity(0), location: 1)
                ],
                startPoint: .top, endPoint: .bottom
            )
            .frame(height: inset + falloff)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea(edges: .top)
            .opacity(isActive ? 1 : 0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: isActive)
        }
        // Purely decorative: it must never eat a tap meant for the content
        // underneath, and VoiceOver has no reason to know it exists.
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

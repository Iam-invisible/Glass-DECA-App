//
//  RoleplayView.swift
//  LCVI DECA Study App
//
//  Roleplay prompt list, filtered to the student's cluster by default.
//

import SwiftUI

struct RoleplayView: View {
    @EnvironmentObject private var store: AppStore

    @State private var prompts: [RoleplayPromptData] = []
    /// What `prompts` was built for, so returning from a scenario does not
    /// fetch and sort all 600 again when nothing that chooses them has moved.
    @State private var promptsScope: String?
    @State private var showAllClusters = false
    @State private var practiceCounts: [UUID: Int] = [:]
    @State private var showingQuickThink = false

    var body: some View {
        ScrollView {
                VStack(spacing: Metrics.stackSpacing) {
                    ScreenHeader(title: "Roleplay",
                                 subtitle: "Timed scenarios with judge-style feedback.") {
                        // A combined-exam student has no one cluster to narrow
                        // to, and every roleplay is already in scope, so the
                        // control would relabel itself without changing the list.
                        if !store.settings.studiesBusinessCore {
                            Button {
                                Haptics.tap()
                                withAnimation(Motion.snappy) { showAllClusters.toggle() }
                                reload()
                            } label: {
                                Text(showAllClusters ? "My cluster" : "Show all")
                                    .font(.appCaption.weight(.semibold))
                                    .foregroundStyle(Palette.accent)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .appearIn(0)

                    quickThinkCard.appearIn(0)

                    SectionHeader(title: "Scenarios")
                        .appearIn(1)

                    if prompts.isEmpty {
                        EmptyStateView(systemImage: "person.wave.2",
                                       title: "No roleplays yet",
                                       message: "Roleplay scenarios for your cluster will appear here.")
                            .appCard()
                    } else {
                        // Lazy, at the same spacing, so the page lays out as it
                        // did. A combined track, or Show all, lists all 600, and
                        // an eager stack built and measured every card before
                        // the push could finish.
                        LazyVStack(spacing: Metrics.stackSpacing) {
                            ForEach(prompts, id: \.id) { prompt in
                                NavigationLink {
                                    RoleplayDetailView(prompt: prompt)
                                } label: {
                                    RoleplayCard(prompt: prompt,
                                                 practiceCount: practiceCounts[prompt.id] ?? 0)
                                }
                                .buttonStyle(PressableButtonStyle(scale: 0.99, haptic: false))
                            }
                        }
                        // One entrance for the list, not a stagger per row: a
                        // lazy stack builds a row as it scrolls in, so a
                        // per-row delay would hold a card invisible after the
                        // finger has already brought it on screen.
                        .appearIn(2)
                    }

                    Text("These sample scenarios were written for Glass. They are not official DECA Ontario roleplay materials.")
                        .font(.appCaption)
                        .foregroundStyle(Palette.textTertiary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 4)
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .appCanvas()
            .toolbar(.visible, for: .navigationBar)
        .onAppear(perform: reload)
        .fullScreenCover(isPresented: $showingQuickThink) {
            QuickThinkView().environmentObject(store)
        }
    }

    private var quickThinkCard: some View {
        Button {
            Haptics.tap()
            showingQuickThink = true
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Palette.accentSoft)
                        .frame(width: 48, height: 48)
                    Image(systemName: "brain.head.profile")
                        .font(.system(size: 21, weight: .semibold))
                        .foregroundStyle(Palette.accent)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("Quick Think")
                        .font(.appBodyMedium)
                        .foregroundStyle(Palette.textPrimary)
                    Text("Answer a timed scenario, then review your response.")
                        .font(.appFootnote)
                        .foregroundStyle(Palette.textSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.textTertiary)
            }
            .appCard()
        }
        .buttonStyle(PressableButtonStyle(scale: 0.99, haptic: false))
        .accessibilityElement(children: .combine)
    }

    private func reload() {
        let scope = showAllClusters ? nil : store.settings.selectionCluster
        let eventCode = store.settings.event?.code
        // The list only changes with the scope or the event. The practice
        // counts below change every time a scenario is finished, so they are
        // read on every appear regardless.
        let scopeKey = "\(scope?.rawValue ?? "all")|\(eventCode ?? "")"
        if scopeKey != promptsScope {
            promptsScope = scopeKey
            var loaded = store.bank.roleplays(for: scope)
            if loaded.isEmpty && scope != nil {
                loaded = store.bank.roleplays()
            }
            if let eventCode {
                loaded.sort {
                    let left = $0.eventCode == eventCode ? 0 : 1
                    let right = $1.eventCode == eventCode ? 0 : 1
                    if left != right { return left < right }
                    return $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
                }
            }
            prompts = loaded
        }
        var counts: [UUID: Int] = [:]
        for response in store.roleplayResponses() {
            guard let id = response.promptID else { continue }
            counts[id, default: 0] += 1
        }
        practiceCounts = counts
    }
}

// MARK: - Card

struct RoleplayCard: View {
    let prompt: RoleplayPromptData
    var practiceCount: Int = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 6) {
                TagPill(text: prompt.cluster.shortName,
                        color: prompt.cluster.tint,
                        soft: prompt.cluster.tint.opacity(0.13),
                        icon: prompt.cluster.symbol)
                TagPill(text: prompt.difficulty.title,
                        color: prompt.difficulty.color,
                        soft: prompt.difficulty.color.opacity(0.13))
                Spacer(minLength: 0)
                if practiceCount > 0 {
                    TagPill(text: "\(practiceCount)×",
                            color: Palette.success, soft: Palette.successSoft, icon: "checkmark")
                }
            }

            Text(prompt.title)
                .font(.appHeadline)
                .foregroundStyle(Palette.textPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            Text(prompt.eventType)
                .font(.appFootnote)
                .foregroundStyle(Palette.textSecondary)

            if !prompt.performanceIndicators.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Label("Performance indicators", systemImage: "target")
                        .font(.appCaptionBold)
                        .foregroundStyle(Palette.emphasis)
                    Text(prompt.performanceIndicators.joined(separator: " · "))
                        .font(.appCaption)
                        .foregroundStyle(Palette.textSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack(spacing: 14) {
                Label("\(prompt.prepMinutes) min prep", systemImage: "hourglass")
                Label("\(prompt.presentMinutes) min present", systemImage: "person.wave.2")
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
            }
            .font(.appCaption)
            .foregroundStyle(Palette.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
        .accessibilityElement(children: .combine)
    }
}

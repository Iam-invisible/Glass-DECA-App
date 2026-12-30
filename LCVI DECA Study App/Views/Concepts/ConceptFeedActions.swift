//
//  ConceptFeedActions.swift
//  LCVI DECA Study App
//
//  The three buttons at the foot of a concept card: like, save and read. The rest of
//  what a student can do with a concept (notes, show again) is on its page.
//
//  A like turns the heart a reel's red and a save turns the bookmark yellow,
//  asked for by name: `Palette.liked` and `Palette.savedMark`, which follow no
//  theme.
//

import SwiftUI

struct ConceptFeedActions: View {
    let isLiked: Bool
    let isSaved: Bool
    let onLike: () -> Void
    let onSave: () -> Void
    let onRead: () -> Void

    /// The room the card leaves for these under its picture.
    static let height: CGFloat = 76

    var body: some View {
        HStack(spacing: 8) {
            ToggleWell(title: isLiked ? "Liked" : "Like",
                       symbol: isLiked ? "heart.fill" : "heart",
                       isOn: isLiked, tint: Palette.liked,
                       hint: "Keeps this concept under Library, Concepts, Liked. Double-tap the card to like it too.",
                       action: onLike)
            ToggleWell(title: isSaved ? "Saved" : "Save",
                       symbol: isSaved ? "bookmark.fill" : "bookmark",
                       isOn: isSaved, tint: Palette.savedMark,
                       hint: "Keeps this concept under Library, Concepts, Saved",
                       action: onSave)
            Button {
                Haptics.select()
                onRead()
            } label: {
                HStack(spacing: 8) {
                    Text("Read").font(.appHeadline)
                    Image(systemName: "arrow.right")
                        .font(.system(size: 15, weight: .semibold))
                        .decorative()
                }
                .foregroundStyle(Palette.canvas)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(Capsule(style: .continuous).fill(Palette.textPrimary))
            }
            .buttonStyle(PressableButtonStyle(haptic: false))
            .accessibilityHint("Opens the whole page, with your notes and related concepts")
        }
        .padding(.horizontal, 14)
        .frame(height: Self.height, alignment: .top)
        // A fixed height under the picture, so the label stops growing at the
        // top of the measured range (§5b). VoiceOver reads each in full.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

/// Like or save: a round well with its symbol. Turning on pops the symbol and
/// blooms a ring.
private struct ToggleWell: View {
    let title: String
    let symbol: String
    let isOn: Bool
    let tint: Color
    let hint: String
    let action: () -> Void

    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var popped = false
    @State private var bloom = 0

    var body: some View {
        Button {
            Haptics.select()
            action()
        } label: {
            ZStack {
                Circle().fill(Palette.cardSunken)
                if bloom > 0 {
                    BloomRing(color: tint, size: 50, lineWidth: 1.5, reach: 1.35, duration: 0.45)
                        .id(bloom)
                }
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(isOn ? tint : Palette.textPrimary)
                    .scaleEffect(popped ? 1.22 : 1)
            }
            .frame(width: 50, height: 50)
            .contentShape(Circle())
        }
        .buttonStyle(PressableButtonStyle(scale: 0.9, haptic: false))
        .accessibilityLabel(title)
        .accessibilityHint(hint)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        // On the change rather than on the tap, so a double-tap like on the
        // card lands here too.
        .onChange(of: isOn) { on in
            guard on, !reduceMotion else { return }
            bloom += 1
            withAnimation(Motion.bubble) { popped = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                withAnimation(Motion.bubble) { popped = false }
            }
        }
    }
}

// MARK: - Double-tap heart

/// One heart thrown up where a card was double-tapped.
struct HeartBurst: Identifiable {
    let id = UUID()
    /// Which card it was thrown on, so a swipe straight after does not carry
    /// it onto the next one.
    let conceptID: String
    let location: CGPoint
    let tilt: Double
}

/// Lands with an overshoot, holds a beat, then rises and fades. The first
/// beat waits a run-loop turn, or SwiftUI inserts the view already landed
/// and there is nothing to see (§6).
struct HeartBurstView: View {
    let burst: HeartBurst

    @State private var phase = 0

    var body: some View {
        Image(systemName: "heart.fill")
            .font(.system(size: 88, weight: .regular))
            .foregroundStyle(Palette.liked)
            .shadow(color: Palette.shadow.opacity(0.28), radius: 12, y: 5)
            .rotationEffect(.degrees(burst.tilt))
            .scaleEffect(phase == 0 ? 0.35 : (phase == 1 ? 1 : 1.25))
            .opacity(phase == 1 ? 1 : 0)
            .offset(y: phase == 2 ? -80 : 0)
            .position(burst.location)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                DispatchQueue.main.async {
                    withAnimation(Motion.bubble) { phase = 1 }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    withAnimation(.easeIn(duration: 0.32)) { phase = 2 }
                }
            }
    }
}

// MARK: - Notes

/// A reel's comment sheet, for notes a student writes to themselves. Nobody
/// else reads them and nothing leaves the phone, so there are no names, likes
/// or replies: a note, when it was written, and a way to delete it.
struct ConceptNotesSheet: View {
    let concept: Concept

    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.glassReduceMotion) private var reduceMotion
    @State private var draft = ""
    @FocusState private var composing: Bool

    private var notes: [ConceptNote] { store.settings.conceptNotes[concept.id] ?? [] }

    private var trimmed: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(spacing: 0) {
            header
            if notes.isEmpty {
                empty
            } else {
                list
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { composer }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Palette.canvas)
    }

    private var header: some View {
        VStack(spacing: 4) {
            BlueBand(title: notes.isEmpty ? "Notes" : "\(notes.count) note\(notes.count == 1 ? "" : "s")",
                     symbol: "xmark", label: "Close", close: { dismiss() }) { EmptyView() }
            PageNote("On \(concept.term). Only you can see these.")
                .padding(.horizontal, 6)
        }
    }

    private var empty: some View {
        EmptyStateView(systemImage: "square.and.pencil",
                       title: "No notes yet",
                       message: "Write down what you want to remember about this concept.")
            .frame(maxHeight: .infinity)
    }

    private var list: some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(alignment: .leading, spacing: Metrics.tileGap) {
                    PageSection {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(notes.enumerated()), id: \.element.id) { index, note in
                                VStack(spacing: 0) {
                                    if index > 0 { RowLine() }
                                    row(note)
                                }
                                .id(note.id)
                            }
                        }
                    }
                    PageNote("Hold a note to copy or delete it.")
                }
                .padding(.horizontal, Metrics.tileGap)
                .padding(.bottom, 12)
            }
            .onChange(of: notes.count) { _ in
                guard let last = notes.last else { return }
                withAnimation(reduceMotion ? nil : Motion.snappy) {
                    reader.scrollTo(last.id, anchor: .bottom)
                }
            }
        }
    }

    private func row(_ note: ConceptNote) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(note.text)
                .font(.appBody)
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(note.createdAt.formatted(.relative(presentation: .named)))
                .font(.appFootnote)
                .foregroundStyle(Palette.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 14)
        .contentShape(Rectangle())
        .contextMenu {
            Button {
                UIPasteboard.general.string = note.text
            } label: {
                Label("Copy", systemImage: "doc.on.doc")
            }
            Button(role: .destructive) {
                delete(note)
            } label: {
                Label("Delete note", systemImage: "trash")
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: "Delete note") { delete(note) }
    }

    private var composer: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 8) {
                TextField("Add a note", text: $draft, axis: .vertical)
                    .font(.appBody)
                    .foregroundStyle(Palette.textPrimary)
                    .lineLimit(1...5)
                    .focused($composing)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                    .background(RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(Palette.cardSunken))
                    .onChange(of: draft) { text in
                        if text.count > ConceptNote.maxLength {
                            draft = String(text.prefix(ConceptNote.maxLength))
                        }
                    }
                Button(action: add) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(trimmed.isEmpty ? Palette.textSecondary : Palette.canvas)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(trimmed.isEmpty ? Palette.cardSunken : Palette.textPrimary))
                }
                .buttonStyle(PressableButtonStyle(scale: 0.9, haptic: false))
                .disabled(trimmed.isEmpty)
                .accessibilityLabel("Add note")
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.top, 10)
            .padding(.bottom, 10)
            if draft.count > ConceptNote.maxLength - 80 {
                Text("\(ConceptNote.maxLength - draft.count) characters left")
                    .font(.appCaption)
                    .foregroundStyle(Palette.textSecondary)
                    .padding(.bottom, 8)
            }
        }
        .background {
            Palette.card
                .clipShape(TopRounded(radius: Metrics.cardRadius))
                .ignoresSafeArea(edges: .bottom)
        }
    }

    private func add() {
        let text = trimmed
        guard !text.isEmpty else { return }
        Haptics.select()
        store.settings.conceptNotes[concept.id, default: []]
            .append(ConceptNote(text: text, createdAt: Date()))
        draft = ""
    }

    private func delete(_ note: ConceptNote) {
        Haptics.tap()
        var list = notes
        list.removeAll { $0.id == note.id }
        store.settings.conceptNotes[concept.id] = list.isEmpty ? nil : list
    }
}

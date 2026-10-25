//
//  ConceptFeedActions.swift
//  LCVI DECA Study App
//
//  The row of actions along the bottom of a concept card: the cluster as the
//  avatar, then like, notes, save, show again and the full page. It sat down
//  the card's right edge like a reel's rail first, and was moved here on
//  request because it looked awkward on the side; along the bottom it also
//  gives the picture the card's whole width. One glass bar
//  (FloatingGlass.swift) holds all six, and it rides on the card, so it
//  slides with it.
//
//  A like turns the heart a reel's red and a save turns the bookmark yellow,
//  asked for by name: `Palette.liked` and `Palette.savedMark`, which follow no
//  theme. The notes count sits under its bubble as a bare number, 0 included.
//

import SwiftUI

struct ConceptFeedActions: View {
    let concept: Concept
    let isLiked: Bool
    let isSaved: Bool
    let isAgain: Bool
    let noteCount: Int
    let onLike: () -> Void
    let onNotes: () -> Void
    let onSave: () -> Void
    let onAgain: () -> Void
    let onPage: () -> Void

    var body: some View {
        // Six equal slots. On an iPhone 8 each is about 53pt, which holds
        // "Show again" at a shade under full size.
        HStack(spacing: 0) {
            avatar
                .frame(maxWidth: .infinity)
            ActionButton(title: isLiked ? "Liked" : "Like",
                         symbol: isLiked ? "heart.fill" : "heart",
                         isOn: isLiked, tint: Palette.liked,
                         hint: "Keeps this concept under Library, Concepts, Liked. Double-tap the card to like it too.",
                         action: onLike)
            ActionButton(title: "\(noteCount)",
                         symbol: "ellipsis.bubble.fill",
                         isOn: false, tint: Palette.accent,
                         accessibilityTitle: noteCount == 0 ? "Notes" : "Notes, \(noteCount)",
                         hint: "Opens your own notes on this concept. Only you can see them.",
                         action: onNotes)
            ActionButton(title: isSaved ? "Saved" : "Save",
                         symbol: isSaved ? "bookmark.fill" : "bookmark",
                         isOn: isSaved, tint: Palette.savedMark,
                         hint: "Keeps this concept under Library, Concepts, Saved",
                         action: onSave)
            ActionButton(title: "Show again",
                         symbol: "arrow.counterclockwise",
                         isOn: isAgain, tint: Palette.accent,
                         hint: "Puts this concept first in your next set",
                         action: onAgain)
            ActionButton(title: "Full page",
                         symbol: "book.fill",
                         isOn: false, tint: Palette.accent,
                         hint: "Opens the whole page with related concepts",
                         action: onPage)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 8)
        .floatingGlass(in: RoundedRectangle(cornerRadius: 26, style: .continuous), interactive: false)
        // The bar has a fixed height under the picture, so its labels stop
        // growing at the top of the measured range (§5b). VoiceOver reads
        // each one in full whatever its size.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    /// The concept's cluster, in the ring a reel draws round its creator.
    private var avatar: some View {
        ClusterPlate(systemImage: concept.area.symbol, size: 34)
            .padding(2)
            .background(Circle().fill(Palette.canvas))
            .overlay(Circle().strokeBorder(Palette.textPrimary, lineWidth: 1.5))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(concept.area.title) concept")
    }
}

/// One action on the bar: a glyph over a short label. Turning on pops the
/// glyph and blooms a ring.
private struct ActionButton: View {
    let title: String
    let symbol: String
    let isOn: Bool
    let tint: Color
    var accessibilityTitle: String?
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
            VStack(spacing: 3) {
                ZStack {
                    if bloom > 0 {
                        BloomRing(color: tint, size: 34, lineWidth: 1.5, reach: 1.5, duration: 0.45)
                            .id(bloom)
                    }
                    Image(systemName: symbol)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(isOn ? tint : Palette.textPrimary)
                        .scaleEffect(popped ? 1.22 : 1)
                        .frame(width: 34, height: 30)
                }
                Text(title)
                    .font(.appSans(10.5, weight: .semibold))
                    .foregroundStyle(Palette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle(scale: 0.9, haptic: false))
        .accessibilityLabel(accessibilityTitle ?? title)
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
            Divider().overlay(Palette.stroke)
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
        ZStack {
            VStack(spacing: 2) {
                Text(notes.isEmpty ? "Notes"
                     : "\(notes.count) note\(notes.count == 1 ? "" : "s")")
                    .font(.appHeadline)
                    .foregroundStyle(Palette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text("On \(concept.term). Only you can see these.")
                    .font(.appCaption)
                    .foregroundStyle(Palette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .padding(.horizontal, 56)
            HStack {
                Spacer()
                Button {
                    Haptics.tap()
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Palette.textPrimary)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Palette.cardSunken))
                        .hitTarget()
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close")
            }
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.top, 18)
        .padding(.bottom, 12)
    }

    private var empty: some View {
        VStack(spacing: 10) {
            Image(systemName: "ellipsis.bubble")
                .font(.system(size: 30, weight: .regular))
                .foregroundStyle(Palette.textSecondary)
                .decorative()
            Text("No notes yet")
                .font(.appHeadline)
                .foregroundStyle(Palette.textPrimary)
            Text("Write down what you want to remember about this concept.")
                .font(.appFootnote)
                .foregroundStyle(Palette.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var list: some View {
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    ForEach(notes) { note in
                        row(note).id(note.id)
                    }
                    Text("Hold a note to copy or delete it.")
                        .font(.appCaption)
                        .foregroundStyle(Palette.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 4)
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.vertical, 16)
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
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "person.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Palette.textSecondary)
                .frame(width: 34, height: 34)
                .background(Circle().fill(Palette.cardSunken))
                .decorative()
            VStack(alignment: .leading, spacing: 3) {
                Text("You")
                    .font(.appCaptionBold)
                    .foregroundStyle(Palette.textSecondary)
                Text(note.text)
                    .font(.appBody)
                    .foregroundStyle(Palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(note.createdAt.formatted(.relative(presentation: .named)))
                    .font(.appCaption)
                    .foregroundStyle(Palette.textSecondary)
            }
            Spacer(minLength: 0)
        }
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
            Divider().overlay(Palette.stroke)
            HStack(alignment: .bottom, spacing: 10) {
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
                        .background(Circle().fill(trimmed.isEmpty ? Palette.cardSunken : Palette.accent))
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
        .background(Palette.canvas)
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

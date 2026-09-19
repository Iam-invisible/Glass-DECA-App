//
//  AIProse.swift
//  LCVI DECA Study App
//
//  Model output, rendered as blocks rather than as one paragraph.
//
//  Everything the AI writes used to land in a single `Text`. A four-sentence
//  explanation, a five-sentence study plan and a set of roleplay tips all
//  arrived as one grey slab — because the prompts asked for flowing prose with
//  "no bullets, no headings", and the sanitiser deleted any list marker that
//  survived anyway. A student reading "why your answer is wrong, why B is
//  right, what to watch for" could not see where one of those ended and the
//  next began.
//
//  So the model is now asked for structure — labelled lines, numbered steps,
//  short bullets — and this is what draws it: a lead-in label in semibold, a
//  list as a list, a break where the model put one.
//
//  Three things here are decisions rather than plumbing:
//
//  • **It never fails closed.** Anything unrecognised is a paragraph, so a
//    model that ignores the format renders exactly as it did before. Nothing
//    is dropped and nothing can come out blank.
//  • **The line height is a ratio, not a number.** Manrope's own line box is
//    1.366 em, which is right for a label and tight for four sentences inside
//    a card. The extra is a `ScaledMetric`, so 1.55 em holds at every Dynamic
//    Type size instead of thinning back to 1.37 at AX5, where long text is
//    exactly where the reader needs the leading most.
//  • **A wall of text is broken up even so.** A lone paragraph of four or more
//    sentences is split at sentence boundaries — the case this exists to fix,
//    and the one a 1B local model still produces after being asked not to.
//

import SwiftUI

struct AIProse: View {

    /// The two sizes AI text is read at in this app: a card's main reading,
    /// and a labelled section inside a denser card. Both resolve to the same
    /// `Font.custom` calls as `.appCallout` and `.appFootnote`, so a plain
    /// paragraph renders byte-identically to the `Text` it replaced.
    enum Style {
        case body
        case compact

        var size: CGFloat { self == .body ? 16 : 13 }
        var textStyle: Font.TextStyle { self == .body ? .callout : .footnote }
        var font: Font { Font.custom(AppType.regular, size: size, relativeTo: textStyle) }
        var leadFont: Font { Font.custom(AppType.semibold, size: size, relativeTo: textStyle) }
    }

    private let text: String
    private let style: Style
    private let tint: Color

    /// 1.55 em of line height, a paragraph gap that is clearly larger than it,
    /// and a tighter gap between items of one list. All three scale with the
    /// text so the hierarchy survives Dynamic Type.
    @ScaledMetric private var lineLead: CGFloat
    @ScaledMetric private var blockGap: CGFloat
    @ScaledMetric private var itemGap: CGFloat

    init(_ text: String, style: Style = .body, tint: Color = Palette.textPrimary) {
        self.text = text
        self.style = style
        self.tint = tint
        _lineLead = ScaledMetric(wrappedValue: style.size * 0.18, relativeTo: style.textStyle)
        _blockGap = ScaledMetric(wrappedValue: style.size * 0.62, relativeTo: style.textStyle)
        _itemGap = ScaledMetric(wrappedValue: style.size * 0.38, relativeTo: style.textStyle)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: blockGap) {
            ForEach(Self.parse(text)) { block in
                switch block.kind {
                case .heading(let title):
                    Text(title)
                        .font(style.leadFont)
                        .foregroundStyle(tint)
                        .fixedSize(horizontal: false, vertical: true)

                case .paragraph(let lead, let body):
                    paragraph(lead: lead, body: body)

                case .list(let items):
                    VStack(alignment: .leading, spacing: itemGap) {
                        ForEach(items) { item in
                            row(item)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func paragraph(lead: String?, body: String) -> some View {
        sentence(lead: lead, body: body)
            .font(style.font)
            .foregroundStyle(tint)
            .lineSpacing(lineLead)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ item: Item) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: style.size * 0.44) {
            // An ordered marker is information and is read aloud; a dot is
            // decoration and would otherwise be announced as "bullet" before
            // every item (§5b).
            Text(item.marker ?? "•")
                .font(item.marker == nil ? style.font : style.leadFont)
                .foregroundStyle(Palette.textSecondary)
                .monospacedDigit()
                .accessibilityHidden(item.marker == nil)

            paragraph(lead: item.lead, body: item.text)
        }
        .accessibilityElement(children: .combine)
    }

    private func sentence(lead: String?, body: String) -> Text {
        guard let lead, !lead.isEmpty else { return Text(body) }
        // A font set on one side of a concatenation wins over the font applied
        // to the result, which is what lets the label stay semibold inside a
        // paragraph that is otherwise regular.
        let label = Text(lead + ":").font(style.leadFont)
        return body.isEmpty ? label : label + Text(" " + body)
    }
}

// MARK: - Parsing

extension AIProse {

    struct Block: Identifiable {
        let id: Int
        let kind: Kind

        enum Kind {
            case heading(String)
            case paragraph(lead: String?, text: String)
            case list([Item])
        }
    }

    struct Item: Identifiable {
        let id: Int
        /// `nil` draws a dot; anything else is the model's own numbering.
        let marker: String?
        let lead: String?
        let text: String
    }

    /// A label long enough to be a sentence is not a label. Measured against
    /// the longest one any prompt asks for — "Business concept missing" at 24.
    private static let leadLimit = 34

    /// Below this a single paragraph is just a paragraph. Four sentences of
    /// explanation run to roughly 280 characters, which is the shape this
    /// splits.
    private static let blobLimit = 240

    static func parse(_ raw: String) -> [Block] {
        let lines = raw.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        // A lead-in label only means something when the model wrote more than
        // one line. Inside a single paragraph a colon is punctuation — "you
        // need one thing: margin" is a sentence, not a label — and setting half
        // of it in semibold would be emphasis nobody asked for.
        let structured = lines.count > 1

        var blocks: [Block] = []
        var items: [Item] = []
        var next = 0

        func flushList() {
            guard !items.isEmpty else { return }
            blocks.append(Block(id: next, kind: .list(items)))
            next += 1
            items = []
        }

        for line in lines {
            // Checked before the single-item case, which would otherwise
            // swallow the "1)" and leave items 2 to 4 inline behind it.
            if let pieces = inlineList(line) {
                for (marker, rest) in pieces {
                    let (lead, body) = splitLead(rest, allowed: true)
                    items.append(Item(id: items.count, marker: marker, lead: lead, text: body))
                }
                continue
            }

            if let (marker, rest) = listItem(line) {
                // An item is structure already, so its own label is safe to
                // read as one however many lines the reply ran to.
                let (lead, body) = splitLead(rest, allowed: true)
                items.append(Item(id: items.count, marker: marker, lead: lead, text: body))
                continue
            }
            flushList()

            let (lead, body) = splitLead(line, allowed: structured)
            if let lead, body.isEmpty {
                blocks.append(Block(id: next, kind: .heading(lead)))
            } else {
                blocks.append(Block(id: next, kind: .paragraph(lead: lead, text: body)))
            }
            next += 1
        }
        flushList()
        return breakUpBlob(blocks)
    }

    /// `"- tip"` or `"2. step"` at the head of a line. Returns the marker to
    /// draw — `nil` for an unordered item, so every dot in the app is the
    /// app's own glyph rather than whichever character the model reached for.
    private static func listItem(_ line: String) -> (marker: String?, rest: String)? {
        let chars = Array(line)
        guard chars.count > 2 else { return nil }

        if "-–—*•".contains(chars[0]), chars[1] == " " {
            return (nil, String(chars.dropFirst(2)).trimmingCharacters(in: .whitespaces))
        }

        var digits = ""
        var index = 0
        while index < chars.count, chars[index].isNumber, digits.count < 2 {
            digits.append(chars[index])
            index += 1
        }
        guard !digits.isEmpty,
              index + 1 < chars.count,
              chars[index] == "." || chars[index] == ")",
              chars[index + 1] == " "
        else { return nil }

        return ("\(digits).", String(chars.dropFirst(index + 2)).trimmingCharacters(in: .whitespaces))
    }

    /// `"1) Restate the problem. 2) State your recommendation."` — a list
    /// written on one line, which is what both a model under a "no bullets"
    /// instruction and the app's own self-check copy produce. Returns the
    /// pieces, or `nil` when the line is ordinary prose.
    ///
    /// The numbering has to start at 1 at the head of the line and count up
    /// without gaps. That is what keeps "Sales fell in 2019. 3 of the four
    /// regions recovered." from being read as a list.
    private static func inlineList(_ line: String) -> [(marker: String, text: String)]? {
        let chars = Array(line)
        var cuts: [Int] = []
        var expected = 1
        var index = 0

        while index < chars.count {
            if chars[index].isNumber, index == 0 || chars[index - 1] == " " {
                var digits = ""
                var ahead = index
                while ahead < chars.count, chars[ahead].isNumber, digits.count < 2 {
                    digits.append(chars[ahead])
                    ahead += 1
                }
                if Int(digits) == expected,
                   ahead + 1 < chars.count,
                   chars[ahead] == "." || chars[ahead] == ")",
                   chars[ahead + 1] == " " {
                    cuts.append(index)
                    expected += 1
                    index = ahead + 2
                    continue
                }
            }
            index += 1
        }

        guard cuts.count >= 2, cuts[0] == 0 else { return nil }

        var pieces: [(marker: String, text: String)] = []
        for (position, start) in cuts.enumerated() {
            let end = position + 1 < cuts.count ? cuts[position + 1] : chars.count
            let piece = String(chars[start..<end]).trimmingCharacters(in: .whitespaces)
            guard let (marker, rest) = listItem(piece), !rest.isEmpty else { return nil }
            pieces.append((marker ?? "\(position + 1).", rest))
        }
        return pieces
    }

    /// `"Exam tip: keep the margin formula straight"` → a bold lead-in and its
    /// sentence. The guards are what stop an ordinary sentence with a colon in
    /// it — "you need one thing: margin" — from growing a heading.
    private static func splitLead(_ line: String, allowed: Bool) -> (String?, String) {
        guard allowed, let colon = line.firstIndex(of: ":") else { return (nil, line) }

        let label = String(line[line.startIndex..<colon]).trimmingCharacters(in: .whitespaces)
        let rest = String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespaces)

        guard label.count >= 3,
              label.count <= leadLimit,
              label.split(separator: " ").count <= 5,
              !label.contains(where: { ".!?,;\"".contains($0) })
        else { return (nil, line) }

        return (label, rest)
    }

    /// The failure this file exists for: one paragraph, four or more sentences,
    /// no structure at all. Split into pairs of sentences, which is a shape a
    /// reader can find their place in — one sentence per line would read as a
    /// list of unrelated facts.
    private static func breakUpBlob(_ blocks: [Block]) -> [Block] {
        guard blocks.count == 1, case .paragraph(let lead, let text) = blocks[0].kind else { return blocks }
        let parts = sentences(text)
        guard parts.count >= 4, text.count > blobLimit else { return blocks }

        var out: [Block] = []
        var carry = lead
        var index = 0
        while index < parts.count {
            let chunk = parts[index..<min(index + 2, parts.count)].joined(separator: " ")
            out.append(Block(id: out.count, kind: .paragraph(lead: carry, text: chunk)))
            carry = nil
            index += 2
        }
        return out
    }

    /// Splits on terminal punctuation followed by whitespace and a capital.
    /// Requiring the capital is what keeps "$3,086.40 is the present value"
    /// and "12.5% margin" in one piece.
    static func sentences(_ text: String) -> [String] {
        var out: [String] = []
        var current = ""
        let chars = Array(text)
        var index = 0

        while index < chars.count {
            current.append(chars[index])

            if ".!?".contains(chars[index]) {
                var ahead = index + 1
                while ahead < chars.count, chars[ahead] == " " { ahead += 1 }
                if ahead > index + 1, ahead < chars.count, chars[ahead].isUppercase {
                    out.append(current.trimmingCharacters(in: .whitespaces))
                    current = ""
                    index = ahead
                    continue
                }
            }
            index += 1
        }

        let tail = current.trimmingCharacters(in: .whitespaces)
        if !tail.isEmpty { out.append(tail) }
        return out
    }
}

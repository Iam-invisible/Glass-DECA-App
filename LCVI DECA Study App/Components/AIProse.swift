//
//  AIProse.swift
//  LCVI DECA Study App
//
//  Draws what the models write. A labelled answer becomes titled parts, each
//  with its own heading, and steps become a numbered list. Unknown formats fall
//  back to paragraphs; long single paragraphs split at sentence boundaries.
//

import SwiftUI

struct AIProse: View {

    private static let size: CGFloat = 16
    private static let font = Font.custom(AppType.regular, size: size, relativeTo: .callout)
    private static let leadFont = Font.custom(AppType.semibold, size: size, relativeTo: .callout)

    private let text: String
    /// Gives each label its own line and symbol. Off inside a report, where the
    /// card already has a heading and a label is part of its sentence.
    private let isTitled: Bool

    /// Scaled spacing keeps the same hierarchy at larger Dynamic Type sizes.
    @ScaledMetric(relativeTo: .callout) private var lineLead: CGFloat = 16 * 0.18
    @ScaledMetric(relativeTo: .callout) private var blockGap: CGFloat = 10
    @ScaledMetric(relativeTo: .callout) private var itemGap: CGFloat = 12
    @ScaledMetric(relativeTo: .callout) private var badge: CGFloat = 26
    @ScaledMetric(relativeTo: .callout) private var symbolWidth: CGFloat = 18

    init(_ text: String, isTitled: Bool = false) {
        self.text = text
        self.isTitled = isTitled
    }

    var body: some View {
        Group {
            if isTitled {
                VStack(alignment: .leading, spacing: 20) {
                    ForEach(Self.parts(of: text)) { part in
                        if part.mark?.isAside == true {
                            titled(part)
                                .padding(14)
                                .background(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                                    .fill(Palette.accentSoft))
                        } else {
                            titled(part)
                        }
                    }
                }
            } else {
                blocks(Self.parse(text))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func titled(_ part: Part) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            if let title = part.title {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if let mark = part.mark {
                        Image(systemName: mark.symbol)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(mark.tint)
                            // One width, so every heading starts at the same place.
                            .frame(width: symbolWidth)
                            .decorative()
                    }
                    Text(title)
                        .font(Self.leadFont)
                        .foregroundStyle(Palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                // A list needs more room under its heading than a sentence does.
                .padding(.bottom, part.opensWithList ? 5 : 0)
            }
            blocks(part.blocks)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func blocks(_ blocks: [Block]) -> some View {
        VStack(alignment: .leading, spacing: blockGap) {
            ForEach(blocks) { block in
                switch block.kind {
                case .heading(let title):
                    Text(title)
                        .font(Self.leadFont)
                        .foregroundStyle(Palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                case .paragraph(let lead, let body):
                    paragraph(sentence(lead: lead, body: body))

                case .list(let items):
                    VStack(alignment: .leading, spacing: itemGap) {
                        ForEach(items) { item in
                            row(item)
                        }
                    }
                }
            }
        }
    }

    private func paragraph(_ text: Text) -> some View {
        text
            .font(Self.font)
            .foregroundStyle(Palette.textPrimary)
            .lineSpacing(lineLead)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ item: Item) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            // Numbered markers are read aloud; decorative dots are hidden.
            if let marker = item.marker {
                Text(marker.trimmingCharacters(in: CharacterSet(charactersIn: ".")))
                    .font(.appCaptionBold)
                    .foregroundStyle(Palette.accent)
                    .monospacedDigit()
                    .frame(width: badge, height: badge)
                    .background(Circle().fill(Palette.accentSoft))
            } else {
                Text("•")
                    .font(Self.font)
                    .foregroundStyle(Palette.textSecondary)
                    .accessibilityHidden(true)
            }

            if let lead = item.lead, item.marker != nil, !item.text.isEmpty {
                // The step's name first, so the list can be read by its names.
                VStack(alignment: .leading, spacing: 2) {
                    paragraph(Text(lead).font(Self.leadFont))
                    paragraph(Text(Self.capitalised(item.text)))
                }
            } else {
                paragraph(sentence(lead: item.lead, body: item.text))
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func sentence(lead: String?, body: String) -> Text {
        guard let lead, !lead.isEmpty else { return Text(body) }
        // A font set on one side of a concatenation wins over the font applied
        // to the result, which is what lets the label stay semibold inside a
        // paragraph that is otherwise regular.
        let label = Text(lead + ":").font(Self.leadFont)
        return body.isEmpty ? label : label + Text(" " + body)
    }
}

// MARK: - Titled parts

extension AIProse {

    /// The symbol beside a label the app asks for (`AIAnswerShape`).
    struct Mark {
        let symbol: String
        let tint: Color
        /// Drawn on its own soft panel, apart from the explanation above it.
        var isAside = false

        static func of(_ title: String) -> Mark? {
            switch title.lowercased() {
            case "where you went wrong": return Mark(symbol: "xmark.circle.fill", tint: Palette.danger)
            case "why it works":         return Mark(symbol: "checkmark.circle.fill", tint: Palette.success)
            case "watch out for":        return Mark(symbol: "exclamationmark.triangle.fill", tint: Palette.emphasis)
            case "exam tip", "the idea behind it":
                return Mark(symbol: "lightbulb.fill", tint: Palette.accent, isAside: true)
            case "build it around":      return Mark(symbol: "square.stack.3d.up.fill", tint: Palette.accent)
            case "lead with":            return Mark(symbol: "flag.fill", tint: Palette.accent)
            case "judges reward":        return Mark(symbol: "star.fill", tint: Palette.accent, isAside: true)
            case "biggest gap":          return Mark(symbol: "scope", tint: Palette.emphasis)
            case "what to do":           return Mark(symbol: "checklist", tint: Palette.accent)
            case let title where title.hasPrefix("why ") && title.hasSuffix(" is right"):
                return Mark(symbol: "checkmark.circle.fill", tint: Palette.success)
            default: return nil
            }
        }
    }

    /// A label and everything written under it.
    struct Part: Identifiable {
        let id: Int
        let title: String?
        var blocks: [Block]

        var mark: Mark? { title.flatMap { Mark.of($0) } }
        var opensWithList: Bool {
            if case .list = blocks.first?.kind { return true }
            return false
        }
    }

    static func parts(of raw: String) -> [Part] {
        var parts: [Part] = []
        for block in parse(raw) {
            switch block.kind {
            case .heading(let title):
                parts.append(Part(id: parts.count, title: title, blocks: []))
            case .paragraph(let lead?, let text):
                let body = Block(id: block.id, kind: .paragraph(lead: nil, text: capitalised(text)))
                parts.append(Part(id: parts.count, title: lead, blocks: [body]))
            case .paragraph, .list:
                if parts.isEmpty { parts.append(Part(id: 0, title: nil, blocks: [])) }
                parts[parts.count - 1].blocks.append(block)
            }
        }
        return parts
    }

    /// The models often carry on in lower case after a label's colon, which
    /// reads as a mistake once the label is a heading.
    static func capitalised(_ text: String) -> String {
        text.prefix(1).uppercased() + text.dropFirst()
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

    /// Rejects sentence-length text as a lead-in label.
    private static let leadLimit = 34

    /// Only long single paragraphs are split automatically.
    private static let blobLimit = 240

    static func parse(_ raw: String) -> [Block] {
        let lines = raw.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        // A lead-in label only means something when the model wrote more than
        // one line. Inside a single paragraph a colon is punctuation; "you
        // need one thing: margin" is a sentence, not a label, and setting half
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
    /// draw; `nil` for an unordered item, so every dot in the app is the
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

    /// Parses a one-line numbered list only when it starts at 1 and counts up.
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
    /// it; "you need one thing: margin"; from growing a heading.
    private static func splitLead(_ line: String, allowed: Bool) -> (String?, String) {
        guard allowed, let colon = line.firstIndex(of: ":") else { return (nil, line) }

        // A label's colon ends the line or is followed by a space. One inside
        // a figure, as in "a current ratio of 2:1" or "9:30", is not a label,
        // and splitting there set half a finance figure in semibold.
        let after = line.index(after: colon)
        guard after == line.endIndex || line[after].isWhitespace else { return (nil, line) }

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
    /// reader can find their place in; one sentence per line would read as a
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

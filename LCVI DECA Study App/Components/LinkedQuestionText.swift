//
//  LinkedQuestionText.swift
//  LCVI DECA Study App
//
//  A question stem whose key words open concept pages. The words are links in
//  an `AttributedString`, drawn in white with an underline, and a tap is
//  caught by an `OpenURLAction` rather than leaving the app. Both are iOS 15,
//  and VoiceOver lists them in its Links rotor without any extra work.
//
//  A link marked `tested` would explain the very thing the question asks, so it
//  stays plain text until the question is answered (Scripts/build_concepts.py).
//

import SwiftUI

struct LinkedQuestionText: View {
    let text: String
    let links: [ConceptLink]
    /// True once the question is answered: tested links switch on.
    var revealed: Bool
    var onOpen: (Concept) -> Void

    static let scheme = "glass-concept"

    var body: some View {
        Text(attributed)
            .font(.appStem)
            // On cobalt in both schemes, so the links are told apart by their
            // underline alone.
            .foregroundStyle(.white)
            .tint(.white)
            .environment(\.openURL, OpenURLAction { url in
                guard url.scheme == Self.scheme,
                      let id = url.host,
                      let concept = ConceptLibrary.concept(id) else { return .discarded }
                Haptics.tap()
                onOpen(concept)
                return .handled
            })
            .accessibilityHint(activeLinks.isEmpty ? ""
                               : "Underlined words open a short explanation. Use the Links rotor to reach them.")
    }

    private var activeLinks: [ConceptLink] {
        links.filter { revealed || !$0.tested }
    }

    private var attributed: AttributedString {
        var result = AttributedString(text)
        for link in activeLinks {
            guard let range = Self.wordRange(of: link.surface, in: text),
                  let url = URL(string: "\(Self.scheme)://\(link.conceptID)") else { continue }
            let lower = result.index(result.startIndex,
                                     offsetByCharacters: text.distance(from: text.startIndex, to: range.lowerBound))
            let upper = result.index(lower, offsetByCharacters: link.surface.count)
            result[lower..<upper].link = url
            result[lower..<upper].underlineStyle = .single
        }
        return result
    }

    /// The first whole-word occurrence, matching the builder's own search, so
    /// "lean" never lights up inside "clean". A stem the student has edited
    /// may no longer hold the word, and then there is simply no link.
    static func wordRange(of surface: String, in text: String) -> Range<String.Index>? {
        var start = text.startIndex
        while let range = text.range(of: surface, range: start..<text.endIndex) {
            let before = range.lowerBound > text.startIndex ? text[text.index(before: range.lowerBound)] : nil
            let after = range.upperBound < text.endIndex ? text[range.upperBound] : nil
            if !isWordCharacter(before) && !isWordCharacter(after) { return range }
            start = text.index(after: range.lowerBound)
        }
        return nil
    }

    private static func isWordCharacter(_ character: Character?) -> Bool {
        guard let character else { return false }
        return character.isLetter || character.isNumber || character == "-" || character == "_"
    }
}

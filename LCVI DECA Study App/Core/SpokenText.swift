//
//  SpokenText.swift
//  LCVI DECA Study App
//
//  How written text is read aloud. Speech skips ÷ and × or names them oddly,
//  and reads "$1.2M" and "Q3" letter by letter.
//

import Foundation

enum SpokenText {
    /// A formula in words: "Current ratio equals current assets divided by
    /// current liabilities".
    static func formula(_ text: String) -> String {
        var out = text
        // Brackets change what a formula means, so each one is heard.
        for (written, spoken) in [
            ("ADR", "average daily rate"), ("CAC", "customer acquisition cost"),
            ("(%)", "in percent"), (" % ×", " percent times"), ("%", " percent"),
            ("^Years", " to the power of years, "), ("^Year", " to the power of the year, "),
            ("^Periods", " to the power of periods, "), ("^", " to the power of "),
            ("(", ", open bracket, "), (")", ", close bracket, "),
            ("÷", "divided by"), ("×", "times"), ("−", "minus"), ("+", "plus"),
            ("≈", "is about"), ("=", "equals"), (";", ".")
        ] { out = out.replacingOccurrences(of: written, with: spoken) }
        return tidy(out)
    }

    /// Prose from a concept page.
    static func prose(_ text: String) -> String {
        var out = text
        for (written, spoken) in [
            ("÷", " divided by "), ("×", " times "), ("−", " minus "), ("≈", " is about "), (" = ", " equals "),
            (" + ", " plus "), ("%", " percent"), ("/", " or ")
        ] { out = out.replacingOccurrences(of: written, with: spoken) }
        return tidy(out)
    }

    private static func tidy(_ text: String) -> String {
        var out = text.replacingOccurrences(of: "  +", with: " ", options: .regularExpression)
        out = out.replacingOccurrences(of: " ([,.;:])", with: "$1", options: .regularExpression)
        out = out.replacingOccurrences(of: ",([ ]*,)+", with: ",", options: .regularExpression)
        out = out.replacingOccurrences(of: ",\\.", with: ".", options: .regularExpression)
        return out.trimmingCharacters(in: CharacterSet(charactersIn: " ,"))
    }
}

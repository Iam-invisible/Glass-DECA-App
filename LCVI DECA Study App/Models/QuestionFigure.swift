//
//  QuestionFigure.swift
//  LCVI DECA Study App
//
//  A chart a question carries: a control chart, a Pareto chart, a break-even
//  chart and so on. Data, not an image, so it costs a few hundred bytes and the
//  app draws it in the theme and at the student's text size
//  (Components/QuestionFigureView.swift). The schema and its checks live in
//  Scripts/figures.py; change the two together.
//
//  Only bundled questions carry one, keyed by the question's stable id in
//  Data/Generated/QuestionFigures.json. Nothing is stored in Core Data, so a
//  figure needs no migration and never travels in a backup.
//

import Foundation

struct QuestionFigure: Decodable, Hashable {
    enum Kind: String, Decodable {
        case control, pareto, bar, histogram, line, breakEven, supplyDemand, table
    }

    struct Series: Decodable, Hashable {
        let name: String
        let values: [Double]
    }

    let type: Kind
    let title: String
    /// Everything VoiceOver says about the chart, values included.
    let summary: String

    var labels: [String]?
    var values: [Double]?
    var center: Double?
    var ucl: Double?
    var lcl: Double?
    var categories: [String]?
    var counts: [Double]?
    var bins: [String]?
    var series: [Series]?
    var fixedCost: Double?
    var variableCost: Double?
    var price: Double?
    var maxUnits: Double?
    var supply: [[Double]]?
    var demand: [[Double]]?
    var shiftedSupply: [[Double]]?
    var shiftedDemand: [[Double]]?
    var columns: [String]?
    var rows: [[String]]?
    var xLabel: String?
    var yLabel: String?

    /// The chart for a bundled question, if it has one.
    static func forQuestion(_ id: UUID) -> QuestionFigure? {
        ExpandedContent.figures[id]
    }
}

/// A figure that fails to decode (a type this build does not know, a field of
/// the wrong shape) becomes no figure, rather than failing the whole file.
struct LenientFigure: Decodable {
    let value: QuestionFigure?
    init(from decoder: Decoder) throws {
        value = try? QuestionFigure(from: decoder)
    }
}

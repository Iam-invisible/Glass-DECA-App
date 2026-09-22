//
//  SeedRoleplays.swift
//  LCVI DECA Study App
//
//  Original practice scenarios based on DECA roleplay formats, not official
//  DECA content. Scenarios are grouped by cluster and event format.
//

import Foundation

/// The Ontario event formats with a live judged interaction. Prepared written
/// events present submitted work, so they do not appear here.
enum RoleplayFormat {
    case principles
    case individualSeries
    case teamDecisionMaking
    case personalFinancialLiteracy
    case professionalSelling

    /// What the student sees on the scenario card.
    var label: String {
        switch self {
        case .principles:                 return "Principles"
        case .individualSeries:           return "Individual Series"
        case .teamDecisionMaking:         return "Team Decision Making"
        case .personalFinancialLiteracy:  return "Personal Financial Literacy"
        case .professionalSelling:        return "Professional Selling"
        }
    }

    /// Minutes of preparation the real event allows.
    var prepMinutes: Int {
        switch self {
        case .teamDecisionMaking: return 30
        default:                  return 10
        }
    }

    /// Minutes in front of the judge.
    var presentMinutes: Int {
        switch self {
        case .teamDecisionMaking, .professionalSelling: return 15
        default:                                        return 10
        }
    }
}

/// Builds a scenario using the timing for its event format. This stays internal
/// so the cluster extensions in other files can use it.
func rp(_ key: String,
        _ title: String,
        _ cluster: DECACluster,
        _ format: RoleplayFormat,
        _ difficulty: Difficulty,
        situation: String,
        userRole: String,
        judgeRole: String,
        pis: [String]) -> RoleplayPromptData {
    RoleplayPromptData(
        id: UUID.stable("roleplay-\(key)"),
        title: title,
        cluster: cluster,
        eventType: format.label,
        situation: situation,
        userRole: userRole,
        judgeRole: judgeRole,
        performanceIndicators: pis,
        difficulty: difficulty,
        prepMinutes: format.prepMinutes,
        presentMinutes: format.presentMinutes,
        isSample: true
    )
}

enum SeedRoleplays {

    /// Every bundled scenario. The cluster arrays are defined in
    /// Data/Roleplays/SeedRoleplays+<Cluster>.swift.
    static let all: [RoleplayPromptData] = marketing + finance + hospitality
        + businessManagement + entrepreneurship + personalFinancialLiteracy
        + ExpandedContent.roleplays

    static func prompts(for cluster: DECACluster) -> [RoleplayPromptData] {
        all.filter { $0.cluster == cluster }
    }
}

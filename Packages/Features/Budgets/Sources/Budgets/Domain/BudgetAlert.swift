import Foundation

/// Something worth a notification, once per budget and month.
struct BudgetAlert: Codable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable {
        case near
        case reached
    }

    let category: String
    let month: String
    let kind: Kind

    /// Also the notification's identifier, so the same alert can never be in the list twice.
    var id: String { "budget.\(month).\(category).\(kind.rawValue)" }
}

/// What the person wants to be told, and when not.
struct AlertSettings: Codable, Equatable, Sendable {
    var isNearOn = true
    var isReachedOn = true
    var quietHours = QuietHours()

    func wants(_ kind: BudgetAlert.Kind) -> Bool { kind == .near ? isNearOn : isReachedOn }
}

enum AlertRules {
    struct Plan: Equatable {
        /// At most one per budget: the stronger one replaces the weaker one.
        var post: [BudgetAlert] = []
        /// No longer true, or replaced.
        var remove: [BudgetAlert] = []
        /// Everything that is true now, to compare with the next time, and what was given in the month before.
        var known: Set<BudgetAlert> = []
    }

    /// Compares what is true now with what was true before. An alert that stops being true is forgotten, for example
    /// after a refund or a higher limit, so it is given again if it comes back. One that is switched off is
    /// remembered but not given, so switching it on does not tell old news.
    static func plan(
        for overview: BudgetOverview, known: Set<BudgetAlert>, settings: AlertSettings
    ) -> Plan {
        var plan = Plan()
        for item in overview.items {
            let near = BudgetAlert(category: item.budget.category, month: overview.month.key, kind: .near)
            let reached = BudgetAlert(category: item.budget.category, month: overview.month.key, kind: .reached)
            switch item.level {
            case .fine: continue
            case .near:
                plan.known.insert(near)
                // Coming down from the limit is no news.
                if !known.contains(near), settings.wants(.near) { plan.post.append(near) }
            case .reached:
                plan.known.formUnion([near, reached])
                if known.contains(reached) { continue }
                if settings.wants(.reached) {
                    plan.post.append(reached)
                    if known.contains(near) { plan.remove.append(near) }
                } else if !known.contains(near), settings.wants(.near) {
                    plan.post.append(near)
                }
            }
        }
        // An alert of last month stays true. One from its last evening may still wait for the quiet hours to end, and
        // someone who flies west on the first is in last month again. Keys sort like dates.
        let earlier = known.filter { $0.month != overview.month.key }
        plan.known.formUnion(earlier.filter { $0.month >= overview.month.previousKey })
        plan.remove += known.subtracting(earlier).subtracting(plan.known).sorted { $0.id < $1.id }
        return plan
    }
}

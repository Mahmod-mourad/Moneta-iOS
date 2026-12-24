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
        /// What the person was told, or will be at the end of the quiet hours, as long as it is true. With it what they
        /// were told in the month before.
        var known: Set<BudgetAlert> = []
    }

    fileprivate struct Told {
        let known: Set<BudgetAlert>
        let waiting: Set<String>

        func wasSeen(_ alert: BudgetAlert) -> Bool { known.contains(alert) && !waiting.contains(alert.id) }
    }

    /// Compares what is true now with what the person was told. An alert that stops being true is forgotten, for example
    /// after a refund or a higher limit, so it is given again if it comes back. One that was never told, because it was
    /// switched off or taken back while it waited, is given when it is wanted again and still true.
    ///
    /// - Parameter waiting: The ids of those that iOS holds until the quiet hours end. Nobody has seen them yet.
    static func plan(
        for overview: BudgetOverview, known: Set<BudgetAlert>, settings: AlertSettings, waiting: Set<String> = []
    ) -> Plan {
        var plan = Plan()
        let told = Told(known: known, waiting: waiting)
        for item in overview.items {
            let near = BudgetAlert(category: item.budget.category, month: overview.month.key, kind: .near)
            let reached = BudgetAlert(category: item.budget.category, month: overview.month.key, kind: .reached)
            switch item.level {
            case .fine: continue
            case .near:
                // Coming down from the limit is no news to someone who was told about the limit.
                if known.contains(near) || told.wasSeen(reached) {
                    plan.known.insert(near)
                } else if settings.wants(.near) {
                    plan.give(near)
                }
            case .reached:
                plan.add(reached, over: near, told: told, settings: settings)
            }
        }
        // An alert of last month stays true. One from its last evening may still wait for the quiet hours to end, and
        // someone who flies west on the first is in last month again. Keys sort like dates.
        let earlier = known.filter { $0.month != overview.month.key }
        let categories = Set(overview.items.map(\.budget.category))
        // But nobody wants to hear in the morning about a budget that they removed at night.
        let orphans = earlier.filter { waiting.contains($0.id) && !categories.contains($0.category) }
        plan.known.formUnion(earlier.subtracting(orphans).filter { $0.month >= overview.month.previousKey })
        let gone = known.subtracting(earlier).union(orphans).subtracting(plan.known).subtracting(plan.remove)
        plan.remove += gone.sorted { $0.id < $1.id }
        return plan
    }
}

private extension AlertRules.Plan {
    /// The limit is reached. The warning before it goes from the list, and is remembered only if somebody saw it.
    mutating func add(
        _ reached: BudgetAlert, over near: BudgetAlert, told: AlertRules.Told, settings: AlertSettings
    ) {
        let hasNear = told.known.contains(near)
        if told.wasSeen(near) { known.insert(near) }
        if told.known.contains(reached) {
            known.insert(reached)
        } else if settings.wants(.reached) {
            give(reached)
            if hasNear { remove.append(near) }
        } else if hasNear {
            known.insert(near)
        } else if settings.wants(.near) {
            give(near)
        }
    }

    mutating func give(_ alert: BudgetAlert) {
        post.append(alert)
        known.insert(alert)
    }
}

import XCTest

/// Apple's accessibility audit of what is on screen, with one set of rules for every UI test.
///
/// Contrast is checked first and by itself: the other checks change the text size, the page moves, and the colours
/// would then be read next to the words and not in them.
///
/// What is not reported is printed as `AUDIT-SUPPRESSED|...`:
/// - contrast and clipping of something that is partly under a bar or outside the window. The bars are translucent
///   and content scrolls under them, so the audit reads the blur as the background;
/// - contrast of a disabled control, which WCAG exempts;
/// - "text does not grow" on lists and forms at the normal size. The audit says it of rows that do grow. The same
///   screens are checked for it at the largest size, where only the buttons of the system's bars are excused;
/// - what is listed by its text, see `Excuse`.
///
/// A "potentially inaccessible text" without an element is looked up in the picture, see `TextsInPicture`. Not in
/// Arabic, which the recognition of text reads wrong: there it is only printed, as `AUDIT-UNNAMED|...`.
@MainActor
struct ScreenAudit {
    /// One finding that a person compared with the picture. By its text, so that the same finding elsewhere fails.
    struct Excuse {
        let type: XCUIAccessibilityAuditType
        /// The whole label, or its beginning and "…". Nil is a finding that names no element.
        let label: String?

        init(_ type: XCUIAccessibilityAuditType, _ label: String?) { (self.type, self.label) = (type, label) }

        func covers(_ other: String?) -> Bool {
            guard let label, let other else { return label == nil && other == nil }
            return label.hasSuffix("…") ? other.hasPrefix(String(label.dropLast())) : other == label
        }
    }

    let app: XCUIApplication
    /// Printed in front of every line.
    let screen: String
    var excuses: [Excuse] = []
    /// False for a list or a form at the normal size, whose largest size has a test of its own.
    var checksTextSize = true
    var isArabic = false
    /// Words in the picture that VoiceOver does not get on purpose.
    var silentWords: (String) -> Bool = { _ in false }

    func run() {
        // A sheet has a bar of its own over the one of the page. Above a bar at the top is the blur of the status bar.
        let bars = app.tabBars.allElementsBoundByIndex.map { $0.frame.insetBy(dx: 0, dy: -30) }
            + app.navigationBars.allElementsBoundByIndex.map { bar in
                CGRect(x: bar.frame.minX, y: 0, width: bar.frame.width, height: bar.frame.maxY + 30)
            }
        let window = app.windows.firstMatch.frame
        var hasUnnamedText = false
        for types in [XCUIAccessibilityAuditType.contrast, .all.subtracting(.contrast)] {
            do {
                try app.performAccessibilityAudit(for: types) { issue in
                    let label = issue.element?.label
                    let name = label ?? "? " + issue.detailedDescription
                    let line = "\(screen)|\(issue.compactDescription)|\(name)|\(issue.element?.frame ?? .zero)"
                    if issue.auditType == .elementDetection, label == nil {
                        hasUnnamedText = true
                        print("AUDIT-UNNAMED|\(line)")
                    } else if isCovered(issue, bars, window) || isExcused(issue) {
                        print("AUDIT-SUPPRESSED|\(line)")
                    } else {
                        print("AUDIT|\(line)")
                        XCTFail(line)
                    }
                    return true
                }
            } catch {
                XCTFail("The audit could not run on \(screen): \(error)")
            }
        }
        if hasUnnamedText, !isArabic { compareWithThePicture() }
    }

    private func isCovered(_ issue: XCUIAccessibilityAuditIssue, _ bars: [CGRect], _ window: CGRect) -> Bool {
        guard issue.auditType == .contrast || issue.auditType == .textClipped, let element = issue.element else {
            return false
        }
        if issue.auditType == .contrast, !element.isEnabled { return true }
        return bars.contains { $0.intersects(element.frame) } || !window.contains(element.frame)
    }

    private func isExcused(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        if issue.auditType == .dynamicType, !checksTextSize { return true }
        return (excuses + Self.everywhere).contains {
            $0.type == issue.auditType && $0.covers(issue.element?.label)
        }
    }

    /// Whole in the pictures of every language and size.
    private static let everywhere: [Excuse] = [
        // A date that counts by itself. The finding comes and goes with the number of seconds.
        "Updated …", "Aktualisiert …", "آخر تحديث …",
        "Die Sprache ändert sich sofort…", "Hilft, Fragen auf Englisch zu lesen…", "Mit Demokursen umgerechnet…",
        "Verdeckt Beträge in der App…", "Referenznummer", "Prüfe Betrag und Empfänger…",
        "Dieses iPhone speichert deinen Namen…", "Die App spricht nur mit dem Server…", "Demobank: Es wird kein…",
        "Die App zählt, welche Bildschirme…", "Deine Fragen zu Ausgaben…", "Du hast mehr ausgegeben als im…",
        "Du hast weniger ausgegeben als im…", "بقالة"
    ].map { Excuse(.textClipped, $0) }

    /// The buttons in the bar of a sheet. iOS limits their size, and shows them large when they are held.
    static let barButtons = ["Cancel", "Save", "Close", "Abbrechen", "Sichern", "Schließen", "إلغاء", "حفظ", "إغلاق"]
        .map { Excuse(.dynamicType, $0) }

    private func compareWithThePicture() {
        do {
            for word in try TextsInPicture.missing(in: app) where !silentWords(word) {
                XCTFail("\(screen): VoiceOver does not get \"\(word)\"")
            }
        } catch {
            XCTFail("The picture of \(screen) could not be read: \(error)")
        }
    }
}

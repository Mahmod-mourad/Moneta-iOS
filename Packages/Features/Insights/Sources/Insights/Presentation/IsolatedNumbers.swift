import SwiftUI

extension String {
    /// For words that were written elsewhere. In an Arabic sentence the phone orders the pieces of
    /// "200.17 EUR, 551.29 USD" from the right one by one, and then 200.17 stands beside USD. Here each amount, day or
    /// time becomes one piece that nothing can come into.
    var withIsolatedNumbers: String {
        replacing(Self.number) { "\u{2066}\($0.output)\u{2069}" }
    }

    /// A number with its currency on either side of it, a day such as 2026-11-30, or a time.
    private static var number: Regex<Substring> {
        // Extended, so spaces here are not part of it.
        #/
        (?: \p{Sc} | [A-Z]{3}[\u{20}\u{A0}] )?
        [-+]? \p{Nd} (?: [\p{Nd}.,:\/\-]* \p{Nd} )?
        (?: % | [\u{20}\u{A0}]? (?: \p{Sc} | [A-Z]{3}\b ) )?
        /#
    }
}

import Foundation

/// Italiano se è la prima lingua del Mac, altrimenti inglese.
enum Lingua {
    static var italiana = Locale.preferredLanguages.first?.hasPrefix("it") ?? false
    static var locale: Locale { italiana ? Locale(identifier: "it_IT") : .current }
}

func T(_ it: String, _ en: String) -> String { Lingua.italiana ? it : en }

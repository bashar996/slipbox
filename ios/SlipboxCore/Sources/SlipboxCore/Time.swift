// Relative times (handover section 9): the compact wording of ago() in logic/slipbox-core.js,
// returned as a value so the String Catalog can word it per language (Arabic forms in AGOW).

import Foundation

public let minuteMs: Millis = 60_000
public let dayMs: Millis = 86_400_000

/// The clock in milliseconds since 1970. Inject a fixed one in tests.
public typealias Clock = @Sendable () -> Millis
public let systemClock: Clock = { Millis((Date().timeIntervalSince1970 * 1000).rounded()) }

public enum Ago: Equatable, Sendable {
    case justNow
    case minutes(Int)
    case hours(Int)
    case days(Int)
    case months(Int)

    /// The web app's English wording: "just now", "5 min ago", "3 h ago", "1 day ago", "2 months ago".
    public var english: String {
        switch self {
        case .justNow: return "just now"
        case .minutes(let m): return "\(m) min ago"
        case .hours(let h): return "\(h) h ago"
        case .days(let d): return "\(d) day\(d > 1 ? "s" : "") ago"
        case .months(let m): return "\(m) months ago"
        }
    }
}

/// JavaScript's Math.round: halves round up.
func jsRound(_ x: Double) -> Int { Int((x + 0.5).rounded(.down)) }

/// How long ago `ts` was, as ago() words it.
public func ago(_ ts: Millis, now: Millis) -> Ago {
    let m = jsRound(Double(now - ts) / Double(minuteMs))
    if m < 1 { return .justNow }
    if m < 60 { return .minutes(m) }
    let h = jsRound(Double(m) / 60)
    if h < 24 { return .hours(h) }
    let d = jsRound(Double(h) / 24)
    if d < 45 { return .days(d) }
    return .months(jsRound(Double(d) / 30))
}

/// The age of a fleeting slip in whole days, and whether it is going stale (four days or more).
public func slipAge(_ slip: Fleeting, now: Millis) -> (days: Int, stale: Bool) {
    let days = Int((now - slip.ts) / dayMs)
    return (days, days >= 4)
}

/// The five thinking prompts shown under a note when coaching is strong.
public let thinkingPrompts = [
    "What would someone who disagrees with this say?",
    "What does this explain that you couldn't explain before?",
    "Which note you already have does this contradict?",
    "If this is true, what follows from it?",
    "Where else have you seen the same pattern?"
]

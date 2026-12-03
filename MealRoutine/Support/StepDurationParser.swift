import Foundation

/// A duration named in a cooking step, such as "15 dk" or "1 saat".
struct StepDuration: Equatable, Sendable {
    var seconds: Int
    /// The slice of the step that named this duration, trimmed.
    var source: String

    var chipTitle: String { StepDurationParser.chipTitle(seconds: seconds) }
}

/// Pulls cook times out of plain step text. No clock is invented when the step names none.
enum StepDurationParser {
    static func durations(in text: String) -> [StepDuration] {
        let folded = text.lowercased(with: Locale(identifier: "tr_TR"))
        guard (folded as NSString).length == (text as NSString).length else { return [] }
        var found = phraseMatches(in: text, folded: folded)
        found.append(contentsOf: numericMatches(in: text, folded: folded))
        found.sort { $0.location < $1.location }
        return mergeAdjacent(found, folded: folded, original: text).map {
            StepDuration(seconds: $0.seconds, source: $0.source)
        }
    }

    static func chipTitle(seconds: Int) -> String {
        let total = max(seconds, 0)
        if total == 0 { return "0 dk" }
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 && minutes == 0 && secs == 0 {
            return "\(hours) saat"
        }
        var parts: [String] = []
        if hours > 0 { parts.append("\(hours) sa") }
        if minutes > 0 { parts.append("\(minutes) dk") }
        if secs > 0 && hours == 0 { parts.append("\(secs) sn") }
        if parts.isEmpty { return "\(secs) sn" }
        return parts.joined(separator: " ")
    }

    private struct RawMatch {
        enum Kind {
            case hours
            case minutes
            case seconds
        }

        var seconds: Int
        var kind: Kind
        var location: Int
        var length: Int
        var source: String
    }

    private static func phraseMatches(in text: String, folded: String) -> [RawMatch] {
        let specs: [(String, Int)] = [
            (#"(?<![0-9a-zçğıöşü])yarım\s+saat(?:te|ta|de|da)?(?![0-9a-zçğıöşü])"#, 30 * 60),
            (#"(?<![0-9a-zçğıöşü])çeyrek\s+saat(?:te|ta|de|da)?(?![0-9a-zçğıöşü])"#, 15 * 60),
        ]
        var found: [RawMatch] = []
        for spec in specs {
            guard let regex = try? NSRegularExpression(pattern: spec.0, options: []) else { continue }
            let ns = folded as NSString
            for match in regex.matches(in: folded, range: NSRange(location: 0, length: ns.length)) {
                let source = (text as NSString).substring(with: match.range)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                found.append(RawMatch(
                    seconds: spec.1,
                    kind: .minutes,
                    location: match.range.location,
                    length: match.range.length,
                    source: source
                ))
            }
        }
        return found
    }

    private static func numericMatches(in text: String, folded: String) -> [RawMatch] {
        let pattern = #"(\d+(?:[.,]\d+)?)\s*(saniye|sn|dakika|dak|dk|saat|sa)(?:de|da|te|ta|den|dan|ten|tan|lik|lık)?(?![0-9a-zçğıöşü])"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return [] }
        let nsFolded = folded as NSString
        let nsOriginal = text as NSString
        var found: [RawMatch] = []
        for match in regex.matches(in: folded, range: NSRange(location: 0, length: nsFolded.length)) {
            guard match.numberOfRanges >= 3 else { continue }
            let numberText = nsFolded.substring(with: match.range(at: 1))
            let unitText = nsFolded.substring(with: match.range(at: 2))
            guard let value = parseNumber(numberText), value > 0, value <= 1_000 else { continue }
            guard let kind = unitKind(unitText) else { continue }
            let seconds = scaled(value, kind: kind)
            guard seconds > 0, seconds <= 48 * 60 * 60 else { continue }
            let source = nsOriginal.substring(with: match.range)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            found.append(RawMatch(
                seconds: seconds,
                kind: kind,
                location: match.range.location,
                length: match.range.length,
                source: source
            ))
        }
        return found
    }

    private static func mergeAdjacent(_ matches: [RawMatch], folded: String, original: String) -> [RawMatch] {
        let nsFolded = folded as NSString
        let nsOriginal = original as NSString
        var merged: [RawMatch] = []
        var index = 0
        while index < matches.count {
            let current = matches[index]
            if current.kind == .hours,
               let joined = join(current, nextKinds: [.minutes, .seconds], from: index, matches: matches, folded: nsFolded, original: nsOriginal) {
                merged.append(joined.match)
                index += joined.consumed
                continue
            }
            if current.kind == .minutes,
               let joined = join(current, nextKinds: [.seconds], from: index, matches: matches, folded: nsFolded, original: nsOriginal) {
                merged.append(joined.match)
                index += joined.consumed
                continue
            }
            merged.append(current)
            index += 1
        }
        return merged
    }

    private static func join(
        _ first: RawMatch,
        nextKinds: [RawMatch.Kind],
        from index: Int,
        matches: [RawMatch],
        folded: NSString,
        original: NSString
    ) -> (match: RawMatch, consumed: Int)? {
        var current = first
        var consumed = 1
        for kind in nextKinds {
            let nextIndex = index + consumed
            guard matches.indices.contains(nextIndex), matches[nextIndex].kind == kind else { break }
            let next = matches[nextIndex]
            guard gapJoins(from: current, to: next, folded: folded) else { break }
            let end = next.location + next.length
            let span = NSRange(location: first.location, length: end - first.location)
            let source = original.substring(with: span).trimmingCharacters(in: .whitespacesAndNewlines)
            current = RawMatch(
                seconds: current.seconds + next.seconds,
                kind: first.kind,
                location: first.location,
                length: end - first.location,
                source: source
            )
            consumed += 1
        }
        guard consumed > 1 else { return nil }
        return (current, consumed)
    }

    private static func gapJoins(from: RawMatch, to: RawMatch, folded: NSString) -> Bool {
        let start = from.location + from.length
        let gapLength = to.location - start
        guard gapLength >= 0 else { return false }
        let gap = folded.substring(with: NSRange(location: start, length: gapLength))
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: ","))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return gap.isEmpty || gap == "ve" || gap == "ile"
    }

    private static func parseNumber(_ raw: String) -> Double? {
        let normalized = raw.replacingOccurrences(of: ",", with: ".")
        guard let value = Double(normalized), value.isFinite else { return nil }
        return value
    }

    private static func unitKind(_ unit: String) -> RawMatch.Kind? {
        switch unit {
        case "saat", "sa": .hours
        case "dakika", "dak", "dk": .minutes
        case "saniye", "sn": .seconds
        default: nil
        }
    }

    private static func scaled(_ value: Double, kind: RawMatch.Kind) -> Int {
        let factor: Double
        switch kind {
        case .hours: factor = 3600
        case .minutes: factor = 60
        case .seconds: factor = 1
        }
        return Int((value * factor).rounded())
    }
}

/// One ingredient line the cooking screen can match against a step.
struct CookingIngredientMention: Equatable, Sendable {
    var name: String
    var amount: String
}

/// Finds ingredients a step actually names. Short names ("un", "tuz", "su") match
/// the word or a Turkish suffix, so "un" does not fire inside "hamur".
enum CookingStepMentions {
    static func mentioned(
        in step: String,
        ingredients: [CookingIngredientMention]
    ) -> [CookingIngredientMention] {
        ingredients.filter { mentions(name: $0.name, in: step) }
    }

    static func mentions(name: String, in step: String) -> Bool {
        let haystack = normalize(step)
        let tokens = wordTokens(in: haystack)
        for part in nameParts(name) {
            let needle = normalize(part)
            guard needle.count >= 2 else { continue }
            if needle.contains(" ") {
                let words = needle.split(separator: " ").map(String.init).filter { $0.count >= 4 }
                if words.contains(where: { haystack.contains($0) }) { return true }
            } else if needle.count >= 4, haystack.contains(needle) {
                return true
            }
            if tokens.contains(where: { tokenMatches($0, needle: needle) }) { return true }
        }
        return false
    }

    private static func nameParts(_ name: String) -> [String] {
        name.components(separatedBy: CharacterSet(charactersIn: "&,/"))
            .flatMap { $0.components(separatedBy: " ve ") }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private static func normalize(_ text: String) -> String {
        text.lowercased(with: Locale(identifier: "tr_TR"))
    }

    private static func wordTokens(in text: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        for character in text {
            if character.isLetter {
                current.append(character)
            } else if !current.isEmpty {
                tokens.append(current)
                current = ""
            }
        }
        if !current.isEmpty { tokens.append(current) }
        return tokens
    }

    private static func tokenMatches(_ token: String, needle: String) -> Bool {
        if token == needle { return true }
        guard token.hasPrefix(needle), token.count > needle.count else { return false }
        let rest = String(token.dropFirst(needle.count))
        return suffixes.contains(rest)
    }

    /// Endings that attach to a bare ingredient in a step: "tuzla", "suda", "unu".
    private static let suffixes: Set<String> = [
        "u", "ü", "ı", "i", "yu", "yü", "yı", "yi",
        "a", "e", "ya", "ye",
        "da", "de", "ta", "te", "dan", "den", "tan", "ten",
        "la", "le", "lar", "ler", "ları", "leri",
        "un", "ün", "ın", "in", "nun", "nün", "nın", "nin",
        "su", "sü", "sı", "si",
    ]
}

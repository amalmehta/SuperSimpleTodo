import Foundation

/// The add field's quiet category suggestion: from the words you're typing, which category a task like
/// this usually gets. Your own categorised tasks count first (a word that went with Purchases before
/// points to Purchases), and a short list of starter hints covers the rest. It only ever offers; Tab
/// accepts. Worked out on this Mac by fixed rules, no AI and no network. No SwiftUI, so it is
/// unit-tested directly.
@MainActor
enum CategorySuggest {
    /// Words too common to say anything about a task.
    static let stopWords: Set<String> = [
        "the", "and", "for", "with", "from", "into", "about", "this", "that", "some", "new", "get", "make",
        "set", "out", "off", "all", "one", "two", "next", "then", "again", "more", "back", "up",
    ]

    /// Starter hints for the starter categories: a typed word starting with one of these points to that
    /// category. Your own tasks outweigh them as soon as they disagree. These are a guess at common
    /// wording (an assumption, not learned from anyone's data).
    static let hints: [String: [String]] = [
        "Purchases": ["buy", "order", "purchase", "pay", "refund", "return", "shop", "grocer", "subscri", "bill", "invoice"],
        "People": ["call", "text", "visit", "birthday", "catch", "dinner", "mom", "dad", "friend"],
        "Health": ["run", "gym", "doctor", "dentist", "workout", "yoga", "walk", "meds", "physio", "swim", "stretch"],
        "Work": ["meeting", "report", "deck", "slides", "client", "proposal", "standup", "deadline"],
        "Learning": ["learn", "study", "course", "read", "practice", "lecture", "paper", "tutorial"],
        "Home": ["clean", "laundry", "fix", "repair", "garden", "vacuum", "dishes", "plumber"],
        "Fun": ["movie", "concert", "game", "trip", "party", "festival"],
        "Hobbies": ["paint", "guitar", "draw", "knit", "photo", "piano", "bake", "craft"],
    ]

    /// A learned word counts this many times a hint does, so your habits win.
    static let learnedWeight = 3

    /// The meaningful words of a title: three letters or more, not a stop word.
    static func words(_ title: String) -> [String] {
        ArchiveSearch.words(title).filter { $0.count >= 3 && !stopWords.contains($0) }
    }

    /// The category to offer for what's typed in the add field, spelled as stored, or nil when the text
    /// already names a category, has no telling word, or two categories tie.
    static func suggest(for text: String, tasks: [TaskItem], categories: [String]) -> String? {
        guard !categories.isEmpty else { return nil }
        let parsed = TaskStore.parse(text)
        let lowered = Dictionary(categories.map { ($0.lowercased(), $0) }, uniquingKeysWith: { a, _ in a })
        let typedTags = parsed.tags.map { $0.lowercased().replacingOccurrences(of: "-", with: " ") }
        guard !typedTags.contains(where: { lowered[$0] != nil }) else { return nil }
        let typed = words(parsed.title)
        guard !typed.isEmpty else { return nil }

        var scores: [String: Int] = [:]
        // Learned: how often each word went with each category on your own tasks.
        var learned: [String: [String: Int]] = [:]
        for task in tasks {
            guard let category = task.tags.first(where: { lowered[$0.lowercased()] != nil })
                .flatMap({ lowered[$0.lowercased()] }) else { continue }
            for word in Set(words(task.title)) { learned[word, default: [:]][category, default: 0] += 1 }
        }
        for word in typed {
            for (category, count) in learned[word] ?? [:] { scores[category, default: 0] += count * learnedWeight }
            for (name, prefixes) in hints {
                guard let category = lowered[name.lowercased()], prefixes.contains(where: { word.hasPrefix($0) }) else { continue }
                scores[category, default: 0] += 1
            }
        }
        let ranked = scores.sorted { $0.value > $1.value }
        guard let best = ranked.first, best.value > 0 else { return nil }
        if ranked.count > 1, ranked[1].value == best.value { return nil }
        return best.key
    }

    /// The text with the category added as a tag at the end, ready for more typing.
    static func accept(_ category: String, in text: String) -> String {
        let trimmed = text.replacingOccurrences(of: "\\s+$", with: "", options: .regularExpression)
        return trimmed + " " + TagAutocomplete.token(for: category) + " "
    }
}

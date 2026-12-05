import XCTest
@testable import Super_Simple_Todo

/// The add field's category suggestion: starter hints, your own habits first, and staying quiet
/// when it isn't sure.
@MainActor
final class CategorySuggestTests: XCTestCase {
    private let starters = ["Work", "Learning", "Home", "Health", "Purchases", "Fun", "Hobbies", "People"]

    private func suggest(_ text: String, tasks: [TaskItem] = [], categories: [String]? = nil) -> String? {
        CategorySuggest.suggest(for: text, tasks: tasks, categories: categories ?? starters)
    }

    func testStarterHintsPointToACategory() {
        XCTAssertEqual(suggest("Buy printer ink"), "Purchases")
        XCTAssertEqual(suggest("Call the dentist about Tuesday !!"), nil)   // People and Health tie
        XCTAssertEqual(suggest("Dentist appointment @fri"), "Health")
        XCTAssertEqual(suggest("Ordering a new lamp"), "Purchases")          // "order" starts "ordering"
    }

    func testYourOwnTasksOutweighTheHints() {
        let mine = [TaskItem(title: "Fix the bike brakes", tags: ["Hobbies"]),
                    TaskItem(title: "Bike ride to the coast", tags: ["Hobbies"])]
        // "fix" hints Home once; "bike" went with Hobbies twice, and "fix" once.
        XCTAssertEqual(suggest("Fix bike chain", tasks: mine), "Hobbies")
        XCTAssertEqual(suggest("Fix the sink"), "Home")
    }

    func testNothingWhenItAlreadyHasACategoryOrNoWordSaysAnything() {
        XCTAssertNil(suggest("Buy ink #purchases"))
        XCTAssertNil(suggest("Buy ink #Work"))
        XCTAssertNil(suggest("Ship it"))
        XCTAssertNil(suggest(""))
        XCTAssertNil(suggest("Buy ink", categories: []))
        XCTAssertNil(suggest("Buy ink", categories: ["Work", "Home"]))   // no Purchases category
        XCTAssertNil(suggest("Plan #deep-work", categories: ["Deep Work"]))
        // A plain tag doesn't count as a category.
        XCTAssertEqual(suggest("Buy ink #errands"), "Purchases")
    }

    func testItAnswersWithTheStoredSpelling() {
        let mine = [TaskItem(title: "Groceries for the week", tags: ["errands"])]
        XCTAssertEqual(suggest("weekly groceries", tasks: mine, categories: ["Errands"]), "Errands")
    }

    func testAcceptingAddsTheTagAtTheEnd() {
        XCTAssertEqual(CategorySuggest.accept("Purchases", in: "Buy printer ink  "), "Buy printer ink #purchases ")
        XCTAssertEqual(CategorySuggest.accept("Deep Work", in: "Plan Q1"), "Plan Q1 #deep-work ")
        XCTAssertEqual(TaskStore.parse(CategorySuggest.accept("Purchases", in: "Buy ink !!")).tags, ["purchases"])
    }
}

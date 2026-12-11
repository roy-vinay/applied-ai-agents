import XCTest
@testable import VoiceCursorCore

final class LockedFactsTests: XCTestCase {
    let said = "tell her no for Friday nicely offer Tuesday at 3"

    func testIntentDraftThatKeepsTheFactsPasses() {
        let check = LockedFacts.check(transcript: said,
                                      draft: "Hi, unfortunately Friday doesn't work for me. Would Tuesday at 3 work instead?")
        XCTAssertEqual(check.problems, [])
    }

    func testChangedTimeFails() {
        let check = LockedFacts.check(transcript: said,
                                      draft: "Hi, unfortunately Friday doesn't work. Would Tuesday at 4 work instead?")
        XCTAssertTrue(check.problems.contains("3 is missing"), "\(check.problems)")
        XCTAssertTrue(check.problems.contains("Added a number: 4"), "\(check.problems)")
    }

    func testDroppedNoFails() {
        let check = LockedFacts.check(transcript: said, draft: "Friday works great, and Tuesday at 3 too.")
        XCTAssertTrue(check.problems.contains("The \"no\" is gone"), "\(check.problems)")
    }

    func testSelfCorrectionUsesTheLaterValue() {
        let check = LockedFacts.check(transcript: "meet at 2 actually 3 on Monday", draft: "Let's meet at 3 on Monday.")
        XCTAssertEqual(check.problems, [])
        let wrong = LockedFacts.check(transcript: "meet at 2 actually 3 on Monday", draft: "Let's meet at 2 on Monday.")
        XCTAssertFalse(wrong.passed)
    }

    func testMeridiemFlipFails() {
        let check = LockedFacts.check(transcript: "call at 3 pm", draft: "Let's talk at 3 AM.")
        XCTAssertTrue(check.problems.contains { $0.contains("became") }, "\(check.problems)")
        XCTAssertTrue(LockedFacts.check(transcript: "call at 3 pm", draft: "Let's talk at 3:00 PM.").passed)
    }

    func testAddedDayFails() {
        let check = LockedFacts.check(transcript: "send the deck tomorrow",
                                      draft: "I'll send the deck tomorrow, or Wednesday at the latest.")
        XCTAssertEqual(check.problems, ["Added a day: Wednesday"])
    }

    func testNamesAreLockedAndNotInvented() {
        let transcript = "reply to Priya say thanks for the deck"
        XCTAssertTrue(LockedFacts.check(transcript: transcript, draft: "Thanks for the deck, Priya!").passed)
        let check = LockedFacts.check(transcript: transcript, draft: "Thanks for the deck, Raj!")
        XCTAssertTrue(check.problems.contains("Priya is missing"), "\(check.problems)")
        XCTAssertTrue(check.problems.contains("Added a name: Raj"), "\(check.problems)")
    }

    func testNamesFromContextAndOwnNameAreAllowed() {
        let check = LockedFacts.check(transcript: "say thanks for the deck",
                                      draft: "Thanks for the deck, Priya.\n\nBest,\nVinay Roy",
                                      context: "From: Priya Shah", allowedNames: ["Vinay Roy"])
        XCTAssertEqual(check.problems, [])
    }

    func testNumberWordsMatchDigits() {
        XCTAssertTrue(LockedFacts.check(transcript: "the budget is twenty five thousand",
                                        draft: "The budget is $25,000.").passed)
        XCTAssertTrue(LockedFacts.check(transcript: "offer Tuesday at three", draft: "Does Tuesday at 3 work?").passed)
    }

    func testFriendlyNoIsNotANo() {
        XCTAssertTrue(LockedFacts.check(transcript: "no problem see you Friday", draft: "Sounds good, see you Friday.").passed)
    }

    func testRevisionReplacesFactsOfTheSameKind() {
        let check = LockedFacts.check(transcript: "meet Tuesday at 3", draft: "Let's meet Tuesday at 4.",
                                      revision: "make it 4")
        XCTAssertEqual(check.problems, [])
    }

    func testDictionaryTermsAreLocked() {
        let check = LockedFacts.check(transcript: "send it to the burq team", draft: "I'll send it to the team.",
                                      protectedTerms: ["Burq"])
        XCTAssertEqual(check.problems, ["Burq is missing"])
    }

    func testOneAsPronounIsNotANumber() {
        XCTAssertTrue(LockedFacts.check(transcript: "send the one we discussed", draft: "Sending the deck we discussed.").passed)
    }

    func testDatesWithMonths() {
        XCTAssertTrue(LockedFacts.check(transcript: "due May twenty first", draft: "It's due May 21.").passed)
        XCTAssertFalse(LockedFacts.check(transcript: "due May twenty first", draft: "It's due June 21.").passed)
    }
}

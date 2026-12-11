import XCTest
@testable import VoiceCursorCore

final class LiteralCleanupTests: XCTestCase {
    func testRemovesFillersAndCapitalizes() {
        XCTAssertEqual(LiteralCleanup.clean("um so i think uh we should meet at 3"), "So I think we should meet at 3.")
    }

    func testRemovesStutters() {
        XCTAssertEqual(LiteralCleanup.clean("the the meeting is is moved"), "The meeting is moved.")
    }

    func testLeavesCleanTextAlone() {
        XCTAssertEqual(LiteralCleanup.clean("Hello there. How are you?"), "Hello there. How are you?")
        XCTAssertEqual(LiteralCleanup.clean("  um  "), "")
    }
}

final class AppCategoryTests: XCTestCase {
    func testKnownApps() {
        XCTAssertEqual(AppCategory.detect(bundleID: "com.tinyspeck.slackmacgap", windowTitle: ""), .chat)
        XCTAssertEqual(AppCategory.detect(bundleID: "com.apple.mail", windowTitle: ""), .email)
        XCTAssertEqual(AppCategory.detect(bundleID: "com.apple.dt.Xcode", windowTitle: ""), .code)
        XCTAssertEqual(AppCategory.detect(bundleID: "com.jetbrains.pycharm", windowTitle: ""), .code)
    }

    func testBrowserTabsByTitle() {
        XCTAssertEqual(AppCategory.detect(bundleID: "com.google.Chrome", windowTitle: "Inbox (3) - Gmail"), .email)
        XCTAssertEqual(AppCategory.detect(bundleID: "com.google.Chrome", windowTitle: "Q3 plan - Google Docs"), .document)
        XCTAssertEqual(AppCategory.detect(bundleID: "com.unknown", windowTitle: "Something"), .other)
    }

    func testCodeStartsLiteral() {
        XCTAssertTrue(AppCategory.code.startsLiteral)
        XCTAssertFalse(AppCategory.email.startsLiteral)
    }
}

final class StyleProfileTests: XCTestCase {
    func testPassagesSplitAtParagraphs() {
        let text = String(repeating: "A sentence of writing here. ", count: 20) + "\n\n" + String(repeating: "More writing. ", count: 40)
        let parts = StyleProfile.passages(text)
        XCTAssertEqual(parts.count, 2)
        XCTAssertTrue(parts.allSatisfy { $0.count <= 700 })
    }

    func testExamplesPreferTheSameKindOfPlace() {
        var profile = StyleProfile()
        profile.add("Hi Sam,\n\nThanks for sending this over. I'll take a look tonight.\n\nBest,\nV", category: .email, source: "a")
        profile.add("sounds good, I'll check it after lunch and get back to you", category: .chat, source: "b")
        let examples = profile.examples(for: .chat, limit: 1)
        XCTAssertEqual(examples.count, 1)
        XCTAssertTrue(examples[0].hasPrefix("sounds good"))
    }

    func testNotesFindGreetingAndSignOff() {
        var profile = StyleProfile()
        for name in ["Sam", "Ana", "Lee"] {
            profile.add("Hi \(name),\n\nThanks for the update on the launch plan. Let's talk on Thursday.\n\nBest,\nV",
                        category: .email, source: name)
        }
        let notes = profile.notes(for: .email)
        XCTAssertTrue(notes.contains("\"Hi\""), notes)
        XCTAssertTrue(notes.contains("\"Best,\""), notes)
        XCTAssertTrue(notes.contains("Doesn't use emoji"), notes)
    }

    func testDuplicatesAreSkipped() {
        var profile = StyleProfile()
        XCTAssertEqual(profile.add("Same passage of my own writing, long enough to keep.", category: .document, source: "a"), 1)
        XCTAssertEqual(profile.add("Same passage of my own writing, long enough to keep.", category: .document, source: "a"), 0)
    }

    func testEmailBodyDropsHeadersAndQuotes() {
        let eml = "From: me@example.com\nTo: sam@example.com\nSubject: Hi\n\nHi Sam,\nSounds good.\n\nOn Tue, Sam wrote:\n> old text"
        XCTAssertEqual(StyleProfile.emailBody(eml), "Hi Sam,\nSounds good.")
    }
}

final class DictionaryAndPromptTests: XCTestCase {
    func testDictionaryFixesMishearingsAndCase() {
        let dictionary = PersonalDictionary(text: "burke => Burq\nShanav\n# a comment\n")
        XCTAssertEqual(dictionary.apply("send it to the burke team and tell shanav"), "send it to the Burq team and tell Shanav")
        XCTAssertEqual(dictionary.terms, ["Burq", "Shanav"])
    }

    func testPromptCarriesTranscriptContextAndRevision() {
        let prompt = DraftPrompt.prompt(transcript: "say yes", appName: "Mail", category: .email, context: "Can you come?",
                                        previousDraft: "Yes, I'll be there.", revision: "warmer")
        XCTAssertTrue(prompt.contains("say yes"))
        XCTAssertTrue(prompt.contains("Can you come?"))
        XCTAssertTrue(prompt.contains("warmer"))
        let instructions = DraftPrompt.instructions(category: .chat, styleNotes: "Doesn't use emoji.",
                                                    examples: ["sounds good"], userName: "Vinay")
        XCTAssertTrue(instructions.contains(AppCategory.chat.guidance))
        XCTAssertTrue(instructions.contains("sounds good"))
    }

    func testStreamingPrefixWaitsOutWrappers() {
        XCTAssertEqual(DraftPrompt.streamingPrefix("Here"), "")
        XCTAssertEqual(DraftPrompt.streamingPrefix("Here's the message: \"Sounds good"), "Sounds go")
        XCTAssertEqual(DraftPrompt.streamingPrefix("Hi Priya, thanks"), "Hi Priya, than")
        XCTAssertEqual(DraftPrompt.streamingPrefix("Here's the deck you asked for"), "Here's the deck you asked f")
    }

    func testCleanReplyStripsWrappers() {
        XCTAssertEqual(DraftPrompt.cleanReply("Here is the message: \"Sounds good, see you then.\""), "Sounds good, see you then.")
    }
}

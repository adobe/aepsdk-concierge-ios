/*
 Copyright 2025 Adobe. All rights reserved.
 This file is licensed to you under the Apache License, Version 2.0 (the "License");
 you may not use this file except in compliance with the License. You may obtain a copy
 of the License at http://www.apache.org/licenses/LICENSE-2.0

 Unless required by applicable law or agreed to in writing, software distributed under
 the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR REPRESENTATIONS
 OF ANY KIND, either express or implied. See the License for the specific language
 governing permissions and limitations under the License.
 */

import SwiftUI
import XCTest
@testable import AEPBrandConcierge

@MainActor
final class MessageListViewTurnScrollingTests: XCTestCase {
    func testPrivacyNoticeUsesFirstTypedQueryRowEvenAfterHandoff() {
        let handoff = message("Order request sent", turnId: UUID())
        let first = Message(template: .basic(isUserMessage: true), messageBody: "Where is the store?").inTurn(UUID())
        let latest = Message(template: .basic(isUserMessage: true), messageBody: "Hours?").inTurn(UUID())
        let view = MessageListView(messages: [handoff, first, latest],
                                   privacyNotice: ConciergePrivacyNoticeBehavior(text: "Configured privacy copy"),
                                   isInputFocused: .constant(false), onSpeak: { _ in })
        XCTAssertEqual(view.transcriptRows.filter(\.showsPrivacyNotice).map(\.id), [first.id])
        XCTAssertEqual(MessageListView.newestTurn(in: view.messages)?.anchorId, latest.id)
    }

    func testHandoffAnchorsToLocalMessageUntilNextTurn() throws {
        let preceding = Message(template: .basic(isUserMessage: true), messageBody: "Show my cart").inTurn(UUID())
        let turnId = UUID()
        let local = message("Order request sent", turnId: turnId)
        let response = message("Check the cart", turnId: turnId)
        let card = Message(nativeCardId: "cart").inTurn(turnId)
        let initial = try XCTUnwrap(MessageListView.newestTurn(in: [preceding, local]))
        let completed = try XCTUnwrap(MessageListView.newestTurn(in: [preceding, local, response, card]))
        XCTAssertEqual(initial, completed)
        XCTAssertEqual(completed.anchorId, local.id)
    }

    func testPlaceholderReplacementAndRollbackDoNotNavigateAgain() throws {
        let previous = Message(template: .basic(isUserMessage: true), messageBody: "Earlier").inTurn(UUID())
        let handoffId = UUID()
        let placeholder = message("", turnId: handoffId)
        let card = Message(nativeCardId: "cart").inTurn(handoffId)
        var navigation = MessageListView.TurnNavigation()
        let first = try XCTUnwrap(MessageListView.newestTurn(in: [previous, placeholder]))
        let replacement = try XCTUnwrap(MessageListView.newestTurn(in: [previous, card]))
        let rollback = try XCTUnwrap(MessageListView.newestTurn(in: [previous]))
        XCTAssertTrue(navigation.reservesSpace(for: first))
        XCTAssertTrue(navigation.consume(first, older: [previous][...], anchoring: true))
        XCTAssertEqual(replacement.anchorId, card.id)
        XCTAssertFalse(navigation.consume(replacement, older: [previous][...]))
        XCTAssertTrue(navigation.reservesSpace(for: replacement))
        XCTAssertFalse(navigation.consume(rollback, older: []))
        XCTAssertFalse(navigation.reservesSpace(for: rollback), "A rolled-back turn must not keep the reserve")
        var reopened = MessageListView.TurnNavigation()
        XCTAssertTrue(reopened.consume(replacement, older: [previous][...]))
    }

    func testLegacyHistoryUsesLastUserAndShortTurnGetsOnlyMissingSpace() {
        let user = Message(template: .basic(isUserMessage: true), messageBody: "Legacy")
        let reply = Message(template: .basic(isUserMessage: false), messageBody: "Reply")
        XCTAssertEqual(MessageListView.newestTurn(in: [user, reply])?.anchorId, user.id)
        XCTAssertNil(MessageListView.newestTurn(in: [reply]))
        XCTAssertEqual(MessageListView.trailingSpace(viewport: 500, turnHeight: 100, bottomPadding: 20), 380)
        XCTAssertEqual(MessageListView.trailingSpace(viewport: 500, turnHeight: 550, bottomPadding: 20), 0)
        XCTAssertEqual(MessageListView.trailingSpace(viewport: 500, turnHeight: nil, bottomPadding: 20), 0)
    }

    func testUntaggedReplyDoesNotGiveTaggedQueryAnotherTurnIdentity() throws {
        let query = Message(template: .basic(isUserMessage: true), messageBody: "Query").inTurn(UUID())
        let reply = Message(template: .basic(isUserMessage: false), messageBody: "Untagged reply")
        let initial = try XCTUnwrap(MessageListView.newestTurn(in: [query]))
        let updated = try XCTUnwrap(MessageListView.newestTurn(in: [query, reply]))
        XCTAssertEqual(updated, initial)
        var navigation = MessageListView.TurnNavigation()
        XCTAssertTrue(navigation.consume(initial, older: []))
        XCTAssertFalse(navigation.consume(updated, older: []))
    }

    func testAutoScrollThemeDefaultsAndRoundTrips() throws {
        XCTAssertFalse(ConciergeTheme().behavior.chat.enableAutoScroll)
        for (json, enabled) in [
            ("{}", false),
            (#"{"behavior":{"chat":{}}}"#, false),
            (#"{"behavior":{"chat":{"enableAutoScroll":false}}}"#, false),
            (#"{"behavior":{"chat":{"enableAutoScroll":true}}}"#, true)
        ] {
            let theme = try JSONDecoder().decode(ConciergeTheme.self, from: Data(json.utf8))
            XCTAssertEqual(theme.behavior.chat.enableAutoScroll, enabled)
            let encoded = try JSONEncoder().encode(theme)
            XCTAssertEqual(try JSONDecoder().decode(ConciergeTheme.self, from: encoded).behavior.chat.enableAutoScroll, enabled)
            if !enabled {
                XCTAssertFalse(String(decoding: encoded, as: UTF8.self).contains("enableAutoScroll"))
            }
        }
    }

    func testOriginalChatBehaviorInitializerRemainsAvailable() {
        let original: (ConciergeTextAlignment, CGFloat?, UserMessageBubbleStyle) -> ConciergeChatBehavior =
            ConciergeChatBehavior.init(messageAlignment:messageWidth:userMessageBubbleStyle:)
        let behavior = original(.center, 240, .balloon)
        XCTAssertEqual(behavior.messageWidth, 240)
        XCTAssertEqual(behavior.userMessageBubbleStyle, .balloon)
        XCTAssertFalse(behavior.enableAutoScroll)
        XCTAssertFalse(ConciergeChatBehavior().enableAutoScroll)
        XCTAssertTrue(ConciergeChatBehavior(enableAutoScroll: true).enableAutoScroll)
    }

    func testShortTurnReservesOnlyTheShortfallAcrossGrowthShrinkAndResize() throws {
        let history = makeHistory()
        let turnId = UUID()
        let query = Message(template: .basic(isUserMessage: true), messageBody: "Short query").inTurn(turnId)
        let model = ScrollTestModel(messages: history)
        let window = showList(model)
        defer { window.isHidden = true }
        let scroll = try XCTUnwrap(waitForScroll(in: window))
        model.messages.append(query)
        XCTAssertTrue(waitUntil { scroll.contentOffset.y > 100 })
        let anchored = stableOffset(scroll)
        XCTAssertEqual(maxOffset(scroll), anchored, accuracy: 3, "Anchor rests at the top with no excess below")

        let longReply = message(String(repeating: "A long streamed answer line. ", count: 60), turnId: turnId)
        model.messages.append(longReply)
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        XCTAssertEqual(scroll.contentOffset.y, anchored, accuracy: 2, "Growth must not move the reader")
        XCTAssertGreaterThan(maxOffset(scroll), anchored + 100)

        model.messages[model.messages.count - 1] = message("Short", turnId: turnId)
        XCTAssertTrue(waitUntil { abs(self.maxOffset(scroll) - anchored) < 3 },
                      "After shrink the reserve returns to the shortfall: max \(maxOffset(scroll)) vs \(anchored)")
        XCTAssertEqual(scroll.contentOffset.y, anchored, accuracy: 2)

        window.frame = CGRect(x: 0, y: 0, width: 390, height: 420)
        XCTAssertTrue(waitUntil { abs(self.maxOffset(scroll) - anchored) < 3 },
                      "Viewport resize keeps only the shortfall: max \(maxOffset(scroll)) vs \(anchored)")
    }

    func testLongTurnSettlesWithoutExtraSpaceAndRollbackRecedes() throws {
        let history = makeHistory()
        let turnId = UUID()
        let longTurn = [Message(template: .basic(isUserMessage: true), messageBody: "Long query").inTurn(turnId)] +
            (0..<40).map { message("Reply \($0)", turnId: turnId) }
        let reference = try settledContentHeight(messages: history + longTurn, enabled: false)
        let historyReference = try settledContentHeight(messages: history, enabled: false)

        let model = ScrollTestModel(messages: history)
        let window = showList(model)
        defer { window.isHidden = true }
        let scroll = try XCTUnwrap(waitForScroll(in: window))
        model.messages.append(contentsOf: longTurn)
        XCTAssertTrue(waitUntil { scroll.contentOffset.y > 100 })
        XCTAssertLessThanOrEqual(settle(scroll), reference + 4, "Long turn must not keep a trailing reserve")

        scroll.setContentOffset(CGPoint(x: 0, y: 200), animated: false)
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        model.messages.removeLast(longTurn.count)
        XCTAssertTrue(waitUntil { abs(scroll.contentSize.height - historyReference) < 4 },
                      "Rollback must not leave a blank screen: \(scroll.contentSize.height) vs \(historyReference)")
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        XCTAssertEqual(scroll.contentOffset.y, 200, accuracy: 2, "Rollback must not re-anchor")
    }

    func testHostedListAnchorsHandoffsAndPreservesHistoryDuringUpdates() throws {
        let history = (0..<20).map { index in
            Message(template: .basic(isUserMessage: true), messageBody: "Earlier message \(index)").inTurn(UUID())
        }
        let turnId = UUID()
        let model = ScrollTestModel(messages: history + [
            message("Order request sent", turnId: turnId),
            message("Checking the cart", turnId: turnId)
        ])
        let window = showList(model)
        defer { window.isHidden = true }
        XCTAssertTrue(waitUntil { self.scrollView(in: window)?.contentOffset.y ?? 0 > 100 })
        let scroll = try XCTUnwrap(scrollView(in: window))
        let bottomOffset = scroll.contentSize.height - scroll.bounds.height + scroll.adjustedContentInset.bottom
        XCTAssertEqual(scroll.contentOffset.y, bottomOffset, accuracy: 3)

        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        scroll.setContentOffset(.zero, animated: false)
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        XCTAssertEqual(scroll.contentOffset.y, 0, accuracy: 2, "History position before updating the turn")
        var updated = model.messages
        updated[updated.count - 1].messageBody = "Checking the cart with more details"
        model.messages = updated
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        XCTAssertEqual(scroll.contentOffset.y, 0, accuracy: 2)

        NotificationCenter.default.post(name: UIApplication.didEnterBackgroundNotification, object: nil)
        model.messages.append(message("A later row", turnId: turnId))
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        NotificationCenter.default.post(name: UIApplication.willEnterForegroundNotification, object: nil)
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        XCTAssertEqual(scroll.contentOffset.y, 0, accuracy: 2)

        window.frame = CGRect(x: 0, y: 0, width: 600, height: 390)
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        XCTAssertEqual(scroll.contentOffset.y, 0, accuracy: 2)

        model.messages.append(message("Next handoff", turnId: UUID()))
        XCTAssertTrue(waitUntil { scroll.contentOffset.y > 100 })

        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        scroll.setContentOffset(.zero, animated: false)
        window.isHidden = true
        let reopened = showList(model)
        defer { reopened.isHidden = true }
        XCTAssertTrue(waitUntil { self.scrollView(in: reopened)?.contentOffset.y ?? 0 > 100 })
    }

    func testDefaultAndDisabledKeepLegacyReopenAndBlockerSizing() throws {
        let history = makeHistory()
        for enabled in [nil, false] as [Bool?] {
            let turnId = UUID()
            let anchor = Message(template: .basic(isUserMessage: true), messageBody: "Latest query").inTurn(turnId)
            let model = ScrollTestModel(messages: history + [anchor, message("Reply", turnId: turnId)])
            model.enableAutoScroll = enabled
            let window = showList(model)
            defer { window.isHidden = true }
            XCTAssertTrue(waitUntil { self.scrollView(in: window)?.contentSize.height ?? 0 > 1000 })
            let scroll = try XCTUnwrap(scrollView(in: window))
            XCTAssertFalse(waitUntil(timeout: 0.25) { scroll.contentOffset.y > 100 })

            window.isHidden = true

            model.reopen = true
            let reopened = showList(model)
            defer { reopened.isHidden = true }
            XCTAssertTrue(waitUntil { self.scrollView(in: reopened)?.contentOffset.y ?? 0 > 100 })
            let reopenedScroll = try XCTUnwrap(scrollView(in: reopened))
            let liveHeight = reopenedScroll.contentSize.height
            model.blockerHeight += 180
            XCTAssertTrue(waitUntil { abs(liveHeight - reopenedScroll.contentSize.height - 180) < 3 },
                          "Blocker change should resize the filler; content \(liveHeight) -> \(reopenedScroll.contentSize.height)")
        }
    }

    func testLongTurnAnchorsBeforeOffscreenRowsAppearAndSpeaksOnce() throws {
        let history = makeHistory()
        let turnId = UUID()
        let longTurn = (0..<80).map { index in
            Message(template: .basic(isUserMessage: false), shouldSpeakMessage: true, messageBody: "Reply \(index)").inTurn(turnId)
        }
        let model = ScrollTestModel(messages: history)
        var spoken: [String] = []
        model.onSpeak = { spoken.append($0) }
        let window = showList(model)
        defer { window.isHidden = true }
        XCTAssertTrue(waitUntil { self.scrollView(in: window)?.contentOffset.y ?? 0 > 100 })
        let scroll = try XCTUnwrap(scrollView(in: window))
        scroll.setContentOffset(.zero, animated: false)
        model.messages.append(contentsOf: longTurn)
        XCTAssertTrue(waitUntil { scroll.contentOffset.y > 100 && spoken.contains("Reply 0") })
        XCTAssertFalse(spoken.contains("Reply 79"), "Offscreen rows must not be required for anchoring")

        let anchored = scroll.contentOffset
        scroll.setContentOffset(.zero, animated: false)
        XCTAssertTrue(waitUntil { abs(scroll.contentOffset.y) < 2 })
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        scroll.setContentOffset(anchored, animated: false)
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        XCTAssertEqual(spoken.filter { $0 == "Reply 0" }.count, 1)
    }

    func testBackgroundDefersNewTurnAndRollbackDoesNotReanchor() throws {
        let model = ScrollTestModel(messages: makeHistory())
        let window = showList(model)
        defer { window.isHidden = true }
        XCTAssertTrue(waitUntil { self.scrollView(in: window)?.contentOffset.y ?? 0 > 100 })
        let scroll = try XCTUnwrap(scrollView(in: window))
        scroll.setContentOffset(.zero, animated: false)
        NotificationCenter.default.post(name: UIApplication.didEnterBackgroundNotification, object: nil)
        let turnId = UUID()
        model.messages.append(message("Deferred placeholder", turnId: turnId))
        XCTAssertFalse(waitUntil(timeout: 0.25) { scroll.contentOffset.y > 100 })

        NotificationCenter.default.post(name: UIApplication.willEnterForegroundNotification, object: nil)
        XCTAssertTrue(waitUntil { scroll.contentOffset.y > 100 })
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        scroll.setContentOffset(.zero, animated: false)
        XCTAssertTrue(waitUntil { abs(scroll.contentOffset.y) < 2 })
        model.messages[model.messages.count - 1] = message("Replacement", turnId: turnId)
        XCTAssertFalse(waitUntil(timeout: 0.25) { abs(scroll.contentOffset.y) > 2 })
        model.messages.removeLast()
        XCTAssertFalse(waitUntil(timeout: 0.25) { abs(scroll.contentOffset.y) > 2 })
    }

    private func waitForScroll(in window: UIWindow) -> UIScrollView? {
        _ = waitUntil { self.scrollView(in: window)?.contentOffset.y ?? 0 > 100 }
        return scrollView(in: window)
    }

    private func stableOffset(_ scroll: UIScrollView) -> CGFloat {
        var previous = scroll.contentOffset.y
        var stableCount = 0
        let deadline = Date().addingTimeInterval(3)
        while stableCount < 10 && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.03))
            stableCount = abs(scroll.contentOffset.y - previous) < 0.5 ? stableCount + 1 : 0
            previous = scroll.contentOffset.y
        }
        return previous
    }

    private func maxOffset(_ scroll: UIScrollView) -> CGFloat {
        scroll.contentSize.height - scroll.bounds.height + scroll.adjustedContentInset.bottom
    }

    /// Repeatedly scrolls to the end until lazily estimated rows are built and the extent is stable.
    private func settle(_ scroll: UIScrollView) -> CGFloat {
        var previous: CGFloat = -1
        var stableCount = 0
        let deadline = Date().addingTimeInterval(4)
        while stableCount < 3 && Date() < deadline {
            scroll.setContentOffset(CGPoint(x: 0, y: max(0, maxOffset(scroll))), animated: false)
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
            stableCount = abs(scroll.contentSize.height - previous) < 0.5 ? stableCount + 1 : 0
            previous = scroll.contentSize.height
        }
        return scroll.contentSize.height
    }

    private func settledContentHeight(messages: [Message], enabled: Bool) throws -> CGFloat {
        let model = ScrollTestModel(messages: messages)
        model.enableAutoScroll = enabled
        model.chatState = .idle
        let window = showList(model)
        defer { window.isHidden = true }
        _ = waitUntil { self.scrollView(in: window)?.contentSize.height ?? 0 > 600 }
        return settle(try XCTUnwrap(scrollView(in: window)))
    }

    private func makeHistory() -> [Message] {
        (0..<30).map { index in
            Message(template: .basic(isUserMessage: true), messageBody: "Earlier message \(index)").inTurn(UUID())
        }
    }

    private func showList(_ model: ScrollTestModel) -> UIWindow {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 600))
        window.rootViewController = UIHostingController(rootView: ScrollTestHost(model: model).ignoresSafeArea())
        window.makeKeyAndVisible()
        window.rootViewController?.view.layoutIfNeeded()
        return window
    }

    private func scrollView(in view: UIView) -> UIScrollView? {
        if let scroll = view as? UIScrollView { return scroll }
        return view.subviews.lazy.compactMap { self.scrollView(in: $0) }.first
    }

    private func waitUntil(timeout: TimeInterval = 3, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        }
        return condition()
    }

    private func message(_ text: String, turnId: UUID) -> Message {
        Message(template: .basic(isUserMessage: false), messageBody: text).inTurn(turnId)
    }
}

@MainActor
private final class ScrollTestModel: ObservableObject {
    @Published var messages: [Message]
    @Published var blockerHeight: CGFloat = 105
    var enableAutoScroll: Bool? = true
    var reopen = false
    var chatState: ChatState = .processing
    var onSpeak: (String) -> Void = { _ in }

    init(messages: [Message]) {
        self.messages = messages
    }
}

private struct ScrollTestHost: View {
    @ObservedObject var model: ScrollTestModel

    var body: some View {
        var theme = ConciergeTheme()
        if let enableAutoScroll = model.enableAutoScroll {
            theme.behavior.chat.enableAutoScroll = enableAutoScroll
        }
        theme.layout.messageBlockerHeight = model.blockerHeight
        return MessageListView(
            messages: model.messages, scrollToLastOnAppear: model.reopen, chatState: model.chatState,
            isInputFocused: .constant(false), onSpeak: model.onSpeak
        )
        .environment(\.conciergeTheme, theme)
    }
}

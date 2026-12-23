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

/// Scrollable chat transcript that renders messages and triggers text-to-speech via `onSpeak` when appropriate.
struct MessageListView: View {
    @Environment(\.conciergeTheme) private var theme
    @State private var applicationState = ConciergeAppState.shared.state
    @State private var navigation = TurnNavigation()
    @State private var readyAnchor: UUID?
    @State private var anchorPosition: AnchorPosition?
    @State private var stackHeight: CGFloat = 0

    /// Base scroll content padding. Combined with `chatHistoryPadding` to produce the standard
    /// horizontal inset used by text bubbles, suggestion chips, and non-carousel agent elements.
    /// Also referenced by `CarouselGroupView` when computing `scrollContentLeadingInset`.
    static let scrollContentBasePadding: CGFloat = 16

    let messages: [Message]
    var privacyNotice: ConciergePrivacyNoticeBehavior = ConciergePrivacyNoticeBehavior()
    var userScrollTick: Int = 0
    var userMessageToScrollId: UUID?
    var scrollToLastOnAppear: Bool = false
    /// Gates `shouldFillRemainingHeight` so only a turn that's actually in flight fills the screen —
    /// message-list shape alone can't distinguish "just arrived" from "settled a while ago with
    /// nothing following it" (e.g. a reopened past conversation, or an empty-response fallback
    /// message), since both look structurally identical.
    var chatState: ChatState = .idle
    @Binding var isInputFocused: Bool
    // Record first appearance before speech is enabled so recycled rows cannot speak later.
    @State private var spokenMessageIDs: Set<UUID> = []
    let onSpeak: (String) -> Void
    var onSuggestionTap: ((String) -> Void)?
    var onWelcomePromptSuggestionTap: ((String) -> Void)?
    var onCtaButtonTap: ((_ label: String, _ url: String) -> Void)?

    var body: some View {
        GeometryReader { geometry in
            ScrollViewReader { proxy in
                Group {
                    if theme.behavior.chat.enableAutoScroll {
                        turnScrollView(geometry: geometry, proxy: proxy)
                    } else {
                        legacyScrollView(geometry: geometry, proxy: proxy)
                    }
                }
                .onTapGesture {
                    if isInputFocused {
                        isInputFocused = false
                    }
                }
            }
        }
    }

    private func legacyScrollView(geometry: GeometryProxy, proxy: ScrollViewProxy) -> some View {
        ScrollView {
            messageStack(geometry: geometry)
                .padding(.top, theme.layout.chatHistoryPaddingTopExpanded)
                .padding(.bottom, theme.layout.chatHistoryBottomPadding)
        }
        .onChange(of: userScrollTick) { _ in
            guard let messageId = userMessageToScrollId else { return }
            DispatchQueue.main.async {
                withAnimation {
                    proxy.scrollTo(messageId, anchor: .top)
                }
            }
        }
        .onAppear {
            if scrollToLastOnAppear, let lastId = messages.last?.id {
                DispatchQueue.main.async {
                    proxy.scrollTo(lastId, anchor: .top)
                }
            }
        }
    }

    private func turnScrollView(geometry: GeometryProxy, proxy: ScrollViewProxy) -> some View {
        let turn = Self.newestTurn(in: messages)
        let viewport = geometry.size.height
        let bottom = theme.layout.chatHistoryBottomPadding
        // Reserve room before asking the lazy stack to find an offscreen anchor. Once its
        // position is known, the stack's estimated extent is enough to size the shortfall.
        let turnHeight = anchorPosition.flatMap { position in
            position.id == turn?.id ? max(0, stackHeight - position.offset) : nil
        }
        // Only a pending turn or the turn this list anchored needs room below it; a rolled-back
        // or user-dismissed turn falls back to the natural transcript extent.
        let reserves = turn.map(navigation.reservesSpace(for:)) ?? false
        let extra = !reserves ? 0 : Self.trailingSpace(
            viewport: viewport, turnHeight: turnHeight ?? 0, bottomPadding: bottom
        )
        let pending = applicationState != .background && readyAnchor == turn?.anchorId ? readyAnchor : nil

        return ScrollView {
            messageStack(geometry: geometry, measuringTurn: turn)
                .coordinateSpace(name: Self.turnStackSpace)
                .background {
                    GeometryReader { stack in
                        Color.clear.preference(key: StackHeightKey.self, value: stack.size.height)
                    }
                }
                .padding(.top, theme.layout.chatHistoryPaddingTopExpanded)
                .padding(.bottom, bottom + extra)
                .background {
                    Color.clear.preference(key: ReadyAnchorKey.self, value: viewport > 0 ? turn?.anchorId : nil)
                }
        }
        .onPreferenceChange(StackHeightKey.self) { stackHeight = $0 }
        .onPreferenceChange(ReadyAnchorKey.self) { readyAnchor = $0 }
        .onPreferenceChange(AnchorPositionKey.self) { if let position = $0 { anchorPosition = position } }
        .onReceive(ConciergeAppState.shared.statePublisher) { applicationState = $0 }
        .onChange(of: messages.isEmpty) { if $0 { navigation = TurnNavigation() } }
        .task(id: pending) {
            guard let pending, let turn, !Task.isCancelled,
                  ConciergeAppState.shared.state != .background,
                  navigation.consume(turn, older: messages.prefix(turn.startIndex), anchoring: true) else { return }
            proxy.scrollTo(pending, anchor: .top)
        }
        .simultaneousGesture(DragGesture().onChanged { drag in
            if let turn, abs(drag.translation.height) >= abs(drag.translation.width) {
                _ = navigation.consume(turn, older: messages.prefix(turn.startIndex))
            }
        })
    }

    @ViewBuilder
    private func messageStack(geometry: GeometryProxy, measuringTurn: TurnAnchor? = nil) -> some View {
        LazyVStack(spacing: 12) {
            ForEach(Array(transcriptRows.enumerated()), id: \.element.id) { index, row in
                let message = row.message
                // showHeader: insert a "Suggestions" label above the first chip in a group
                if isFirstInSuggestionGroup(at: index),
                   theme.behavior.promptSuggestions?.showHeader == true {
                    HStack {
                        Text(theme.text.suggestionsHeader)
                            .font(.system(.subheadline).weight(.semibold))
                            .foregroundColor(theme.colors.message.conciergeText.color)
                        Spacer()
                    }
                    .padding(.leading, horizontalPadding(for: message).leading)
                    .padding(.trailing, horizontalPadding(for: message).trailing)
                    .padding(.bottom, -4)
                }

                if row.showsPrivacyNotice {
                    VStack(spacing: 12) {
                        PrivacyNoticeView(notice: privacyNotice)
                            .padding(horizontalPadding(for: .basic(isUserMessage: true)))
                        messageView(message)
                    }
                    .background { anchorMeasurement(for: row.id, turn: measuringTurn) }
                    .id(row.id)
                } else {
                    messageView(message)
                        .background { anchorMeasurement(for: row.id, turn: measuringTurn) }
                        .id(row.id)
                }
            }

            // Scroll room for the turn that's in flight. The anchor can only come to rest at the
            // top of the viewport if there's at least a screenful of content beneath it, so the
            // shortfall is reserved here.
            //
            // This is deliberately *additive* — a sibling below the whole turn rather than a
            // minimum height on the response bubble — because the distance between the anchor and
            // the bubble isn't fixed: a typed turn anchors on the user's message above the bubble,
            // while a `sendDataHandoff(...)` turn with no local message anchors on the bubble
            // itself. A minimum height on the bubble only reserves correctly for the first case
            // and leaves the second a full `messageBlockerHeight` short. As a sibling it holds for
            // both, without anyone having to measure the anchor.
            //
            // The turn's own messages already contribute roughly `messageBlockerHeight` toward
            // that screenful, so only the remainder is reserved and the list doesn't over-scroll.
            // The gate collapses this the moment the turn settles, so a completed turn never
            // leaves a permanent gap below the last message.
            if !theme.behavior.chat.enableAutoScroll && shouldFillRemainingHeight(at: messages.count - 1) {
                Spacer(minLength: 0)
                    .frame(height: max(0, geometry.size.height - theme.layout.messageBlockerHeight))
            }
        }
    }

    @ViewBuilder
    private func anchorMeasurement(for rowId: UUID, turn: TurnAnchor?) -> some View {
        if let turn, turn.anchorId == rowId {
            GeometryReader { anchor in
                Color.clear.preference(key: AnchorPositionKey.self, value: AnchorPosition(
                    id: turn.id, offset: anchor.frame(in: .named(Self.turnStackSpace)).minY
                ))
            }
        }
    }

    struct TurnAnchor: Equatable {
        let id: UUID
        let anchorId: UUID
        let startIndex: Int
    }

    struct TurnNavigation {
        private var handled: Set<UUID> = []
        private(set) var anchoredTurnId: UUID?

        func reservesSpace(for turn: TurnAnchor) -> Bool {
            !handled.contains(turn.id) || anchoredTurnId == turn.id
        }

        mutating func consume(_ turn: TurnAnchor, older: ArraySlice<Message>, anchoring: Bool = false) -> Bool {
            guard handled.insert(turn.id).inserted else { return false }
            if anchoring { anchoredTurnId = turn.id }
            // Removing a failed turn must not re-anchor older transcript rows.
            handled.formUnion(older.map { $0.turnId ?? $0.id })
            return true
        }
    }

    static func newestTurn(in messages: [Message]) -> TurnAnchor? {
        let turnId = messages.last?.turnId ?? messages.last(where: {
            if case .template(.basic(isUserMessage: true)) = $0.content { return true }
            return false
        }).map { $0.turnId ?? $0.id }
        guard let turnId,
              let index = messages.firstIndex(where: { ($0.turnId ?? $0.id) == turnId }) else { return nil }
        return TurnAnchor(id: turnId, anchorId: messages[index].id, startIndex: index)
    }

    static func trailingSpace(viewport: CGFloat, turnHeight: CGFloat?, bottomPadding: CGFloat) -> CGFloat {
        guard let turnHeight else { return 0 }
        return max(0, viewport - turnHeight - bottomPadding)
    }

    private static let turnStackSpace = "conciergeTurnStack"

    private struct AnchorPosition: Equatable {
        let id: UUID
        let offset: CGFloat
    }

    private enum AnchorPositionKey: PreferenceKey {
        static let defaultValue: AnchorPosition? = nil
        static func reduce(value: inout AnchorPosition?, nextValue: () -> AnchorPosition?) {
            if let position = nextValue() { value = position }
        }
    }

    private enum ReadyAnchorKey: PreferenceKey {
        static let defaultValue: UUID? = nil
        static func reduce(value: inout UUID?, nextValue: () -> UUID?) {
            if let anchor = nextValue() { value = anchor }
        }
    }

    private enum StackHeightKey: PreferenceKey {
        static let defaultValue: CGFloat = 0
        static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
            value = max(value, nextValue())
        }
    }

    @ViewBuilder
    private func messageView(_ message: Message) -> some View {
        if let suggestions = attachedSuggestions(for: message) {
            VStack(alignment: .leading, spacing: 8) {
                rowView(message)
                // Laid out like standalone suggestion rows, whatever insets the card row uses.
                AttachedPromptSuggestionsView(suggestions: suggestions, onSuggestionTap: onSuggestionTap)
                    .padding(horizontalPadding(for: .promptSuggestion(text: "")))
            }
        } else {
            rowView(message)
        }
    }

    private func rowView(_ message: Message) -> some View {
        Group {
            switch message.content {
            case .nativeCard(let cardId):
                NativeCardView(cardId: cardId)
            case .template(let template):
                ChatMessageView(
                    messageId: message.id,
                    template: template,
                    messageBody: message.messageBody,
                    sources: message.sources,
                    linkHints: message.linkHints,
                    promptSuggestions: message.promptSuggestions,
                    feedbackSentiment: message.feedbackSentiment,
                    feedbackEligible: message.feedbackEligible,
                    isStreamComplete: message.isStreamComplete,
                    onSuggestionTap: onSuggestionTap,
                    onWelcomePromptSuggestionTap: onWelcomePromptSuggestionTap,
                    onCtaButtonTap: onCtaButtonTap
                )
            }
        }
        .padding(horizontalPadding(for: message))
        .onAppear {
            guard case .template = message.content,
                  spokenMessageIDs.insert(message.id).inserted,
                  message.shouldSpeakMessage,
                  let messageBody = message.messageBody else { return }
            onSpeak(messageBody)
        }
    }

    /// One scroll anchor per message. The privacy notice renders inside its first user query's
    /// row, so scrolling to that query brings the notice into view with it.
    struct TranscriptRow: Identifiable {
        let message: Message
        let showsPrivacyNotice: Bool
        var id: UUID { message.id }
    }

    var transcriptRows: [TranscriptRow] {
        let noticeIndex = privacyNoticeIndex
        return messages.enumerated().map { index, message in
            TranscriptRow(message: message, showsPrivacyNotice: index == noticeIndex)
        }
    }

    var privacyNoticeIndex: Int? {
        guard privacyNotice.hasContent else { return nil }
        return messages.firstIndex {
            if case .template(.basic(isUserMessage: true)) = $0.content { return true }
            return false
        }
    }

    /// Prompt suggestions the SDK attached to a card row of a response that rendered a native card.
    func attachedSuggestions(for message: Message) -> [String]? {
        guard let suggestions = message.promptSuggestions, !suggestions.isEmpty else { return nil }
        switch message.content {
        case .nativeCard, .template(.productCard), .template(.carouselGroup):
            return suggestions
        case .template:
            return nil
        }
    }

    /// Returns the padding insets for a given message template.
    ///
    /// - Carousel messages receive zero container padding. The carousel's `ScrollView` spans
    ///   the full available width so cards are never clipped during horizontal scrolling.
    ///   `CarouselGroupView` applies the appropriate leading inset inside the scroll content.
    /// - Agent basic messages with a configured icon use `chatHistoryPadding` as the
    ///   leading inset only, so the icon sits flush at the history padding boundary.
    ///   The trailing inset keeps the full `chatHistoryPadding + scrollContentBasePadding`.
    /// - Secondary agent-response elements (product cards, CTA buttons, thumbnails, prompt
    ///   suggestions) with a configured icon are indented by `agentIconSize + agentIconSpacing`
    ///   so they align with the leading edge of the agent message bubble.
    /// - All other messages use `chatHistoryPadding + scrollContentBasePadding` on both sides.
    private func horizontalPadding(for template: MessageTemplate) -> EdgeInsets {
        if case .carouselGroup = template {
            // Carousel manages its own leading inset inside the ScrollView content
            // (see CarouselGroupView.scrollContentLeadingInset) so the ScrollView container
            // spans the full available width, preventing cards from being clipped on scroll.
            return EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0)
        }
        if case .basic(let isUserMessage) = template,
           !isUserMessage,
           theme.hasAgentIcon {
            return EdgeInsets(
                top: 0,
                leading: theme.layout.chatHistoryPadding,
                bottom: 0,
                trailing: theme.layout.chatHistoryPadding + Self.scrollContentBasePadding
            )
        }
        if theme.hasAgentIcon {
            switch template {
            case .promptSuggestion, .productCard, .ctaButton, .thumbnail:
                return EdgeInsets(
                    top: 0,
                    leading: theme.layout.chatHistoryPadding + theme.layout.agentTextIndent,
                    bottom: 0,
                    trailing: theme.layout.chatHistoryPadding + Self.scrollContentBasePadding
                )
            default:
                break
            }
        }
        let h = theme.layout.chatHistoryPadding + Self.scrollContentBasePadding
        return EdgeInsets(top: 0, leading: h, bottom: 0, trailing: h)
    }

    private func horizontalPadding(for message: Message) -> EdgeInsets {
        switch message.content {
        case .template(let template):
            return horizontalPadding(for: template)
        case .nativeCard:
            guard theme.hasAgentIcon else {
                let horizontal = theme.layout.chatHistoryPadding + Self.scrollContentBasePadding
                return EdgeInsets(top: 0, leading: horizontal, bottom: 0, trailing: horizontal)
            }
            return EdgeInsets(
                top: 0,
                leading: theme.layout.chatHistoryPadding + theme.layout.agentTextIndent,
                bottom: 0,
                trailing: theme.layout.chatHistoryPadding + Self.scrollContentBasePadding
            )
        }
    }

    /// Returns true when the message at `index` is a `promptSuggestion` and the preceding message is not.
    private func isFirstInSuggestionGroup(at index: Int) -> Bool {
        guard case .template(.promptSuggestion) = messages[index].content else { return false }
        if index == 0 { return true }
        if case .template(.promptSuggestion) = messages[index - 1].content { return false }
        return true
    }

    /// True when a turn is actively in flight (`chatState == .processing`) AND the message at `index`
    /// is the agent's response to the latest user message with nothing appended after it yet (no
    /// suggestions, cards, or new user message). The message-shape check alone matches the Android
    /// implementation this was ported from; the `chatState` check is additionally required so a
    /// settled conversation with the same shape (reopened past conversation, empty-response
    /// fallback) doesn't also fill. Deliberately `== .processing` rather than `!= .idle`: `.error`
    /// is also non-idle, and this must not fill an error-state bubble even if a future change to
    /// the error path leaves one as the last message (today it doesn't, but that's an accident of
    /// `ChatController`'s error handling, not something this guard should rely on).
    /// Internal (not private) so `shouldFillRemainingHeight` can be unit tested directly — a
    /// snapshot alone can't detect an inverted or broken condition here, since the reserved space
    /// only affects scrollable content height, which is invisible in a single fixed-frame capture.
    func shouldFillRemainingHeight(at index: Int) -> Bool {
        guard chatState == .processing,
              messages.indices.contains(index),
              index == messages.count - 1,
              case .template(.basic(isUserMessage: false)) = messages[index].content
        else { return false }

        // Either the placeholder sits directly below this turn's anchor, or - for a handoff with no
        // local message - the placeholder *is* the anchor. Without the filler there's nothing below
        // the anchor to scroll against, so the scroll clamps part-way.
        if isTurnAnchor(at: index - 1) || isTurnAnchor(at: index) { return true }

        guard let lastUserIndex = messages.lastIndex(where: {
            if case .template(.basic(isUserMessage: true)) = $0.content { return true }
            return false
        })
        else { return false }
        return lastUserIndex == index - 1
    }

    /// Returns true when the message at `index` is the anchor the controller scrolled to the top.
    ///
    /// A typed turn anchors on the user's own message; a `sendDataHandoff(...)` turn anchors on its
    /// local message, which is rendered as an agent message. Asking the controller covers both.
    private func isTurnAnchor(at index: Int) -> Bool {
        guard let anchorId = userMessageToScrollId, messages.indices.contains(index) else { return false }
        return messages[index].id == anchorId
    }
}

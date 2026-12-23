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
import AEPServices

// MARK: - Behavior Configuration Types

/// Multimodal carousel behavior configuration
public struct ConciergeMultimodalCarouselBehavior: Codable {
    public var cardClickAction: String
    public var carouselStyle: CarouselStyle?

    public init(
        cardClickAction: String = "openLink",
        carouselStyle: CarouselStyle = .paged
    ) {
        self.cardClickAction = cardClickAction
        self.carouselStyle = carouselStyle
    }
}

/// Input behavior configuration
public struct ConciergeInputBehavior: Codable {
    public var enableVoiceInput: Bool
    public var disableMultiline: Bool
    public var showAiChatIcon: ConciergeIconConfig?
    public var sendButtonStyle: String
    /// RMS level above which audio is treated as speech (not silence). Typical range roughly `0.01`–`0.05`.
    public var silenceThreshold: Float
    /// Seconds of continuous silence after speech before auto-stopping capture.
    public var silenceDuration: TimeInterval
    /// Whether to show the rotating glow border animation on the input bar during voice recording.
    public var enableRecordingAnimation: Bool
    /// Asset name for the stop recording button icon. Falls back to SF Symbol `stop.circle.fill` when `nil`.
    public var stopRecordingIcon: String?

    private enum CodingKeys: String, CodingKey {
        case enableVoiceInput
        case disableMultiline
        case showAiChatIcon
        case sendButtonStyle
        case silenceThreshold
        case silenceDuration
        case enableRecordingAnimation
        case stopRecordingIcon
    }

    public init(
        enableVoiceInput: Bool = false,
        disableMultiline: Bool = true,
        showAiChatIcon: ConciergeIconConfig? = nil,
        sendButtonStyle: String = "default",
        silenceThreshold: Float = 0.02,
        silenceDuration: TimeInterval = 2.0,
        enableRecordingAnimation: Bool = false,
        stopRecordingIcon: String? = nil
    ) {
        self.enableVoiceInput = enableVoiceInput
        self.disableMultiline = disableMultiline
        self.showAiChatIcon = showAiChatIcon
        self.sendButtonStyle = sendButtonStyle
        self.silenceThreshold = silenceThreshold
        self.silenceDuration = silenceDuration
        self.enableRecordingAnimation = enableRecordingAnimation
        self.stopRecordingIcon = stopRecordingIcon
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        enableVoiceInput = try container.decodeIfPresent(Bool.self, forKey: .enableVoiceInput) ?? false
        disableMultiline = try container.decodeIfPresent(Bool.self, forKey: .disableMultiline) ?? true
        showAiChatIcon = try container.decodeIfPresent(ConciergeIconConfig.self, forKey: .showAiChatIcon)
        sendButtonStyle = try container.decodeIfPresent(String.self, forKey: .sendButtonStyle) ?? "default"
        silenceThreshold = try container.decodeIfPresent(Float.self, forKey: .silenceThreshold) ?? 0.02
        if let duration = try container.decodeIfPresent(TimeInterval.self, forKey: .silenceDuration) {
            silenceDuration = duration
        } else {
            silenceDuration = 2.0
        }
        enableRecordingAnimation = try container.decodeIfPresent(Bool.self, forKey: .enableRecordingAnimation) ?? false
        stopRecordingIcon = try container.decodeIfPresent(String.self, forKey: .stopRecordingIcon)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(enableVoiceInput, forKey: .enableVoiceInput)
        try container.encode(disableMultiline, forKey: .disableMultiline)
        try container.encodeIfPresent(showAiChatIcon, forKey: .showAiChatIcon)
        try container.encode(sendButtonStyle, forKey: .sendButtonStyle)
        try container.encode(silenceThreshold, forKey: .silenceThreshold)
        try container.encode(silenceDuration, forKey: .silenceDuration)
        try container.encode(enableRecordingAnimation, forKey: .enableRecordingAnimation)
        try container.encodeIfPresent(stopRecordingIcon, forKey: .stopRecordingIcon)
    }
}

/// Welcome card behavior configuration
public struct ConciergeWelcomeCardBehavior: Codable {
    public var closeButtonAlignment: String
    public var promptFullWidth: Bool
    public var promptMaxLines: Int
    public var contentAlignment: String

    public init(
        closeButtonAlignment: String = "end",
        promptFullWidth: Bool = true,
        promptMaxLines: Int = 3,
        contentAlignment: String = "top"
    ) {
        self.closeButtonAlignment = closeButtonAlignment
        self.promptFullWidth = promptFullWidth
        self.promptMaxLines = promptMaxLines
        self.contentAlignment = contentAlignment
    }
}

/// Where feedback thumbs appear for an eligible agent message (`behavior.feedback.thumbsPlacement`).
/// - `inline`: In the sources header row; falls back to standalone when there are no sources.
/// - `below`: Below the expanded source rows with a label; falls back to standalone without sources.
/// - `standalone`: Always a separate block below the bubble, regardless of sources.
public enum ThumbsPlacement: String, Codable {
    case inline = "inline"
    case below = "below"
    case standalone = "standalone"

    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = ThumbsPlacement(rawValue: raw.lowercased()) ?? .inline
    }
}

/// Feedback behavior configuration
/// To-do: update vars to enums or bools where applicable
public struct ConciergeFeedbackBehavior: Codable {
    /// Presentation for the feedback flow. Matches concierge extension theme JSON:
    /// - `"modal"` — centered dialog with blurred backdrop (`FeedbackOverlayView` modal layout).
    /// - `"action"` — action sheet-style layout with drag affordance.
    public var displayMode: String
    public var thumbsPlacement: ThumbsPlacement
    /// Overrides the close (X) button visibility. `nil` defaults to `true` for `"action"`, `false` for `"modal"`.
    public var showCloseButton: Bool?
    /// Overrides the Cancel button visibility. `nil` defaults to `true` for `"modal"`, `false` for `"action"`.
    public var showCancelButton: Bool?
    /// When `true`, feedback thumbs are shown on every agent message regardless of the
    /// `feedback.eligible` flag returned by the server. Defaults to `false` when absent.
    public var alwaysDisplay: Bool?

    /// Effective close button visibility: `showCloseButton` when set, otherwise `displayMode == "action"`.
    public var resolvedShowCloseButton: Bool {
        showCloseButton ?? (displayMode == "action")
    }

    /// Effective Cancel button visibility: `showCancelButton` when set, otherwise `displayMode == "modal"`.
    public var resolvedShowCancelButton: Bool {
        showCancelButton ?? (displayMode == "modal")
    }

    private enum CodingKeys: String, CodingKey {
        case displayMode
        case thumbsPlacement
        case showCloseButton
        case showCancelButton
        case alwaysDisplay
    }

    public init(
        displayMode: String = "modal",
        thumbsPlacement: ThumbsPlacement = .inline,
        showCloseButton: Bool? = nil,
        showCancelButton: Bool? = nil,
        alwaysDisplay: Bool? = nil
    ) {
        self.displayMode = displayMode
        self.thumbsPlacement = thumbsPlacement
        self.showCloseButton = showCloseButton
        self.showCancelButton = showCancelButton
        self.alwaysDisplay = alwaysDisplay
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        displayMode = try container.decodeIfPresent(String.self, forKey: .displayMode) ?? "modal"
        thumbsPlacement = try container.decodeIfPresent(ThumbsPlacement.self, forKey: .thumbsPlacement) ?? .inline
        showCloseButton = try container.decodeIfPresent(Bool.self, forKey: .showCloseButton)
        showCancelButton = try container.decodeIfPresent(Bool.self, forKey: .showCancelButton)
        alwaysDisplay = try container.decodeIfPresent(Bool.self, forKey: .alwaysDisplay)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(displayMode, forKey: .displayMode)
        try container.encode(thumbsPlacement, forKey: .thumbsPlacement)
        try container.encodeIfPresent(showCloseButton, forKey: .showCloseButton)
        try container.encodeIfPresent(showCancelButton, forKey: .showCancelButton)
        try container.encodeIfPresent(alwaysDisplay, forKey: .alwaysDisplay)
    }
}

/// Visual styling applied to inline link icons.
public struct ConciergeLinkIconStyle: Codable {
    /// Render size of the icon in points. Defaults to `10`.
    public var size: CGFloat?
    /// Horizontal gap in points between the link text and the icon.
    /// Defaults to a Unicode thin space (~2 pt) when absent.
    public var spacing: CGFloat?
    /// Additional vertical offset on top of the automatic cap-height baseline alignment.
    /// Positive values shift the icon up; negative values shift it down. Defaults to `0`.
    public var baselineAdjust: CGFloat?
    /// Tint color applied to the icon. When absent falls back to `colors.message.conciergeLink`.
    public var color: CodableColor?

    public init(
        size: CGFloat? = nil,
        spacing: CGFloat? = nil,
        baselineAdjust: CGFloat? = nil,
        color: CodableColor? = nil
    ) {
        self.size = size
        self.spacing = spacing
        self.baselineAdjust = baselineAdjust
        self.color = color
    }
}

/// Citations behavior configuration
public struct ConciergeCitationsBehavior: Codable {
    public var showLinkIcon: Bool
    /// Asset name for the icon shown next to `"phone"` kind links. Falls back to the `phone` SF Symbol.
    public var phoneIcon: String?
    /// Asset name for the icon shown next to `"store"` kind links. Falls back to the `storefront` SF Symbol.
    public var storeIcon: String?
    /// Asset name for the icon shown next to links with an unrecognised kind. Falls back to the `arrow.up.forward.app` SF Symbol.
    public var defaultLinkIcon: String?
    /// Visual styling (size, spacing, baseline, color) for inline link icons.
    public var linkIconStyle: ConciergeLinkIconStyle?
    /// Whether inline citation number badges are rendered in the message text. Defaults to `true`.
    /// The "Sources" section below the message is unaffected.
    public var showCitationNumbers: Bool

    private enum CodingKeys: String, CodingKey {
        case showLinkIcon
        case phoneIcon
        case storeIcon
        case defaultLinkIcon
        case linkIconStyle
        case showCitationNumbers
    }

    public init(
        showLinkIcon: Bool = false,
        phoneIcon: String? = nil,
        storeIcon: String? = nil,
        defaultLinkIcon: String? = nil,
        linkIconStyle: ConciergeLinkIconStyle? = nil,
        showCitationNumbers: Bool = true
    ) {
        self.showLinkIcon = showLinkIcon
        self.phoneIcon = phoneIcon
        self.storeIcon = storeIcon
        self.defaultLinkIcon = defaultLinkIcon
        self.linkIconStyle = linkIconStyle
        self.showCitationNumbers = showCitationNumbers
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        showLinkIcon = try container.decodeIfPresent(Bool.self, forKey: .showLinkIcon) ?? false
        phoneIcon = try container.decodeIfPresent(String.self, forKey: .phoneIcon)
        storeIcon = try container.decodeIfPresent(String.self, forKey: .storeIcon)
        defaultLinkIcon = try container.decodeIfPresent(String.self, forKey: .defaultLinkIcon)
        linkIconStyle = try container.decodeIfPresent(ConciergeLinkIconStyle.self, forKey: .linkIconStyle)
        showCitationNumbers = try container.decodeIfPresent(Bool.self, forKey: .showCitationNumbers) ?? true
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(showLinkIcon, forKey: .showLinkIcon)
        try container.encodeIfPresent(phoneIcon, forKey: .phoneIcon)
        try container.encodeIfPresent(storeIcon, forKey: .storeIcon)
        try container.encodeIfPresent(defaultLinkIcon, forKey: .defaultLinkIcon)
        try container.encodeIfPresent(linkIconStyle, forKey: .linkIconStyle)
        try container.encode(showCitationNumbers, forKey: .showCitationNumbers)
    }
}

/// Icon configuration (SVG string or URL)
public struct ConciergeIconConfig: Codable {
    public var icon: String

    public init(icon: String = "") {
        self.icon = icon
    }
}

/// Shape style for the user message bubble.
public enum UserMessageBubbleStyle: String, Codable {
    /// Fully rounded corners on all sides (default).
    case `default` = "default"
    /// Speech-bubble style with a squared-off bottom-right corner.
    case balloon = "balloon"

    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = UserMessageBubbleStyle(rawValue: raw.lowercased()) ?? .default
    }
}

/// Chat behavior configuration
public struct ConciergeChatBehavior: Codable {
    public var messageAlignment: ConciergeTextAlignment
    public var messageWidth: CGFloat? // nil = no max width, value = max width in points
    public var userMessageBubbleStyle: UserMessageBubbleStyle
    /// Opts in to once-per-turn transcript anchoring instead of legacy scrolling.
    public var enableAutoScroll: Bool

    private enum CodingKeys: String, CodingKey {
        case messageAlignment
        case messageWidth
        case userMessageBubbleStyle
        case enableAutoScroll
    }

    public init(
        messageAlignment: ConciergeTextAlignment = .leading,
        messageWidth: CGFloat? = nil,
        userMessageBubbleStyle: UserMessageBubbleStyle = .default
    ) {
        self.init(
            messageAlignment: messageAlignment,
            messageWidth: messageWidth,
            userMessageBubbleStyle: userMessageBubbleStyle,
            enableAutoScroll: false
        )
    }

    // Separate overload keeps the original three-argument initializer ABI/source compatible.
    public init(
        messageAlignment: ConciergeTextAlignment = .leading,
        messageWidth: CGFloat? = nil,
        userMessageBubbleStyle: UserMessageBubbleStyle = .default,
        enableAutoScroll: Bool
    ) {
        self.messageAlignment = messageAlignment
        self.messageWidth = messageWidth
        self.userMessageBubbleStyle = userMessageBubbleStyle
        self.enableAutoScroll = enableAutoScroll
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        messageAlignment = try container.decodeIfPresent(ConciergeTextAlignment.self, forKey: .messageAlignment) ?? .leading

        if let widthString = try? container.decode(String.self, forKey: .messageWidth) {
            messageWidth = CSSValueConverter.parseWidth(widthString)
        } else if let widthNumber = try? container.decodeIfPresent(CGFloat.self, forKey: .messageWidth) {
            messageWidth = widthNumber
        } else {
            messageWidth = nil
        }

        userMessageBubbleStyle = try container.decodeIfPresent(UserMessageBubbleStyle.self, forKey: .userMessageBubbleStyle) ?? .default
        enableAutoScroll = try container.decodeIfPresent(Bool.self, forKey: .enableAutoScroll) ?? false
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(messageAlignment, forKey: .messageAlignment)
        if let width = messageWidth {
            try container.encode(width, forKey: .messageWidth)
        }
        if userMessageBubbleStyle != .default {
            try container.encode(userMessageBubbleStyle, forKey: .userMessageBubbleStyle)
        }
        if enableAutoScroll {
            try container.encode(enableAutoScroll, forKey: .enableAutoScroll)
        }
    }
}

/// Rendering style for product cards
public enum ProductCardStyle: String, Codable {
    /// Image, description text, and primary/secondary action buttons
    case actionButton
    /// Image, optional badge, title, subtitle, price; entire card is tappable
    case productDetail
}

/// Scroll behavior for product card carousels
public enum CarouselStyle: String, Codable {
    /// Paged items with prev/next buttons and page indicator dots
    case paged
    /// Continuous horizontal scroll with freely scrollable cards
    case scroll
}

/// Horizontal alignment of product cards within their container.
public enum CardsAlignment: String, Codable {
    case start
    case center
    case end
}

/// Product card behavior configuration
public struct ConciergeProductCardBehavior: Codable {
    public var cardStyle: ProductCardStyle
    /// Horizontal alignment of product cards within their container. Default is `.center`.
    public var cardsAlignment: CardsAlignment

    public init(
        cardStyle: ProductCardStyle = .actionButton,
        cardsAlignment: CardsAlignment = .center
    ) {
        self.cardStyle = cardStyle
        self.cardsAlignment = cardsAlignment
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        cardStyle = try container.decodeIfPresent(ProductCardStyle.self, forKey: .cardStyle) ?? .actionButton
        cardsAlignment = try container.decodeIfPresent(CardsAlignment.self, forKey: .cardsAlignment) ?? .center
    }
}

/// Prompt suggestions behavior configuration
public struct ConciergePromptSuggestionsBehavior: Codable {
    /// Max lines of text per chip before ellipsis. Default: `1`.
    public var itemMaxLines: Int
    /// Show a customizable "Suggestions" header label above the chips. Default: `false`.
    public var showHeader: Bool
    /// Align chips to the inner content edge of the bot message bubble. Default: `false`.
    public var alignToMessage: Bool

    private enum CodingKeys: String, CodingKey {
        case itemMaxLines
        case showHeader
        case alignToMessage
    }

    public init(
        itemMaxLines: Int = 1,
        showHeader: Bool = false,
        alignToMessage: Bool = false
    ) {
        self.itemMaxLines = itemMaxLines
        self.showHeader = showHeader
        self.alignToMessage = alignToMessage
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        itemMaxLines = try container.decodeIfPresent(Int.self, forKey: .itemMaxLines) ?? 1
        showHeader = try container.decodeIfPresent(Bool.self, forKey: .showHeader) ?? false
        alignToMessage = try container.decodeIfPresent(Bool.self, forKey: .alignToMessage) ?? false
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(itemMaxLines, forKey: .itemMaxLines)
        try container.encode(showHeader, forKey: .showHeader)
        try container.encode(alignToMessage, forKey: .alignToMessage)
    }
}

/// Privacy notice configuration
public struct ConciergePrivacyNoticeBehavior: Codable {
    public enum Presentation: String, Codable {
        case inline
        case collapsible
    }

    public var title: String
    public var text: String
    public var links: [ConciergeDisclaimerLink]
    public var presentation: Presentation = .inline
    public var summary: String = ""
    public var collapsedMaxLines: Int = 3
    public var readMoreLabel: String = "Read more"
    public var showLessLabel: String = "Show less"

    var hasContent: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private enum CodingKeys: String, CodingKey {
        case title, text, links, presentation, summary, collapsedMaxLines, readMoreLabel, showLessLabel
    }

    public init(
        title: String = "Privacy Notice",
        text: String = ""
    ) {
        self.init(title: title, text: text, links: [])
    }

    // Separate from `init(title:text:)` so the previously shipped initializer keeps its ABI.
    public init(
        title: String = "Privacy Notice",
        text: String = "",
        links: [ConciergeDisclaimerLink]
    ) {
        self.title = title
        self.text = text
        self.links = links
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = Self()
        title = try container.decodeIfPresent(String.self, forKey: .title) ?? defaults.title
        text = try container.decodeIfPresent(String.self, forKey: .text) ?? defaults.text
        links = try container.decodeIfPresent([ConciergeDisclaimerLink].self, forKey: .links) ?? defaults.links
        presentation = try container.decodeIfPresent(Presentation.self, forKey: .presentation) ?? defaults.presentation
        summary = try container.decodeIfPresent(String.self, forKey: .summary) ?? defaults.summary
        collapsedMaxLines = try container.decodeIfPresent(Int.self, forKey: .collapsedMaxLines) ?? defaults.collapsedMaxLines
        guard collapsedMaxLines > 0 else {
            throw DecodingError.dataCorruptedError(
                forKey: .collapsedMaxLines, in: container, debugDescription: "collapsedMaxLines must be positive"
            )
        }
        readMoreLabel = try container.decodeIfPresent(String.self, forKey: .readMoreLabel) ?? defaults.readMoreLabel
        showLessLabel = try container.decodeIfPresent(String.self, forKey: .showLessLabel) ?? defaults.showLessLabel
    }
}

/// Consolidated behavior configuration
public struct ConciergeBehaviorConfig: Codable {
    public var multimodalCarousel: ConciergeMultimodalCarouselBehavior
    public var input: ConciergeInputBehavior
    public var chat: ConciergeChatBehavior
    public var privacyNotice: ConciergePrivacyNoticeBehavior
    public var productCard: ConciergeProductCardBehavior?
    public var welcomeCard: ConciergeWelcomeCardBehavior?
    public var feedback: ConciergeFeedbackBehavior?
    public var citations: ConciergeCitationsBehavior?
    public var promptSuggestions: ConciergePromptSuggestionsBehavior?

    private enum CodingKeys: String, CodingKey {
        case multimodalCarousel
        case input
        case chat
        case privacyNotice
        case productCard
        case welcomeCard
        case feedback
        case citations
        case promptSuggestions
    }

    public init(
        multimodalCarousel: ConciergeMultimodalCarouselBehavior = ConciergeMultimodalCarouselBehavior(),
        input: ConciergeInputBehavior = ConciergeInputBehavior(),
        chat: ConciergeChatBehavior = ConciergeChatBehavior(),
        privacyNotice: ConciergePrivacyNoticeBehavior = ConciergePrivacyNoticeBehavior(),
        productCard: ConciergeProductCardBehavior = ConciergeProductCardBehavior(),
        welcomeCard: ConciergeWelcomeCardBehavior? = nil,
        feedback: ConciergeFeedbackBehavior? = nil,
        citations: ConciergeCitationsBehavior? = nil,
        promptSuggestions: ConciergePromptSuggestionsBehavior? = nil
    ) {
        self.multimodalCarousel = multimodalCarousel
        self.input = input
        self.chat = chat
        self.privacyNotice = privacyNotice
        self.productCard = productCard
        self.welcomeCard = welcomeCard
        self.feedback = feedback
        self.citations = citations
        self.promptSuggestions = promptSuggestions
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        multimodalCarousel = try container.decodeIfPresent(ConciergeMultimodalCarouselBehavior.self, forKey: .multimodalCarousel)
            ?? ConciergeMultimodalCarouselBehavior()
        input = try container.decodeIfPresent(ConciergeInputBehavior.self, forKey: .input) ?? ConciergeInputBehavior()
        chat = try container.decodeIfPresent(ConciergeChatBehavior.self, forKey: .chat) ?? ConciergeChatBehavior()
        privacyNotice = try container.decodeIfPresent(ConciergePrivacyNoticeBehavior.self, forKey: .privacyNotice)
            ?? ConciergePrivacyNoticeBehavior()
        if container.contains(.productCard) {
            productCard = try container.decodeIfPresent(ConciergeProductCardBehavior.self, forKey: .productCard)
        } else {
            productCard = ConciergeProductCardBehavior()
        }
        welcomeCard = try container.decodeIfPresent(ConciergeWelcomeCardBehavior.self, forKey: .welcomeCard)
        feedback = try container.decodeIfPresent(ConciergeFeedbackBehavior.self, forKey: .feedback)
        citations = try container.decodeIfPresent(ConciergeCitationsBehavior.self, forKey: .citations)
        promptSuggestions = try container.decodeIfPresent(ConciergePromptSuggestionsBehavior.self, forKey: .promptSuggestions)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(multimodalCarousel, forKey: .multimodalCarousel)
        try container.encode(input, forKey: .input)
        try container.encode(chat, forKey: .chat)
        try container.encode(privacyNotice, forKey: .privacyNotice)
        try container.encodeIfPresent(productCard, forKey: .productCard)
        try container.encodeIfPresent(welcomeCard, forKey: .welcomeCard)
        try container.encodeIfPresent(feedback, forKey: .feedback)
        try container.encodeIfPresent(citations, forKey: .citations)
        try container.encodeIfPresent(promptSuggestions, forKey: .promptSuggestions)
    }
}

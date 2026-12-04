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

/// Vertical alignment of the dots row within the thinking bubble.
public enum ThinkingDotVerticalAlignment: String, Codable {
    case top
    case center
    case bottom
}

/// How a product card image is scaled within its fixed image slot.
public enum ProductImageScale: String, Codable {
    /// Fit the whole image inside the slot without cropping (letterboxed if aspect ratios differ).
    case fit
    /// Scale the image to fill the slot, cropping any overflow.
    case fill

    /// The SwiftUI content mode this scaling maps to.
    public var contentMode: ContentMode {
        switch self {
        case .fit: return .fit
        case .fill: return .fill
        }
    }
}

/// Layout and spacing configuration
public struct ConciergeLayout: Codable {
    public var inputHeight: CGFloat
    public var inputBorderRadius: CGFloat
    public var inputOutlineWidth: CGFloat
    public var inputFocusOutlineWidth: CGFloat
    public var inputButtonHeight: CGFloat
    public var inputButtonWidth: CGFloat
    public var inputButtonBorderRadius: CGFloat
    public var messageBorderRadius: CGFloat
    public var messagePadding: ConciergePadding
    /// Agent-only override. When nil, icon layouts keep zero leading/trailing padding.
    public var agentMessagePadding: ConciergePadding?
    public var messageMaxWidth: CGFloat? // nil = no max width, value = max width in points
    /// Vertical spacing between top-level Markdown blocks. `nil` uses the view's built-in fallback.
    public var markdownBlockSpacing: CGFloat?
    public var chatInterfaceMaxWidth: CGFloat
    public var chatHistoryPadding: CGFloat
    public var chatHistoryPaddingTopExpanded: CGFloat
    public var chatHistoryBottomPadding: CGFloat
    public var messageBlockerHeight: CGFloat
    public var borderRadiusCard: CGFloat
    public var buttonHeightSmall: CGFloat
    public var feedbackContainerGap: CGFloat
    public var feedbackIconButtonSize: CGFloat
    public var feedbackSubmitButtonBorderRadius: CGFloat
    public var feedbackCancelButtonBorderRadius: CGFloat
    public var feedbackCancelButtonBorderWidth: CGFloat
    public var feedbackSubmitButtonFontWeight: CodableFontWeight
    public var feedbackCancelButtonFontWeight: CodableFontWeight
    public var feedbackCheckboxBorderRadius: CGFloat
    /// Horizontal alignment for the feedback dialog title. `nil` uses `.leading`.
    public var feedbackTitleTextAlign: ConciergeTextAlignment?
    /// Dialog title font size in points. Defaults to `.title2` (~22pt at default Dynamic Type).
    public var feedbackTitleFontSize: CGFloat?
    public var citationsTextFontWeight: CodableFontWeight
    public var citationsDesktopButtonFontSize: CGFloat
    public var disclaimerFontSize: CGFloat
    public var disclaimerFontWeight: CodableFontWeight
    public var disclaimerTextAlign: ConciergeTextAlignment?
    public var inputFontSize: CGFloat
    public var inputBoxShadow: ConciergeShadow
    public var multimodalCardBoxShadow: ConciergeShadow
    public var welcomeInputOrder: Int
    public var welcomeCardsOrder: Int
    public var productCardTitleFontSize: CGFloat
    public var productCardTitleFontWeight: CodableFontWeight
    public var productCardSubtitleFontSize: CGFloat
    public var productCardSubtitleFontWeight: CodableFontWeight
    public var productCardPriceFontSize: CGFloat
    public var productCardPriceFontWeight: CodableFontWeight
    public var productCardBadgeFontSize: CGFloat
    public var productCardBadgeFontWeight: CodableFontWeight
    public var productCardWasPriceTextPrefix: String
    public var productCardWasPriceFontSize: CGFloat
    public var productCardWasPriceFontWeight: CodableFontWeight
    public var productCardWidth: CGFloat
    public var productCardMinHeight: CGFloat
    public var productCardMaxHeight: CGFloat
    /// Maximum number of lines the product card description renders before truncating with an
    /// ellipsis. `nil` means unset, and the card falls back to its built-in default of 2 lines.
    public var productCardDescriptionMaxLines: Int?
    public var productImageWidth: CGFloat
    public var productImageHeight: CGFloat
    public var productImageScale: ProductImageScale
    public var productCardTextSpacing: CGFloat
    public var productCardTitleSubtitleSpacing: CGFloat?
    public var productCardSectionSpacing: CGFloat?
    public var productCardPriceSpacing: CGFloat?
    public var productCardTextTopPadding: CGFloat
    public var productCardTextBottomPadding: CGFloat
    public var productCardTextHorizontalPadding: CGFloat
    public var productCardCarouselSpacing: CGFloat
    /// Horizontal padding for the scrolling carousel content.
    /// - Leading: added on top of the column-aligned base (first card cannot move left of the base).
    /// - Trailing: used directly; when `nil`, falls back to `chatHistoryPadding`.
    public var productCardCarouselHorizontalPadding: CGFloat?
    public var productCardCtaButtonBorderRadius: CGFloat
    public var productCardCtaButtonHorizontalPadding: CGFloat
    public var productCardCtaButtonVerticalPadding: CGFloat
    public var productCardCtaButtonFontSize: CGFloat
    public var productCardCtaButtonFontWeight: CodableFontWeight
    /// Outline width for the secondary product card CTA (shares radius/padding/font with the primary).
    public var productCardSecondaryCtaButtonBorderWidth: CGFloat
    public var ctaButtonBorderRadius: CGFloat
    public var ctaButtonHorizontalPadding: CGFloat
    public var ctaButtonVerticalPadding: CGFloat
    public var ctaButtonFontSize: CGFloat
    public var ctaButtonFontWeight: CodableFontWeight
    public var ctaButtonIconSize: CGFloat
    public var agentIconSize: CGFloat
    public var agentIconSpacing: CGFloat
    /// Total horizontal space occupied by the agent icon column (size + trailing spacing).
    /// Use this to align sibling elements with the leading edge of the agent message bubble.
    public var agentTextIndent: CGFloat { agentIconSize + agentIconSpacing }

    // Welcome screen layout
    public var headerTitleFontSize: CGFloat?
    public var welcomeTitleFontSize: CGFloat?
    public var welcomeTextAlign: String?
    public var welcomeContentPadding: CGFloat?
    public var welcomePromptImageSize: CGFloat?
    public var welcomePromptSpacing: CGFloat?
    public var welcomeTitleBottomSpacing: CGFloat?
    public var welcomePromptsTopSpacing: CGFloat?
    public var welcomePromptPadding: CGFloat?
    public var welcomePromptCornerRadius: CGFloat?
    public var suggestionItemBorderRadius: CGFloat?

    // Thinking animation layout
    public var thinkingDotSize: CGFloat?
    public var thinkingDotSpacing: CGFloat?
    public var thinkingBubbleBorderRadius: CGFloat?
    public var thinkingBubblePaddingHorizontal: CGFloat?
    public var thinkingBubblePaddingVertical: CGFloat?
    public var thinkingDotVerticalAlignment: ThinkingDotVerticalAlignment?

    public init(
        inputHeight: CGFloat = 52,
        inputBorderRadius: CGFloat = 12,
        inputOutlineWidth: CGFloat = 2,
        inputFocusOutlineWidth: CGFloat = 2,
        // Keep defaults aligned with the current composer button layout (30x30).
        inputButtonHeight: CGFloat = 30,
        inputButtonWidth: CGFloat = 30,
        inputButtonBorderRadius: CGFloat = 8,
        messageBorderRadius: CGFloat = 10,
        messagePadding: ConciergePadding = ConciergePadding(vertical: 8, horizontal: 16),
        agentMessagePadding: ConciergePadding? = nil,
        messageMaxWidth: CGFloat? = nil,
        markdownBlockSpacing: CGFloat? = nil,
        chatInterfaceMaxWidth: CGFloat = 768,
        chatHistoryPadding: CGFloat = 16,
        // Keep defaults aligned with the current message list layout.
        chatHistoryPaddingTopExpanded: CGFloat = 8,
        chatHistoryBottomPadding: CGFloat = 12,
        messageBlockerHeight: CGFloat = 105,
        borderRadiusCard: CGFloat = 16,
        buttonHeightSmall: CGFloat = 30,
        feedbackContainerGap: CGFloat = 4,
        feedbackIconButtonSize: CGFloat = 44,
        feedbackSubmitButtonBorderRadius: CGFloat = 10,
        feedbackCancelButtonBorderRadius: CGFloat = 10,
        feedbackCancelButtonBorderWidth: CGFloat = 1,
        feedbackSubmitButtonFontWeight: CodableFontWeight = .semibold,
        feedbackCancelButtonFontWeight: CodableFontWeight = .semibold,
        feedbackCheckboxBorderRadius: CGFloat = 6,
        feedbackTitleTextAlign: ConciergeTextAlignment? = nil,
        feedbackTitleFontSize: CGFloat? = nil,
        citationsTextFontWeight: CodableFontWeight = .bold,
        citationsDesktopButtonFontSize: CGFloat = 14,
        disclaimerFontSize: CGFloat = 12,
        disclaimerFontWeight: CodableFontWeight = .regular,
        disclaimerTextAlign: ConciergeTextAlignment? = nil,
        inputFontSize: CGFloat = 16,
        // Default UI does not apply a composer shadow unless explicitly configured by a theme.
        inputBoxShadow: ConciergeShadow = .none,
        // Default matches the current product carousel card drop shadow.
        multimodalCardBoxShadow: ConciergeShadow = ConciergeShadow(
            offsetX: 0,
            offsetY: 1,
            blurRadius: 3,
            spreadRadius: 0,
            color: CodableColor(Color.black.opacity(0.2))
        ),
        welcomeInputOrder: Int = 3,
        welcomeCardsOrder: Int = 2,
        productCardTitleFontSize: CGFloat = 14,
        productCardTitleFontWeight: CodableFontWeight = .bold,
        productCardSubtitleFontSize: CGFloat = 12,
        productCardSubtitleFontWeight: CodableFontWeight = .regular,
        productCardPriceFontSize: CGFloat = 14,
        productCardPriceFontWeight: CodableFontWeight = .light,
        productCardBadgeFontSize: CGFloat = 12,
        productCardBadgeFontWeight: CodableFontWeight = .semibold,
        productCardWasPriceTextPrefix: String = "was ",
        productCardWasPriceFontSize: CGFloat = 12,
        productCardWasPriceFontWeight: CodableFontWeight = .regular,
        productCardWidth: CGFloat = 250,
        productCardMinHeight: CGFloat = 240,
        productCardMaxHeight: CGFloat = 360,
        productCardDescriptionMaxLines: Int? = nil,
        productImageWidth: CGFloat = 190,
        productImageHeight: CGFloat = 190,
        productImageScale: ProductImageScale = .fill,
        productCardTextSpacing: CGFloat = 8,
        productCardTitleSubtitleSpacing: CGFloat? = nil,
        productCardSectionSpacing: CGFloat? = nil,
        productCardPriceSpacing: CGFloat? = nil,
        productCardTextTopPadding: CGFloat = 16,
        productCardTextBottomPadding: CGFloat = 0,
        productCardTextHorizontalPadding: CGFloat = 0,
        productCardCarouselSpacing: CGFloat = 12,
        productCardCarouselHorizontalPadding: CGFloat? = nil,
        productCardCtaButtonBorderRadius: CGFloat = 40,
        productCardCtaButtonHorizontalPadding: CGFloat = 16,
        productCardCtaButtonVerticalPadding: CGFloat = 8,
        productCardCtaButtonFontSize: CGFloat = 12,
        productCardCtaButtonFontWeight: CodableFontWeight = .semibold,
        productCardSecondaryCtaButtonBorderWidth: CGFloat = 1,
        ctaButtonBorderRadius: CGFloat = 99,
        ctaButtonHorizontalPadding: CGFloat = 16,
        ctaButtonVerticalPadding: CGFloat = 12,
        ctaButtonFontSize: CGFloat = 14,
        ctaButtonFontWeight: CodableFontWeight = .regular,
        ctaButtonIconSize: CGFloat = 16,
        agentIconSize: CGFloat = 39,
        agentIconSpacing: CGFloat = 12,
        headerTitleFontSize: CGFloat? = nil,
        welcomeTitleFontSize: CGFloat? = nil,
        welcomeTextAlign: String? = nil,
        welcomeContentPadding: CGFloat? = nil,
        welcomePromptImageSize: CGFloat? = nil,
        welcomePromptSpacing: CGFloat? = nil,
        welcomeTitleBottomSpacing: CGFloat? = nil,
        welcomePromptsTopSpacing: CGFloat? = nil,
        welcomePromptPadding: CGFloat? = nil,
        welcomePromptCornerRadius: CGFloat? = nil,
        thinkingDotSize: CGFloat? = nil,
        thinkingDotSpacing: CGFloat? = nil,
        thinkingBubbleBorderRadius: CGFloat? = nil,
        thinkingBubblePaddingHorizontal: CGFloat? = nil,
        thinkingBubblePaddingVertical: CGFloat? = nil,
        thinkingDotVerticalAlignment: ThinkingDotVerticalAlignment? = nil,
        suggestionItemBorderRadius: CGFloat? = nil
    ) {
        self.inputHeight = inputHeight
        self.inputBorderRadius = inputBorderRadius
        self.inputOutlineWidth = inputOutlineWidth
        self.inputFocusOutlineWidth = inputFocusOutlineWidth
        self.inputButtonHeight = inputButtonHeight
        self.inputButtonWidth = inputButtonWidth
        self.inputButtonBorderRadius = inputButtonBorderRadius
        self.messageBorderRadius = messageBorderRadius
        self.messagePadding = messagePadding
        self.agentMessagePadding = agentMessagePadding
        self.messageMaxWidth = messageMaxWidth
        self.markdownBlockSpacing = markdownBlockSpacing
        self.chatInterfaceMaxWidth = chatInterfaceMaxWidth
        self.chatHistoryPadding = chatHistoryPadding
        self.chatHistoryPaddingTopExpanded = chatHistoryPaddingTopExpanded
        self.chatHistoryBottomPadding = chatHistoryBottomPadding
        self.messageBlockerHeight = messageBlockerHeight
        self.borderRadiusCard = borderRadiusCard
        self.buttonHeightSmall = buttonHeightSmall
        self.feedbackContainerGap = feedbackContainerGap
        self.feedbackIconButtonSize = feedbackIconButtonSize
        self.feedbackSubmitButtonBorderRadius = feedbackSubmitButtonBorderRadius
        self.feedbackCancelButtonBorderRadius = feedbackCancelButtonBorderRadius
        self.feedbackCancelButtonBorderWidth = feedbackCancelButtonBorderWidth
        self.feedbackSubmitButtonFontWeight = feedbackSubmitButtonFontWeight
        self.feedbackCancelButtonFontWeight = feedbackCancelButtonFontWeight
        self.feedbackCheckboxBorderRadius = feedbackCheckboxBorderRadius
        self.feedbackTitleTextAlign = feedbackTitleTextAlign
        self.feedbackTitleFontSize = feedbackTitleFontSize
        self.citationsTextFontWeight = citationsTextFontWeight
        self.citationsDesktopButtonFontSize = citationsDesktopButtonFontSize
        self.disclaimerFontSize = disclaimerFontSize
        self.disclaimerFontWeight = disclaimerFontWeight
        self.disclaimerTextAlign = disclaimerTextAlign
        self.inputFontSize = inputFontSize
        self.inputBoxShadow = inputBoxShadow
        self.multimodalCardBoxShadow = multimodalCardBoxShadow
        self.welcomeInputOrder = welcomeInputOrder
        self.welcomeCardsOrder = welcomeCardsOrder
        self.productCardTitleFontSize = productCardTitleFontSize
        self.productCardTitleFontWeight = productCardTitleFontWeight
        self.productCardSubtitleFontSize = productCardSubtitleFontSize
        self.productCardSubtitleFontWeight = productCardSubtitleFontWeight
        self.productCardPriceFontSize = productCardPriceFontSize
        self.productCardPriceFontWeight = productCardPriceFontWeight
        self.productCardBadgeFontSize = productCardBadgeFontSize
        self.productCardBadgeFontWeight = productCardBadgeFontWeight
        self.productCardWasPriceTextPrefix = productCardWasPriceTextPrefix
        self.productCardWasPriceFontSize = productCardWasPriceFontSize
        self.productCardWasPriceFontWeight = productCardWasPriceFontWeight
        self.productCardWidth = productCardWidth
        self.productCardMinHeight = productCardMinHeight
        self.productCardMaxHeight = productCardMaxHeight
        self.productCardDescriptionMaxLines = productCardDescriptionMaxLines
        self.productImageWidth = productImageWidth
        self.productImageHeight = productImageHeight
        self.productImageScale = productImageScale
        self.productCardTextSpacing = productCardTextSpacing
        self.productCardTitleSubtitleSpacing = productCardTitleSubtitleSpacing
        self.productCardSectionSpacing = productCardSectionSpacing
        self.productCardPriceSpacing = productCardPriceSpacing
        self.productCardTextTopPadding = productCardTextTopPadding
        self.productCardTextBottomPadding = productCardTextBottomPadding
        self.productCardTextHorizontalPadding = productCardTextHorizontalPadding
        self.productCardCarouselSpacing = productCardCarouselSpacing
        self.productCardCarouselHorizontalPadding = productCardCarouselHorizontalPadding
        self.productCardCtaButtonBorderRadius = productCardCtaButtonBorderRadius
        self.productCardCtaButtonHorizontalPadding = productCardCtaButtonHorizontalPadding
        self.productCardCtaButtonVerticalPadding = productCardCtaButtonVerticalPadding
        self.productCardCtaButtonFontSize = productCardCtaButtonFontSize
        self.productCardCtaButtonFontWeight = productCardCtaButtonFontWeight
        self.productCardSecondaryCtaButtonBorderWidth = productCardSecondaryCtaButtonBorderWidth
        self.ctaButtonBorderRadius = ctaButtonBorderRadius
        self.ctaButtonHorizontalPadding = ctaButtonHorizontalPadding
        self.ctaButtonVerticalPadding = ctaButtonVerticalPadding
        self.ctaButtonFontSize = ctaButtonFontSize
        self.ctaButtonFontWeight = ctaButtonFontWeight
        self.ctaButtonIconSize = ctaButtonIconSize
        self.agentIconSize = agentIconSize
        self.agentIconSpacing = agentIconSpacing
        self.headerTitleFontSize = headerTitleFontSize
        self.welcomeTitleFontSize = welcomeTitleFontSize
        self.welcomeTextAlign = welcomeTextAlign
        self.welcomeContentPadding = welcomeContentPadding
        self.welcomePromptImageSize = welcomePromptImageSize
        self.welcomePromptSpacing = welcomePromptSpacing
        self.welcomeTitleBottomSpacing = welcomeTitleBottomSpacing
        self.welcomePromptsTopSpacing = welcomePromptsTopSpacing
        self.welcomePromptPadding = welcomePromptPadding
        self.welcomePromptCornerRadius = welcomePromptCornerRadius
        self.thinkingDotSize = thinkingDotSize
        self.thinkingDotSpacing = thinkingDotSpacing
        self.thinkingBubbleBorderRadius = thinkingBubbleBorderRadius
        self.thinkingBubblePaddingHorizontal = thinkingBubblePaddingHorizontal
        self.thinkingBubblePaddingVertical = thinkingBubblePaddingVertical
        self.thinkingDotVerticalAlignment = thinkingDotVerticalAlignment
        self.suggestionItemBorderRadius = suggestionItemBorderRadius
    }

    func resolvedMessagePadding(isUserMessage: Bool, hasAgentIcon: Bool) -> ConciergePadding {
        if isUserMessage { return messagePadding }
        if let agentMessagePadding { return agentMessagePadding }
        guard hasAgentIcon else { return messagePadding }
        return ConciergePadding(top: messagePadding.top, bottom: messagePadding.bottom, leading: 0, trailing: 0)
    }
}

/// Typography configuration (font families, sizes, line heights, weights)
public struct ConciergeTypography: Codable {
    /// Font family name (ex: "MarkerFelt-Thin")
    /// Expects a single font name. If empty or not provided, uses system font.
    public var fontFamily: String
    public var fontSize: CGFloat
    public var lineHeight: CGFloat
    public var fontWeight: CodableFontWeight
    /// Font weight applied to inline hyperlinks in message text. When nil, links inherit `fontWeight`.
    public var linkFontWeight: CodableFontWeight?
    /// Whether inline hyperlinks in message text are underlined. Defaults to `true` (WCAG 1.4.1).
    public var linkUnderline: Bool

    public init(
        fontFamily: String = "",
        fontSize: CGFloat = 16,
        // Interpreted as a multiplier (ex: 1.25 means 125% line height).
        // Default is 1.0 to match typical system typography unless a theme explicitly overrides it.
        lineHeight: CGFloat = 1.0,
        fontWeight: CodableFontWeight = .regular,
        linkFontWeight: CodableFontWeight? = nil,
        linkUnderline: Bool = true
    ) {
        self.fontFamily = fontFamily
        self.fontSize = fontSize
        self.lineHeight = lineHeight
        self.fontWeight = fontWeight
        self.linkFontWeight = linkFontWeight
        self.linkUnderline = linkUnderline
    }
}

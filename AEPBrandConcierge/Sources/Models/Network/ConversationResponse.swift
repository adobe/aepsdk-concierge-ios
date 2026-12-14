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

import Foundation

/// Response content from the conversation service.
public struct ConversationResponse: Codable {
    public let message: String
    public let promptSuggestions: [String]?
    public let multimodalElements: MultimodalElements?
    public let sources: [Source]?
    public let linkHints: [LinkHint]?
    public let state: String?
    public let feedback: ConversationFeedbackInfo?
    /// Present only on a voice-bootstrap turn; carries the voice session credentials. Optional, so
    /// text-turn responses (which omit this key) decode unchanged. Internal: the voice wire format
    /// belongs to the service and is not part of the public API.
    let voice: VoicePayload?

    #if DEBUG
    var debugLogDescription: String? {
        if multimodalElements?.elements.contains(where: \.hasCompleteRawElement) == true {
            return "[native card payload omitted]"
        }
        guard let data = try? JSONEncoder().encode(self), let json = String(data: data, encoding: .utf8) else {
            return nil
        }
        return json.prettyPrintedJSON()
    }
    #endif
}

/// Feedback metadata returned with an agent response.
public struct ConversationFeedbackInfo: Codable {
    /// Whether this message is eligible for end-user feedback. Defaults to `false` when absent.
    public let eligible: Bool

    private enum CodingKeys: String, CodingKey {
        case eligible
    }

    public init(eligible: Bool = false) {
        self.eligible = eligible
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        eligible = try container.decodeIfPresent(Bool.self, forKey: .eligible) ?? false
    }
}

/// Container for multimodal content elements.
public struct MultimodalElements: Codable {
    public let type: String?
    public let elements: [MultimodalElement]

    enum CodingKeys: String, CodingKey {
        case type
        case elements
    }

    public init(type: String? = nil, elements: [MultimodalElement]) {
        self.type = type
        self.elements = elements
    }

    public init(from decoder: Decoder) throws {
        // Correct shape is an object with an `elements` array
        if let container = try? decoder.container(keyedBy: CodingKeys.self) {
            type = try container.decodeIfPresent(String.self, forKey: .type)
            elements = try container.decodeIfPresent([MultimodalElement].self, forKey: .elements) ?? []
            return
        }

        // Currently server returns array format for intermediate responses; ignore
        if (try? decoder.unkeyedContainer()) != nil {
            type = nil
            elements = []
            return
        }

        // Default to empty
        type = nil
        elements = []
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(type, forKey: .type)
        try container.encode(elements, forKey: .elements)
    }
}

/// The resolved rendering category of a multimodal element.
/// Derived from the raw `type` string on `MultimodalElement`.
enum MultimodalElementType: Equatable {
    /// A call to action button
    case ctaButton
    /// An unknown or unspecified element type.
    /// The associated value holds the raw type string received from the server (if it exists).
    case unknown(String?)

    init(rawType: String?) {
        switch rawType {
        case "ctaButton": self = .ctaButton
        default: self = .unknown(rawType)
        }
    }
}

/// A single multimodal content element (e.g., product card).
public struct MultimodalElement: Codable {
    public let id: String?
    public let type: String?
    public let rendererId: String?
    public let width: Int?
    public let height: Int?
    public let thumbnailWidth: Int?
    public let thumbnailHeight: Int?
    public let entityInfo: EntityInfo?
    /// The complete original JSON object for in-budget custom elements, retained so renderer-owned fields survive encoding.
    private let rawJSON: [String: CardJSONValue]?

    var hasCompleteRawElement: Bool { rawJSON != nil }

    /// A new Foundation copy of the captured custom JSON object, or empty when no raw object was captured.
    /// Builds the copy on each access.
    var rawElement: [String: Any] { rawJSON?.mapValues(\.foundationValue) ?? [:] }

    /// Native occurrence identity follows Android's nonempty scalar ID, otherwise array position.
    var nativeElementId: String? {
        let value: String?
        switch rawJSON?["id"] {
        case .string(let id): value = id
        case .integer(let id): value = String(id)
        case .unsignedInteger(let id): value = String(id)
        case .number(let id): value = NSDecimalNumber(decimal: id).stringValue
        case .boolean(let id): value = id ? "true" : "false"
        default: value = id
        }
        return value.flatMap { $0.isEmpty ? nil : $0 }
    }

    enum CodingKeys: String, CodingKey {
        case id
        case type
        case rendererId
        case width
        case height
        case thumbnail_width
        case thumbnail_height
        case entity_info
    }

    public init(id: String? = nil, type: String? = nil, rendererId: String? = nil, width: Int? = nil,
                height: Int? = nil, thumbnailWidth: Int? = nil, thumbnailHeight: Int? = nil,
                entityInfo: EntityInfo? = nil) {
        self.id = id
        self.type = type
        self.rendererId = rendererId
        self.width = width
        self.height = height
        self.thumbnailWidth = thumbnailWidth
        self.thumbnailHeight = thumbnailHeight
        self.entityInfo = type == "custom" ? nil : entityInfo
        self.rawJSON = nil
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        let rawType = try? container.decode(String.self, forKey: .type)
        let rawRendererId = try? container.decode(String.self, forKey: .rendererId)
        if rawType == "custom" {
            // Custom data is renderer-owned, even when no renderer is currently registered.
            rawJSON = try? CardJSONValue.decodeObject(from: decoder)
            id = try? container.decode(String.self, forKey: .id)
            type = rawType
            rendererId = rawRendererId
            width = try? container.decode(Int.self, forKey: .width)
            height = try? container.decode(Int.self, forKey: .height)
            thumbnailWidth = try? container.decode(Int.self, forKey: .thumbnail_width)
            thumbnailHeight = try? container.decode(Int.self, forKey: .thumbnail_height)
            entityInfo = nil
            return
        }
        rawJSON = nil
        id = try container.decodeIfPresent(String.self, forKey: .id)
        type = try container.decodeIfPresent(String.self, forKey: .type)
        rendererId = rawRendererId
        width = try container.decodeIfPresent(Int.self, forKey: .width)
        height = try container.decodeIfPresent(Int.self, forKey: .height)
        thumbnailWidth = try container.decodeIfPresent(Int.self, forKey: .thumbnail_width)
        thumbnailHeight = try container.decodeIfPresent(Int.self, forKey: .thumbnail_height)
        entityInfo = try container.decodeIfPresent(EntityInfo.self, forKey: .entity_info)
    }

    public func encode(to encoder: Encoder) throws {
        if let rawJSON {
            var container = encoder.singleValueContainer()
            try container.encode(rawJSON)
            return
        }
        var container = encoder.container(keyedBy: CodingKeys.self)

        try container.encodeIfPresent(id, forKey: .id)
        try container.encodeIfPresent(type, forKey: .type)
        try container.encodeIfPresent(rendererId, forKey: .rendererId)
        try container.encodeIfPresent(width, forKey: .width)
        try container.encodeIfPresent(height, forKey: .height)
        try container.encodeIfPresent(thumbnailWidth, forKey: .thumbnail_width)
        try container.encodeIfPresent(thumbnailHeight, forKey: .thumbnail_height)
        try container.encodeIfPresent(entityInfo, forKey: .entity_info)
    }

    /// The resolved element type derived from the raw `type` string.
    var elementType: MultimodalElementType {
        MultimodalElementType(rawType: type)
    }
}

/// Entity information for product cards.
public struct EntityInfo: Codable {
    public let productName: String?
    public let productDescription: String?
    public let description: String?
    public let productPageURL: String?
    public let details: String?
    public let learningResource: String?
    public let productImageURL: String?
    public let backgroundColor: String?
    public let logo: String?
    public let primary: ActionButton?
    public let secondary: ActionButton?
    public let productPrice: String?
    public let productWasPrice: String?
    public let productBadge: String?

    private enum CodingKeys: String, CodingKey {
        case productName, productDescription, description, productPageURL, details
        case learningResource, productImageURL, backgroundColor, logo, primary, secondary
        case productPrice, productWasPrice, productBadge
    }

    /// Explicit memberwise init — declaring a custom `init(from:)` below suppresses Swift's
    /// synthesized one.
    public init(
        productName: String? = nil,
        productDescription: String? = nil,
        description: String? = nil,
        productPageURL: String? = nil,
        details: String? = nil,
        learningResource: String? = nil,
        productImageURL: String? = nil,
        backgroundColor: String? = nil,
        logo: String? = nil,
        primary: ActionButton? = nil,
        secondary: ActionButton? = nil,
        productPrice: String? = nil,
        productWasPrice: String? = nil,
        productBadge: String? = nil
    ) {
        self.productName = productName
        self.productDescription = productDescription
        self.description = description
        self.productPageURL = productPageURL
        self.details = details
        self.learningResource = learningResource
        self.productImageURL = productImageURL
        self.backgroundColor = backgroundColor
        self.logo = logo
        self.primary = primary
        self.secondary = secondary
        self.productPrice = productPrice
        self.productWasPrice = productWasPrice
        self.productBadge = productBadge
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        productName = try container.decodeIfPresent(String.self, forKey: .productName)
        productDescription = try container.decodeIfPresent(String.self, forKey: .productDescription)
        description = try container.decodeIfPresent(String.self, forKey: .description)
        productPageURL = try container.decodeIfPresent(String.self, forKey: .productPageURL)
        details = try container.decodeIfPresent(String.self, forKey: .details)
        learningResource = try container.decodeIfPresent(String.self, forKey: .learningResource)
        productImageURL = try container.decodeIfPresent(String.self, forKey: .productImageURL)
        backgroundColor = try container.decodeIfPresent(String.self, forKey: .backgroundColor)
        logo = try container.decodeIfPresent(String.self, forKey: .logo)
        // A malformed primary/secondary action (e.g. a wrong-type `text`) degrades to nil instead
        // of failing this whole decode — since MultimodalElement/[MultimodalElement] propagate
        // decode errors upward, one bad action button would otherwise silently drop every card in
        // the response.
        primary = (try? container.decodeIfPresent(ActionButton.self, forKey: .primary)) ?? nil
        secondary = (try? container.decodeIfPresent(ActionButton.self, forKey: .secondary)) ?? nil
        productPrice = try container.decodeIfPresent(String.self, forKey: .productPrice)
        productWasPrice = try container.decodeIfPresent(String.self, forKey: .productWasPrice)
        productBadge = try container.decodeIfPresent(String.self, forKey: .productBadge)
    }
}

/// A labeled link used for element actions.
/// Used as the primary/secondary action on product cards, and as the payload for `ctaButton` multimodal elements.
public struct ActionButton: Codable {
    public let text: String
    /// Optional — a text-only action (no destination) is valid; callers that require a
    /// destination (e.g. the product card's CTA button) check this themselves.
    public let url: String?
    /// Optional conversation summary (`entity_info.primary.summary`). Never displayed; a standalone
    /// CTA button appends it to `url` as a `summary` query parameter when tapped (see
    /// `CtaSummaryURLBuilder`). Ignored by product card actions. Always trimmed and non-empty when set.
    let summary: String?

    init(text: String, url: String?, summary: String? = nil) {
        self.text = text
        self.url = url
        self.summary = ActionButton.normalizedSummary(summary)
    }

    private enum CodingKeys: String, CodingKey {
        case text
        case url
        case summary
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        text = try container.decode(String.self, forKey: .text)
        url = try container.decodeIfPresent(String.self, forKey: .url)
        // `summary` is optional metadata: a non-string value (number, bool, object, array) is
        // ignored rather than failing the whole action.
        summary = ActionButton.normalizedSummary((try? container.decodeIfPresent(String.self, forKey: .summary)) ?? nil)
    }

    // `summary` is not encoded so it never shows up in debug logs of the encoded response.
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(text, forKey: .text)
        try container.encodeIfPresent(url, forKey: .url)
    }

    private static func normalizedSummary(_ summary: String?) -> String? {
        guard let trimmed = summary?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }
}

extension ActionButton: CustomStringConvertible, CustomReflectable {
    // Hides the summary text, which may contain personal data, from printing and debug dumps.
    public var description: String {
        "ActionButton(text: \(text), url: \(url ?? "nil"), hasSummary: \(summary != nil))"
    }

    public var customMirror: Mirror {
        Mirror(self, children: ["text": text, "url": url as Any, "hasSummary": summary != nil])
    }
}

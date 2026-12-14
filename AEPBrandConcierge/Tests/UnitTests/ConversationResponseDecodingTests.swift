/*
 Copyright 2026 Adobe. All rights reserved.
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

final class ConversationResponseDecodingTests: XCTestCase {

    // MARK: - EntityInfo decoding

    func test_entityInfo_decodesNewProductFields() throws {
        // Given
        let json = """
        {
            "productName": "Widget Pro",
            "productPrice": "$22.99/mo",
            "productWasPrice": "$31.99/mo",
            "productBadge": "Best Seller"
        }
        """.data(using: .utf8)!

        // When
        let entityInfo = try JSONDecoder().decode(EntityInfo.self, from: json)

        // Then
        XCTAssertEqual(entityInfo.productName, "Widget Pro")
        XCTAssertEqual(entityInfo.productPrice, "$22.99/mo")
        XCTAssertEqual(entityInfo.productWasPrice, "$31.99/mo")
        XCTAssertEqual(entityInfo.productBadge, "Best Seller")
    }

    func test_entityInfo_newFieldsAreOptional_missingFieldsDecodeAsNil() throws {
        // Given — no price/badge fields present
        let json = """
        {
            "productName": "Gadget Basic"
        }
        """.data(using: .utf8)!

        // When
        let entityInfo = try JSONDecoder().decode(EntityInfo.self, from: json)

        // Then
        XCTAssertEqual(entityInfo.productName, "Gadget Basic")
        XCTAssertNil(entityInfo.productPrice)
        XCTAssertNil(entityInfo.productWasPrice)
        XCTAssertNil(entityInfo.productBadge)
    }

    func test_entityInfo_decodesAllFields() throws {
        // Given
        let json = """
        {
            "productName": "Super Tool",
            "productDescription": "All-in-one toolkit",
            "description": "General description",
            "productPageURL": "https://example.com/products/super-tool",
            "details": "Some details",
            "learningResource": "https://example.com/learn/super-tool",
            "productImageURL": "https://example.com/images/super-tool.png",
            "backgroundColor": "#FF0000",
            "logo": "https://example.com/images/logo.png",
            "primary": { "text": "Buy", "url": "https://example.com/buy" },
            "secondary": { "text": "Try", "url": "https://example.com/try" },
            "productPrice": "$14.99",
            "productWasPrice": "$19.99",
            "productBadge": "New"
        }
        """.data(using: .utf8)!

        // When
        let entityInfo = try JSONDecoder().decode(EntityInfo.self, from: json)

        // Then
        XCTAssertEqual(entityInfo.productName, "Super Tool")
        XCTAssertEqual(entityInfo.productDescription, "All-in-one toolkit")
        XCTAssertEqual(entityInfo.description, "General description")
        XCTAssertEqual(entityInfo.productPageURL, "https://example.com/products/super-tool")
        XCTAssertEqual(entityInfo.details, "Some details")
        XCTAssertEqual(entityInfo.learningResource, "https://example.com/learn/super-tool")
        XCTAssertEqual(entityInfo.productImageURL, "https://example.com/images/super-tool.png")
        XCTAssertEqual(entityInfo.backgroundColor, "#FF0000")
        XCTAssertEqual(entityInfo.logo, "https://example.com/images/logo.png")
        XCTAssertEqual(entityInfo.primary?.text, "Buy")
        XCTAssertEqual(entityInfo.primary?.url, "https://example.com/buy")
        XCTAssertEqual(entityInfo.secondary?.text, "Try")
        XCTAssertEqual(entityInfo.secondary?.url, "https://example.com/try")
        XCTAssertEqual(entityInfo.productPrice, "$14.99")
        XCTAssertEqual(entityInfo.productWasPrice, "$19.99")
        XCTAssertEqual(entityInfo.productBadge, "New")
    }

    func test_entityInfo_emptyJSON_decodesWithAllNil() throws {
        // Given
        let json = "{}".data(using: .utf8)!

        // When
        let entityInfo = try JSONDecoder().decode(EntityInfo.self, from: json)

        // Then
        XCTAssertNil(entityInfo.productName)
        XCTAssertNil(entityInfo.productDescription)
        XCTAssertNil(entityInfo.productPageURL)
        XCTAssertNil(entityInfo.productImageURL)
        XCTAssertNil(entityInfo.productPrice)
        XCTAssertNil(entityInfo.productWasPrice)
        XCTAssertNil(entityInfo.productBadge)
        XCTAssertNil(entityInfo.primary)
        XCTAssertNil(entityInfo.secondary)
    }

    // MARK: - MultimodalElement decoding (snake_case keys)

    func test_multimodalElement_decodesSnakeCaseKeys() throws {
        // Given
        let json = """
        {
            "id": "prod-1",
            "type": "product",
            "width": 800,
            "height": 600,
            "thumbnail_width": 200,
            "thumbnail_height": 150,
            "entity_info": {
                "productName": "Video Editor",
                "productPrice": "$22.99"
            }
        }
        """.data(using: .utf8)!

        // When
        let element = try JSONDecoder().decode(MultimodalElement.self, from: json)

        // Then
        XCTAssertEqual(element.id, "prod-1")
        XCTAssertEqual(element.type, "product")
        XCTAssertEqual(element.width, 800)
        XCTAssertEqual(element.height, 600)
        XCTAssertEqual(element.thumbnailWidth, 200)
        XCTAssertEqual(element.thumbnailHeight, 150)
        XCTAssertEqual(element.entityInfo?.productName, "Video Editor")
        XCTAssertEqual(element.entityInfo?.productPrice, "$22.99")
    }

    func test_multimodalElement_minimalJSON_decodesWithNils() throws {
        // Given
        let json = "{}".data(using: .utf8)!

        // When
        let element = try JSONDecoder().decode(MultimodalElement.self, from: json)

        // Then
        XCTAssertNil(element.id)
        XCTAssertNil(element.type)
        XCTAssertNil(element.width)
        XCTAssertNil(element.height)
        XCTAssertNil(element.thumbnailWidth)
        XCTAssertNil(element.thumbnailHeight)
        XCTAssertNil(element.entityInfo)
    }

    func test_multimodalElement_encodesBackToSnakeCaseKeys() throws {
        // Given
        let element = MultimodalElement(
            id: "e1",
            type: "product",
            thumbnailWidth: 100,
            thumbnailHeight: 75,
            entityInfo: nil
        )

        // When
        let data = try JSONEncoder().encode(element)
        let dict = try JSONSerialization.jsonObject(with: data) as? [String: Any]

        // Then — verify encoded JSON uses snake_case keys
        XCTAssertNotNil(dict?["thumbnail_width"])
        XCTAssertNotNil(dict?["thumbnail_height"])
        XCTAssertNotNil(dict?["id"])
        XCTAssertNil(dict?["thumbnailWidth"])
        XCTAssertNil(dict?["thumbnailHeight"])
    }

    // MARK: - MultimodalElements decoding (object vs array shape)

    func test_multimodalElements_objectShape_decodesCorrectly() throws {
        // Given
        let json = """
        {
            "type": "products",
            "elements": [
                { "id": "p1", "entity_info": { "productName": "App A" } },
                { "id": "p2", "entity_info": { "productName": "App B" } }
            ]
        }
        """.data(using: .utf8)!

        // When
        let multimodal = try JSONDecoder().decode(MultimodalElements.self, from: json)

        // Then
        XCTAssertEqual(multimodal.type, "products")
        XCTAssertEqual(multimodal.elements.count, 2)
        XCTAssertEqual(multimodal.elements[0].id, "p1")
        XCTAssertEqual(multimodal.elements[0].entityInfo?.productName, "App A")
        XCTAssertEqual(multimodal.elements[1].id, "p2")
    }

    func test_multimodalElements_arrayShape_decodesAsEmpty() throws {
        // Given — server intermediate response sends an array instead of object
        let json = "[1, 2, 3]".data(using: .utf8)!

        // When
        let multimodal = try JSONDecoder().decode(MultimodalElements.self, from: json)

        // Then
        XCTAssertNil(multimodal.type)
        XCTAssertTrue(multimodal.elements.isEmpty)
    }

    func test_multimodalElements_objectWithNoElements_defaultsToEmptyArray() throws {
        // Given
        let json = """
        { "type": "products" }
        """.data(using: .utf8)!

        // When
        let multimodal = try JSONDecoder().decode(MultimodalElements.self, from: json)

        // Then
        XCTAssertEqual(multimodal.type, "products")
        XCTAssertTrue(multimodal.elements.isEmpty)
    }

    func test_multimodalElement_ctaButton_decodesTypeAndPrimary() throws {
        // Given
        let json = """
        {
            "type": "ctaButton",
            "id": "service-intent-live-chat",
            "entity_info": {
                "primary": {
                    "text": "Chat now",
                    "url": "https://www.example.com/live-chat"
                }
            }
        }
        """.data(using: .utf8)!

        // When
        let element = try JSONDecoder().decode(MultimodalElement.self, from: json)

        // Then
        XCTAssertEqual(element.type, "ctaButton")
        XCTAssertEqual(element.id, "service-intent-live-chat")
        XCTAssertEqual(element.entityInfo?.primary?.text, "Chat now")
        XCTAssertEqual(element.entityInfo?.primary?.url, "https://www.example.com/live-chat")
        XCTAssertNil(element.width)
        XCTAssertNil(element.height)
        XCTAssertNil(element.thumbnailWidth)
        XCTAssertNil(element.thumbnailHeight)
    }

    // MARK: - ActionButton summary

    private func decodeAction(primaryJSON: String) throws -> ActionButton? {
        let json = """
        { "type": "ctaButton", "id": "cta-1", "entity_info": { "primary": \(primaryJSON) } }
        """.data(using: .utf8)!
        return try JSONDecoder().decode(MultimodalElement.self, from: json).entityInfo?.primary
    }

    func test_actionButton_decodesAndTrimsSummary() throws {
        let action = try XCTUnwrap(decodeAction(primaryJSON: """
        {
            "text": "Chat now",
            "url": "https://www.example.com/live-chat",
            "summary": "  The customer asked about a refund.  ",
            "handoff": "abc123",
            "priority": 2,
            "nested": { "a": "b" }
        }
        """))

        XCTAssertEqual(action.text, "Chat now")
        XCTAssertEqual(action.url, "https://www.example.com/live-chat")
        XCTAssertEqual(action.summary, "The customer asked about a refund.")
    }

    func test_actionButton_missingSummary_decodesAsNil() throws {
        let action = try XCTUnwrap(decodeAction(primaryJSON: #"{ "text": "Chat now", "url": "https://www.example.com/live-chat" }"#))

        XCTAssertNil(action.summary)
    }

    func test_actionButton_blankOrNonStringSummary_decodesAsNil() throws {
        for summary in [#""   ""#, #""""#, #""\n\t""#, "null", "42", "1.5", "true", #"{ "a": "b" }"#, #"["x"]"#, "[]", "{}"] {
            let action = try XCTUnwrap(
                decodeAction(primaryJSON: #"{ "text": "Chat now", "url": "https://www.example.com/live-chat", "summary": \#(summary) }"#),
                "summary=\(summary)"
            )
            XCTAssertEqual(action.text, "Chat now", "summary=\(summary)")
            XCTAssertEqual(action.url, "https://www.example.com/live-chat", "summary=\(summary)")
            XCTAssertNil(action.summary, "summary=\(summary)")
        }
    }

    func test_actionButton_primaryNotAnObject_decodesAsNil() throws {
        XCTAssertNil(try decodeAction(primaryJSON: #""https://www.example.com/live-chat""#))
    }

    func test_actionButton_productCardActionsWithSummary_decodeUnchanged() throws {
        let json = """
        {
            "id": "product-1",
            "entity_info": {
                "productName": "Product",
                "primary": { "text": "Buy", "url": "https://primary.example.com", "summary": "s" },
                "secondary": { "text": "Learn more", "url": "https://secondary.example.com?a=1", "summary": "s" }
            }
        }
        """.data(using: .utf8)!

        let element = try JSONDecoder().decode(MultimodalElement.self, from: json)

        XCTAssertEqual(element.entityInfo?.productName, "Product")
        XCTAssertEqual(element.entityInfo?.primary?.text, "Buy")
        XCTAssertEqual(element.entityInfo?.primary?.url, "https://primary.example.com")
        XCTAssertEqual(element.entityInfo?.secondary?.text, "Learn more")
        XCTAssertEqual(element.entityInfo?.secondary?.url, "https://secondary.example.com?a=1")
    }

    func test_actionButton_init_normalizesSummary() {
        XCTAssertNil(ActionButton(text: "Chat", url: "https://example.com").summary)
        XCTAssertNil(ActionButton(text: "Chat", url: "https://example.com", summary: "   ").summary)
        XCTAssertEqual(ActionButton(text: "Chat", url: "https://example.com", summary: " hi ").summary, "hi")
    }

    func test_actionButton_printing_hidesSummaryText() {
        let action = ActionButton(text: "Chat", url: "https://example.com", summary: "secret summary")
        var dumped = ""
        dump(MessageTemplate.ctaButton(action), to: &dumped)

        let outputs = [
            "\(action)",
            String(describing: action),
            String(reflecting: action),
            String(describing: MessageTemplate.ctaButton(action)),
            String(reflecting: [action]),
            dumped
        ]

        XCTAssertEqual("\(action)", "ActionButton(text: Chat, url: https://example.com, hasSummary: true)")
        for output in outputs {
            XCTAssertFalse(output.contains("secret summary"), output)
            XCTAssertTrue(output.contains("hasSummary"), output)
        }
    }

    func test_actionButton_printing_withoutSummary() {
        XCTAssertEqual(
            "\(ActionButton(text: "Chat", url: nil))",
            "ActionButton(text: Chat, url: nil, hasSummary: false)"
        )
    }

    func test_actionButton_encode_leavesOutSummary() throws {
        let original = ActionButton(text: "Chat", url: "https://example.com", summary: "hi")

        let data = try JSONEncoder().encode(original)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let decoded = try JSONDecoder().decode(ActionButton.self, from: data)

        XCTAssertEqual(Set(json.keys), ["text", "url"])
        XCTAssertEqual(decoded.text, "Chat")
        XCTAssertEqual(decoded.url, "https://example.com")
        XCTAssertNil(decoded.summary)
    }

    func test_multimodalElements_encodeDecodeRoundtrip() throws {
        // Given
        let original = MultimodalElements(type: "cards", elements: [
            MultimodalElement(id: "x1", type: "product", thumbnailWidth: 100, thumbnailHeight: 100)
        ])

        // When
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(MultimodalElements.self, from: data)

        // Then
        XCTAssertEqual(decoded.type, "cards")
        XCTAssertEqual(decoded.elements.count, 1)
        XCTAssertEqual(decoded.elements[0].id, "x1")
        XCTAssertEqual(decoded.elements[0].thumbnailWidth, 100)
    }

    // MARK: - MultimodalElementType resolution

    func test_elementType_ctaButton_resolvesToCtaButton() {
        let element = MultimodalElement(id: "cta-1", type: "ctaButton")
        XCTAssertEqual(element.elementType, .ctaButton)
    }

    func test_elementType_nilType_resolvesToUnknownNil() {
        let element = MultimodalElement(id: "prod-1", type: nil)
        XCTAssertEqual(element.elementType, .unknown(nil))
    }

    func test_elementType_productString_resolvesToUnknownProduct() {
        let element = MultimodalElement(id: "prod-1", type: "product")
        XCTAssertEqual(element.elementType, .unknown("product"))
    }

    func test_elementType_unrecognizedString_resolvesToUnknownWithValue() {
        let element = MultimodalElement(id: "x-1", type: "someFutureType")
        XCTAssertEqual(element.elementType, .unknown("someFutureType"))
    }

    func test_elementType_init_rawType_ctaButton() {
        XCTAssertEqual(MultimodalElementType(rawType: "ctaButton"), .ctaButton)
    }

    func test_elementType_init_rawType_nil() {
        XCTAssertEqual(MultimodalElementType(rawType: nil), .unknown(nil))
    }

    func test_elementType_init_rawType_unrecognized() {
        XCTAssertEqual(MultimodalElementType(rawType: "video"), .unknown("video"))
    }

    // MARK: - ConversationFeedbackInfo decoding

    func test_feedbackInfo_eligibleTrue_decodes() throws {
        let json = #"{"eligible": true}"#.data(using: .utf8)!

        let info = try JSONDecoder().decode(ConversationFeedbackInfo.self, from: json)

        XCTAssertTrue(info.eligible)
    }

    func test_feedbackInfo_eligibleFalse_decodes() throws {
        let json = #"{"eligible": false}"#.data(using: .utf8)!

        let info = try JSONDecoder().decode(ConversationFeedbackInfo.self, from: json)

        XCTAssertFalse(info.eligible)
    }

    func test_feedbackInfo_missingEligible_defaultsToFalse() throws {
        let json = "{}".data(using: .utf8)!

        let info = try JSONDecoder().decode(ConversationFeedbackInfo.self, from: json)

        XCTAssertFalse(info.eligible)
    }

    func test_feedbackInfo_encodeDecodeRoundtrip_preservesEligible() throws {
        let original = ConversationFeedbackInfo(eligible: true)

        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(ConversationFeedbackInfo.self, from: data)

        XCTAssertTrue(decoded.eligible)
    }

    // MARK: - ConversationResponse.feedback decoding

    func test_conversationResponse_withFeedbackEligibleTrue_decodes() throws {
        let json = """
        {
            "message": "Hi there",
            "feedback": { "eligible": true }
        }
        """.data(using: .utf8)!

        let response = try JSONDecoder().decode(ConversationResponse.self, from: json)

        XCTAssertEqual(response.message, "Hi there")
        XCTAssertEqual(response.feedback?.eligible, true)
    }

    func test_conversationResponse_missingFeedback_decodesAsNil() throws {
        let json = """
        {
            "message": "Hi there"
        }
        """.data(using: .utf8)!

        let response = try JSONDecoder().decode(ConversationResponse.self, from: json)

        XCTAssertNil(response.feedback)
    }

    /// Consumer-side default: when the server omits `feedback` entirely, callers should treat
    /// the message as not eligible for feedback (`response.feedback?.eligible ?? false == false`).
    func test_conversationResponse_missingFeedback_consumerDefaultsToFalse() throws {
        let json = """
        {
            "message": "Hi there"
        }
        """.data(using: .utf8)!

        let response = try JSONDecoder().decode(ConversationResponse.self, from: json)

        XCTAssertFalse(response.feedback?.eligible ?? false)
    }

    func test_conversationResponse_withFeedbackEmptyObject_eligibleDefaultsToFalse() throws {
        let json = """
        {
            "message": "Hi there",
            "feedback": {}
        }
        """.data(using: .utf8)!

        let response = try JSONDecoder().decode(ConversationResponse.self, from: json)

        XCTAssertNotNil(response.feedback)
        XCTAssertEqual(response.feedback?.eligible, false)
    }

    // MARK: - VoicePayload decoding

    func test_voicePayload_livekitSession_decodesUrlAndToken() throws {
        // Given
        let json = """
        {
            "type": "livekit_session",
            "livekitUrl": "wss://rtc.example.com",
            "token": "session-abc"
        }
        """.data(using: .utf8)!

        // When
        let voice = try JSONDecoder().decode(VoicePayload.self, from: json)

        // Then
        XCTAssertEqual(voice.type, VoicePayload.SessionType.livekitSession)
        XCTAssertEqual(voice.livekitUrl, "wss://rtc.example.com")
        XCTAssertEqual(voice.token, "session-abc")
    }

    func test_voicePayload_otherType_decodesWithNilCredentials() throws {
        // Given — a non-session payload the client ignores must still decode
        let json = """
        { "type": "done" }
        """.data(using: .utf8)!

        // When
        let voice = try JSONDecoder().decode(VoicePayload.self, from: json)

        // Then
        XCTAssertEqual(voice.type, "done")
        XCTAssertNil(voice.livekitUrl)
        XCTAssertNil(voice.token)
    }

    func test_conversationResponse_withVoice_decodesVoicePayload() throws {
        // Given
        let json = """
        {
            "message": "",
            "voice": {
                "type": "livekit_session",
                "livekitUrl": "wss://rtc.example.com",
                "token": "session-abc"
            }
        }
        """.data(using: .utf8)!

        // When
        let response = try JSONDecoder().decode(ConversationResponse.self, from: json)

        // Then
        XCTAssertEqual(response.voice?.type, VoicePayload.SessionType.livekitSession)
        XCTAssertEqual(response.voice?.livekitUrl, "wss://rtc.example.com")
        XCTAssertEqual(response.voice?.token, "session-abc")
    }

    func test_conversationResponse_withoutVoice_decodesAsNil() throws {
        // Given — an ordinary text-turn response
        let json = """
        {
            "message": "Hi there",
            "promptSuggestions": ["a", "b"]
        }
        """.data(using: .utf8)!

        // When
        let response = try JSONDecoder().decode(ConversationResponse.self, from: json)

        // Then
        XCTAssertEqual(response.message, "Hi there")
        XCTAssertEqual(response.promptSuggestions, ["a", "b"])
        XCTAssertNil(response.voice)
    }

    // MARK: - Native card elements

    func test_multimodalElement_registeredCustomTypeKeepsUnknownValuesAndInvalidBuiltInFields() throws {
        let response = """
        {"type":"custom","rendererId":"test.raw","entity_info":{"products":[{"id":3,"extra":null}],"primary":{"text":42}},
        "unknown":{"flags":[true,false,null]},"id":42}
        """
        let element = try CardJSONValue.decode(MultimodalElement.self, from: Data(response.utf8))
        XCTAssertNil(element.id)
        XCTAssertEqual(element.type, "custom")
        XCTAssertEqual(element.rendererId, "test.raw")
        XCTAssertNil(element.entityInfo)
        XCTAssertTrue(element.hasCompleteRawElement)
        let info = try XCTUnwrap(element.rawElement["entity_info"] as? [String: Any])
        XCTAssertTrue((info["products"] as? [[String: Any]])?[0]["extra"] is NSNull)
        let nested = try XCTUnwrap(element.rawElement["unknown"] as? [String: Any])
        XCTAssertTrue((nested["flags"] as? [Any])?[2] is NSNull)
        let encoded = try JSONEncoder().encode(element)
        XCTAssertNotNil(try JSONSerialization.jsonObject(with: encoded) as? [String: Any])
    }

    func test_debugLogDescription_omitsNativePayloadAndKeepsLegacyOutput() throws {
        let nativeJSON = """
        {"message":"hello","multimodalElements":{"elements":[
        {"type":"custom","rendererId":"test.private","entity_info":{"customer":"sensitive-value"}}]}}
        """
        let native = try CardJSONValue.decode(ConversationResponse.self, from: Data(nativeJSON.utf8))
        let description = try XCTUnwrap(native.debugLogDescription)
        XCTAssertEqual(description, "[native card payload omitted]")
        XCTAssertFalse(description.contains("sensitive-value"))

        let legacyJSON = """
        {"message":"hello","multimodalElements":{"elements":[
        {"type":"product","entity_info":{"productName":"Visible product"}}]}}
        """
        let legacy = try CardJSONValue.decode(ConversationResponse.self, from: Data(legacyJSON.utf8))
        let encoded = try JSONEncoder().encode(legacy)
        let originalDescription = try XCTUnwrap(String(data: encoded, encoding: .utf8)).prettyPrintedJSON()
        XCTAssertEqual(legacy.debugLogDescription, originalDescription)
    }

    func test_multimodalElement_plainDecoderKeepsCustomFieldsLenient() throws {
        addTeardownBlock { NativeCardRegistry.resetForTesting() }
        NativeCardRegistry.register(rendererId: "test.snapshot") { _, _, _ in AnyView(EmptyView()) }
        let element = try JSONDecoder().decode(MultimodalElement.self,
            from: Data(#"{"type":"custom","rendererId":"test.snapshot","extra":true}"#.utf8))
        XCTAssertTrue(element.hasCompleteRawElement, "Custom JSON is retained when it can be copied safely")
        let numeric = try JSONDecoder().decode(MultimodalElement.self,
            from: Data(#"{"type":"custom","rendererId":"test.snapshot","id":42}"#.utf8))
        XCTAssertNil(numeric.id)
        XCTAssertNil(numeric.entityInfo)
    }

    func test_multimodalElement_unregisteredCustomIsOpaqueAndPreservesRawJSON() throws {
        let element = try CardJSONValue.decode(MultimodalElement.self,
            from: Data(#"{"id":42,"type":"custom","rendererId":"test.unregistered","entity_info":{"productName":"Built-in"}}"#.utf8))
        XCTAssertTrue(element.hasCompleteRawElement)
        XCTAssertEqual(element.rawElement["rendererId"] as? String, "test.unregistered")
        XCTAssertEqual((element.rawElement["entity_info"] as? [String: Any])?["productName"] as? String, "Built-in")
        XCTAssertNil(element.entityInfo)
        XCTAssertEqual(element.nativeElementId, "42")
    }

    func test_conversationResponse_nativeCardOnly_stillRequiresStringMessage() throws {
        let elements = #""multimodalElements":{"elements":[{"type":"custom","rendererId":"test.required"}]}"#
        for message in ["", #""message":null,"#, #""message":42,"#] {
            let json = "{\(message)\(elements)}"
            XCTAssertThrowsError(try CardJSONValue.decode(ConversationResponse.self, from: Data(json.utf8)))
        }
        let emptyMessage = "{ \"message\":\"\", \(elements) }"
        let response = try CardJSONValue.decode(ConversationResponse.self, from: Data(emptyMessage.utf8))
        XCTAssertEqual(response.message, "")
        XCTAssertTrue(response.multimodalElements?.elements.first?.hasCompleteRawElement == true)
    }
}

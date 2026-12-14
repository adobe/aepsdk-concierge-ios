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

import AEPServices
import SwiftUI
import XCTest
@testable import AEPBrandConcierge

final class ConciergeChatServiceTests: XCTestCase {

    override func tearDown() {
        // The resolver is a shared singleton; clear it so a provider set in one test never leaks.
        ConciergeAuthTokenResolver.shared.setProvider(nil)
        super.tearDown()
    }

    // MARK: - Test Helpers
    
    private func makeConfiguration(
        consentCollectValue: String? = nil,
        ecid: String = "test-ecid-12345",
        identityMap: [String: Any]? = nil,
        surfaces: [String] = ["web://test.adobe.com/surface"]
    ) -> ConciergeConfiguration {
        return ConciergeConfiguration(
            consentCollectValue: consentCollectValue,
            ecid: ecid,
            identityMap: identityMap,
            surfaces: surfaces
        )
    }

    private func makeConfigurationForUrl(
        datastream: String? = "test-datastream",
        server: String? = "edge.adobedc.net",
        region: String? = nil,
        surfaces: [String] = ["web://test.adobe.com/surface"]
    ) -> ConciergeConfiguration {
        return ConciergeConfiguration(
            datastream: datastream,
            ecid: "test-ecid-12345",
            server: server,
            region: region,
            surfaces: surfaces
        )
    }
    
    private func extractPayloadDictionary(from service: ConciergeChatService, query: String) throws -> [String: Any] {
        let payloadData = try service.createChatPayload(query: query)
        guard let payload = try JSONSerialization.jsonObject(with: payloadData) as? [String: Any] else {
            throw NSError(domain: "TestError", code: 0, userInfo: [NSLocalizedDescriptionKey: "Failed to parse payload as dictionary"])
        }
        return payload
    }
    
    private func extractFirstEvent(from payload: [String: Any]) -> [String: Any]? {
        guard let events = payload["events"] as? [[String: Any]],
              let firstEvent = events.first else {
            return nil
        }
        return firstEvent
    }
    
    private func extractConsentState(from event: [String: Any]) -> String? {
        guard let meta = event["meta"] as? [String: Any],
              let consent = meta["consent"] as? [String: Any],
              let state = consent["state"] as? String else {
            return nil
        }
        return state
    }
    
    // MARK: - Consent Metadata Tests
    
    func test_createChatPayload_withConsentY_includesMetaConsentStateIn() throws {
        // Given
        let configuration = makeConfiguration(consentCollectValue: "y")
        let service = ConciergeChatService(configuration: configuration)
        
        // When
        let payload = try extractPayloadDictionary(from: service, query: "Hello")
        let event = extractFirstEvent(from: payload)
        let consentState = extractConsentState(from: event!)
        
        // Then
        XCTAssertEqual(consentState, "in")
    }
    
    func test_createChatPayload_withConsentN_includesMetaConsentStateOut() throws {
        // Given
        let configuration = makeConfiguration(consentCollectValue: "n")
        let service = ConciergeChatService(configuration: configuration)
        
        // When
        let payload = try extractPayloadDictionary(from: service, query: "Hello")
        let event = extractFirstEvent(from: payload)
        let consentState = extractConsentState(from: event!)
        
        // Then
        XCTAssertEqual(consentState, "out")
    }
    
    func test_createChatPayload_withConsentU_includesMetaConsentStateUnknown() throws {
        // Given
        let configuration = makeConfiguration(consentCollectValue: "u")
        let service = ConciergeChatService(configuration: configuration)
        
        // When
        let payload = try extractPayloadDictionary(from: service, query: "Hello")
        let event = extractFirstEvent(from: payload)
        let consentState = extractConsentState(from: event!)
        
        // Then
        XCTAssertEqual(consentState, "unknown")
    }
    
    func test_createChatPayload_withNilConsent_includesMetaConsentStateUnknown() throws {
        // Given
        let configuration = makeConfiguration(consentCollectValue: nil)
        let service = ConciergeChatService(configuration: configuration)
        
        // When
        let payload = try extractPayloadDictionary(from: service, query: "Hello")
        let event = extractFirstEvent(from: payload)
        let consentState = extractConsentState(from: event!)
        
        // Then
        XCTAssertEqual(consentState, "unknown")
    }
    
    func test_createChatPayload_withInvalidConsent_includesMetaConsentStateUnknown() throws {
        // Given
        let configuration = makeConfiguration(consentCollectValue: "invalid")
        let service = ConciergeChatService(configuration: configuration)
        
        // When
        let payload = try extractPayloadDictionary(from: service, query: "Hello")
        let event = extractFirstEvent(from: payload)
        let consentState = extractConsentState(from: event!)
        
        // Then
        XCTAssertEqual(consentState, "unknown")
    }
    
    // MARK: - Payload Structure Tests
    
    func test_createChatPayload_containsMetaObjectAtEventLevel() throws {
        // Given
        let configuration = makeConfiguration(consentCollectValue: "y")
        let service = ConciergeChatService(configuration: configuration)
        
        // When
        let payload = try extractPayloadDictionary(from: service, query: "Test query")
        let event = extractFirstEvent(from: payload)
        
        // Then
        XCTAssertNotNil(event?["meta"], "Payload should contain 'meta' object at event level")
    }
    
    func test_createChatPayload_metaContainsConsentObject() throws {
        // Given
        let configuration = makeConfiguration(consentCollectValue: "y")
        let service = ConciergeChatService(configuration: configuration)
        
        // When
        let payload = try extractPayloadDictionary(from: service, query: "Test query")
        let event = extractFirstEvent(from: payload)
        let meta = event?["meta"] as? [String: Any]
        
        // Then
        XCTAssertNotNil(meta?["consent"], "Meta should contain 'consent' object")
    }
    
    func test_createChatPayload_consentContainsStateKey() throws {
        // Given
        let configuration = makeConfiguration(consentCollectValue: "y")
        let service = ConciergeChatService(configuration: configuration)
        
        // When
        let payload = try extractPayloadDictionary(from: service, query: "Test query")
        let event = extractFirstEvent(from: payload)
        let meta = event?["meta"] as? [String: Any]
        let consent = meta?["consent"] as? [String: Any]
        
        // Then
        XCTAssertNotNil(consent?["state"], "Consent should contain 'state' key")
    }
    
    func test_createChatPayload_containsQueryAndXdmAlongsideMeta() throws {
        // Given
        let configuration = makeConfiguration(consentCollectValue: "y")
        let service = ConciergeChatService(configuration: configuration)
        
        // When
        let payload = try extractPayloadDictionary(from: service, query: "Test query")
        let event = extractFirstEvent(from: payload)
        
        // Then
        XCTAssertNotNil(event?["query"], "Event should contain 'query' object")
        XCTAssertNotNil(event?["xdm"], "Event should contain 'xdm' object")
        XCTAssertNotNil(event?["meta"], "Event should contain 'meta' object")
    }

    // MARK: - Extra XDM Fields (data handoff forwarding)

    func test_createChatPayload_withExtraXDMFields_mergesAlongsideIdentityMap() throws {
        // Given
        let configuration = makeConfiguration(consentCollectValue: "y")
        let service = ConciergeChatService(configuration: configuration)
        let extraXDMFields: [String: Any] = ["commerce": ["order": ["purchaseID": "abc123"]]]

        // When
        let payloadData = try service.createChatPayload(query: "Test query", extraXDMFields: extraXDMFields)
        let payload = try JSONSerialization.jsonObject(with: payloadData) as? [String: Any]
        let xdm = extractFirstEvent(from: payload ?? [:])?["xdm"] as? [String: Any]

        // Then
        XCTAssertNotNil(xdm?["identityMap"], "identityMap should still be present alongside the merged fields")
        let order = (xdm?["commerce"] as? [String: Any])?["order"] as? [String: Any]
        XCTAssertEqual(order?["purchaseID"] as? String, "abc123")
    }

    func test_createChatPayload_withHandoffNull_serializesJsonNull() throws {
        let service = ConciergeChatService(configuration: makeConfiguration())
        let handoff = ConciergeXDMContextStore.merging(
            ["commerce": ["order": ["purchaseID": NSNull()]]],
            over: ["commerce": ["order": ["purchaseID": "old", "currency": "USD"]]]
        )

        let data = try service.createChatPayload(query: "checkout", extraXDMFields: handoff)
        let payload = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let xdm = try XCTUnwrap(extractFirstEvent(from: payload)?["xdm"] as? [String: Any])
        let commerce = try XCTUnwrap(xdm["commerce"] as? [String: Any])
        let order = try XCTUnwrap(commerce["order"] as? [String: Any])

        XCTAssertTrue(order["purchaseID"] is NSNull)
        XCTAssertEqual(order["currency"] as? String, "USD")
    }

    func test_createChatPayload_withExtraXDMFieldsContainingIdentityMap_doesNotOverwriteRealIdentityMap() throws {
        // Given
        let configuration = makeConfiguration(ecid: "real-ecid")
        let service = ConciergeChatService(configuration: configuration)
        let maliciousXDMFields: [String: Any] = ["identityMap": ["ECID": [["id": "attacker-ecid"]]]]

        // When
        let payloadData = try service.createChatPayload(query: "Test query", extraXDMFields: maliciousXDMFields)
        let payload = try JSONSerialization.jsonObject(with: payloadData) as? [String: Any]
        let identityMap = (extractFirstEvent(from: payload ?? [:])?["xdm"] as? [String: Any])?["identityMap"] as? [String: Any]
        let ecidEntries = identityMap?["ECID"] as? [[String: Any]]

        // Then - the SDK's own identityMap always wins on collision
        XCTAssertEqual(ecidEntries?.first?["id"] as? String, "real-ecid")
    }
    
    // identityMap Forwarding Tests

    private func extractXdmIdentityMap(from event: [String: Any]) -> [String: Any]? {
        guard let xdm = event["xdm"] as? [String: Any] else { return nil }
        return xdm[ConciergeConstants.Request.Keys.IDENTITY_MAP] as? [String: Any]
    }

    func test_createChatPayload_withFullIdentityMap_forwardsAllNamespacesVerbatim() throws {
        // Given
        let identityMap: [String: Any] = [
            "ECID": [["id": "test-ecid-12345", "authenticatedState": "ambiguous", "primary": false]],
            "hashedEmail": [["id": "hashed-email-value", "authenticatedState": "authenticated", "primary": true]],
            "CRMID": [["id": "crm-id-value"]]
        ]
        let configuration = makeConfiguration(identityMap: identityMap)
        let service = ConciergeChatService(configuration: configuration)

        // When
        let payload = try extractPayloadDictionary(from: service, query: "Hello")
        let forwardedIdentityMap = extractXdmIdentityMap(from: extractFirstEvent(from: payload)!)

        // Then
        let ecidEntries = forwardedIdentityMap?["ECID"] as? [[String: Any]]
        XCTAssertEqual(ecidEntries?.first?["id"] as? String, "test-ecid-12345")
        XCTAssertEqual(ecidEntries?.first?["authenticatedState"] as? String, "ambiguous")
        XCTAssertEqual(ecidEntries?.first?["primary"] as? Bool, false)

        let hashedEmailEntries = forwardedIdentityMap?["hashedEmail"] as? [[String: Any]]
        XCTAssertEqual(hashedEmailEntries?.first?["id"] as? String, "hashed-email-value")
        XCTAssertEqual(hashedEmailEntries?.first?["authenticatedState"] as? String, "authenticated")
        XCTAssertEqual(hashedEmailEntries?.first?["primary"] as? Bool, true)

        let crmEntries = forwardedIdentityMap?["CRMID"] as? [[String: Any]]
        XCTAssertEqual(crmEntries?.first?["id"] as? String, "crm-id-value")
    }

    func test_createChatPayload_withEcidOnlyIdentityMap_stillForwardsEcid() throws {
        // Regression: ECID-only identityMap (as before this change) still reaches the endpoint
        let identityMap: [String: Any] = ["ECID": [["id": "test-ecid-12345"]]]
        let configuration = makeConfiguration(identityMap: identityMap)
        let service = ConciergeChatService(configuration: configuration)

        let payload = try extractPayloadDictionary(from: service, query: "Hello")
        let forwardedIdentityMap = extractXdmIdentityMap(from: extractFirstEvent(from: payload)!)

        let ecidEntries = forwardedIdentityMap?["ECID"] as? [[String: Any]]
        XCTAssertEqual(ecidEntries?.first?["id"] as? String, "test-ecid-12345")
    }

    func test_createChatPayload_withNilIdentityMap_fallsBackToEcidOnlyMap() throws {
        // Given
        let configuration = makeConfiguration(ecid: "test-ecid-12345", identityMap: nil)
        let service = ConciergeChatService(configuration: configuration)

        let payload = try extractPayloadDictionary(from: service, query: "Hello")
        let forwardedIdentityMap = extractXdmIdentityMap(from: extractFirstEvent(from: payload)!)

        // Then
        let ecidEntries = forwardedIdentityMap?["ECID"] as? [[String: Any]]
        XCTAssertEqual(ecidEntries?.first?["id"] as? String, "test-ecid-12345")
    }

    func test_identityMapPayload_withNilIdentityMapAndNilEcid_isEmpty() {
        // createChatPayload's readiness gate would throw before reaching this branch;
        // test the property directly since both call sites route through it.
        let configuration = ConciergeConfiguration(ecid: nil, identityMap: nil, surfaces: ["web://test.adobe.com/surface"])

        XCTAssertEqual(configuration.identityMapPayload.isEmpty, true)
    }

    // identityMap JSON-Safety Tests

    func test_identityMapPayload_withUnserializableIdentityMap_fallsBackToEcidOnlyMap() {
        // Given: identityMap contains a value JSONSerialization can't encode (NaN)
        let configuration = ConciergeConfiguration(ecid: "test-ecid-12345", identityMap: ["ECID": Double.nan], surfaces: ["web://test.adobe.com/surface"])

        let identityMapPayload = configuration.identityMapPayload

        let ecidEntries = identityMapPayload["ECID"] as? [[String: Any]]
        XCTAssertEqual(ecidEntries?.first?["id"] as? String, "test-ecid-12345")
    }

    func test_identityMapPayload_withUnserializableIdentityMapAndNilEcid_isEmpty() {
        // Given
        let configuration = ConciergeConfiguration(ecid: nil, identityMap: ["ECID": Double.nan], surfaces: ["web://test.adobe.com/surface"])

        XCTAssertEqual(configuration.identityMapPayload.isEmpty, true)
    }

    func test_createChatPayload_withUnserializableIdentityMap_stillSendsQueryAndEcid() throws {
        // Given
        let configuration = makeConfiguration(ecid: "test-ecid-12345", identityMap: ["ECID": Double.nan])
        let service = ConciergeChatService(configuration: configuration)

        // When
        let payload = try extractPayloadDictionary(from: service, query: "Hello")
        let event = extractFirstEvent(from: payload)
        let forwardedIdentityMap = extractXdmIdentityMap(from: event!)

        // Then
        XCTAssertNotNil(event?["query"], "the user's message must still be sent")
        let ecidEntries = forwardedIdentityMap?["ECID"] as? [[String: Any]]
        XCTAssertEqual(ecidEntries?.first?["id"] as? String, "test-ecid-12345")
    }

    // MARK: - Error Cases
    
    func test_createChatPayload_withNilEcid_throwsInvalidEcidError() {
        // Given
        let configuration = ConciergeConfiguration(
            consentCollectValue: "y",
            ecid: nil,
            surfaces: ["web://test.adobe.com/surface"]
        )
        let service = ConciergeChatService(configuration: configuration)
        
        // When / Then
        XCTAssertThrowsError(try service.createChatPayload(query: "Hello")) { error in
            guard let conciergeError = error as? ConciergeError else {
                XCTFail("Expected ConciergeError")
                return
            }
            if case .invalidEcid = conciergeError {
                // Success
            } else {
                XCTFail("Expected invalidEcid error, got \(conciergeError)")
            }
        }
    }
    
    func test_createChatPayload_withEmptySurfaces_throwsInvalidSurfacesError() {
        // Given
        let configuration = ConciergeConfiguration(
            consentCollectValue: "y",
            ecid: "test-ecid",
            surfaces: []
        )
        let service = ConciergeChatService(configuration: configuration)
        
        // When / Then
        XCTAssertThrowsError(try service.createChatPayload(query: "Hello")) { error in
            guard let conciergeError = error as? ConciergeError else {
                XCTFail("Expected ConciergeError")
                return
            }
            if case .invalidSurfaces = conciergeError {
                // Success
            } else {
                XCTFail("Expected invalidSurfaces error, got \(conciergeError)")
            }
        }
    }
    
    // MARK: - Feedback Payload Consent Tests
    
    private func extractFeedbackPayloadDictionary(from service: ConciergeChatService, data: [String: Any]) throws -> [String: Any] {
        let payloadData = try service.createFeedbackPayload(data: data)
        guard let payload = try JSONSerialization.jsonObject(with: payloadData) as? [String: Any] else {
            throw NSError(domain: "TestError", code: 0, userInfo: [NSLocalizedDescriptionKey: "Failed to parse feedback payload as dictionary"])
        }
        return payload
    }
    
    private func extractFeedbackConsentState(from payload: [String: Any]) -> String? {
        guard let event = extractFirstEvent(from: payload),
              let meta = event["meta"] as? [String: Any],
              let consent = meta["consent"] as? [String: Any],
              let state = consent["state"] as? String else {
            return nil
        }
        return state
    }
    
    func test_createFeedbackPayload_withConsentY_includesMetaConsentStateIn() throws {
        // Given
        let configuration = makeConfiguration(consentCollectValue: "y")
        let service = ConciergeChatService(configuration: configuration)
        let feedbackData: [String: Any] = ["eventType": "conversation.feedback"]
        
        // When
        let payload = try extractFeedbackPayloadDictionary(from: service, data: feedbackData)
        let consentState = extractFeedbackConsentState(from: payload)
        
        // Then
        XCTAssertEqual(consentState, "in")
    }
    
    func test_createFeedbackPayload_withConsentN_includesMetaConsentStateOut() throws {
        // Given
        let configuration = makeConfiguration(consentCollectValue: "n")
        let service = ConciergeChatService(configuration: configuration)
        let feedbackData: [String: Any] = ["eventType": "conversation.feedback"]
        
        // When
        let payload = try extractFeedbackPayloadDictionary(from: service, data: feedbackData)
        let consentState = extractFeedbackConsentState(from: payload)
        
        // Then
        XCTAssertEqual(consentState, "out")
    }
    
    func test_createFeedbackPayload_withConsentU_includesMetaConsentStateUnknown() throws {
        // Given
        let configuration = makeConfiguration(consentCollectValue: "u")
        let service = ConciergeChatService(configuration: configuration)
        let feedbackData: [String: Any] = ["eventType": "conversation.feedback"]
        
        // When
        let payload = try extractFeedbackPayloadDictionary(from: service, data: feedbackData)
        let consentState = extractFeedbackConsentState(from: payload)
        
        // Then
        XCTAssertEqual(consentState, "unknown")
    }
    
    func test_createFeedbackPayload_withNilConsent_includesMetaConsentStateUnknown() throws {
        // Given
        let configuration = makeConfiguration(consentCollectValue: nil)
        let service = ConciergeChatService(configuration: configuration)
        let feedbackData: [String: Any] = ["eventType": "conversation.feedback"]
        
        // When
        let payload = try extractFeedbackPayloadDictionary(from: service, data: feedbackData)
        let consentState = extractFeedbackConsentState(from: payload)
        
        // Then
        XCTAssertEqual(consentState, "unknown")
    }
    
    func test_createFeedbackPayload_preservesOriginalData() throws {
        // Given
        let configuration = makeConfiguration(consentCollectValue: "y")
        let service = ConciergeChatService(configuration: configuration)
        let feedbackData: [String: Any] = [
            "eventType": "conversation.feedback",
            "feedback": ["rating": "positive"]
        ]
        
        // When
        let payload = try extractFeedbackPayloadDictionary(from: service, data: feedbackData)
        
        // Then
        let event = try XCTUnwrap(extractFirstEvent(from: payload))
        XCTAssertEqual(event["eventType"] as? String, "conversation.feedback")
        XCTAssertNotNil(event["feedback"])
        XCTAssertNotNil(event["meta"], "Feedback event should contain 'meta' object")
    }
    
    func test_createFeedbackPayload_containsMetaConsentStructure() throws {
        // Given
        let configuration = makeConfiguration(consentCollectValue: "y")
        let service = ConciergeChatService(configuration: configuration)
        let feedbackData: [String: Any] = ["eventType": "conversation.feedback"]
        
        // When
        let payload = try extractFeedbackPayloadDictionary(from: service, data: feedbackData)
        let event = try XCTUnwrap(extractFirstEvent(from: payload))
        let meta = event["meta"] as? [String: Any]
        let consent = meta?["consent"] as? [String: Any]
        
        // Then
        XCTAssertNotNil(meta, "Payload should contain 'meta' object")
        XCTAssertNotNil(consent, "Meta should contain 'consent' object")
        XCTAssertNotNil(consent?["state"], "Consent should contain 'state' key")
    }

    func test_createFeedbackPayload_wrapsCompleteXdmInSingleEvent() throws {
        let service = ConciergeChatService(configuration: makeConfiguration(consentCollectValue: "y"))
        let xdm: [String: Any] = [
            "eventType": "conversation.feedback",
            "identityMap": [
                "ECID": [["id": "ecid-123"]],
                "CRMID": [["id": "customer-123", "authenticatedState": "authenticated"]]
            ],
            "conversation": [
                "conversationID": "conversation-1",
                "turnID": "turn-1",
                "feedback": [
                    "source": "end-user",
                    "raw": [["text": "Helpful \"answer\"\nThanks!", "purpose": "user input"]],
                    "rating": ["score": 1, "classification": "Thumbs Up", "reasons": ["Helpful"]]
                ]
            ]
        ]

        let payload = try extractFeedbackPayloadDictionary(from: service, data: ["xdm": xdm])
        let events = try XCTUnwrap(payload["events"] as? [[String: Any]])
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(Set(payload.keys), Set(["events"]))
        let event = try XCTUnwrap(events.first)
        let serializedXdm = try XCTUnwrap(event["xdm"] as? [String: Any])
        var originalXdm = serializedXdm
        XCTAssertNotNil(originalXdm.removeValue(forKey: "timestamp"))
        XCTAssertNotNil(originalXdm.removeValue(forKey: "placeContext"))
        XCTAssertEqual(originalXdm as NSDictionary, xdm as NSDictionary)
        XCTAssertEqual(extractFeedbackConsentState(from: payload), "in")
    }

    func test_createFeedbackPayload_negativeWithEmptyNotesAndReasons_preservesInput() throws {
        let service = ConciergeChatService(configuration: makeConfiguration())
        let xdm: [String: Any] = [
            "eventType": "conversation.feedback",
            "identityMap": ["ECID": [["id": "ecid-123"]]],
            "conversation": [
                "conversationID": "conversation-1",
                "turnID": "turn-1",
                "feedback": [
                    "source": "end-user",
                    "raw": [["text": "", "purpose": "user input"]],
                    "rating": ["score": 0, "classification": "Thumbs Down", "reasons": [String]()]
                ]
            ]
        ]
        let input: [String: Any] = ["xdm": xdm]

        for token in [nil, "", " \n\t"] as [String?] {
            let data = try service.createFeedbackPayload(data: input, token: token)
            let payload = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
            let events = try XCTUnwrap(payload["events"] as? [[String: Any]])
            XCTAssertEqual(events.count, 1)
            let event = try XCTUnwrap(events.first)
            let actualXdm = try XCTUnwrap(event["xdm"] as? [String: Any])
            var originalXdm = actualXdm
            XCTAssertNotNil(originalXdm.removeValue(forKey: "timestamp"))
            XCTAssertNotNil(originalXdm.removeValue(forKey: "placeContext"))
            XCTAssertEqual(originalXdm as NSDictionary, xdm as NSDictionary)
            XCTAssertNil(try XCTUnwrap(feedbackConversation(from: payload))["data"])
            XCTAssertEqual(extractFeedbackConsentState(from: payload), "unknown")
        }
    }

    func test_createFeedbackPayload_invalidConsent_usesUnknownInsideEvent() throws {
        let service = ConciergeChatService(configuration: makeConfiguration(consentCollectValue: "invalid"))
        let payload = try extractFeedbackPayloadDictionary(
            from: service,
            data: ["xdm": ["conversation": ["turnID": "turn-1"]]]
        )
        XCTAssertEqual(extractFeedbackConsentState(from: payload), "unknown")
        XCTAssertNil(payload["meta"])
        XCTAssertNil(payload["xdm"])
    }

    // MARK: - URL Construction Tests

    func test_createUrl_withRegion_insertsRegionSegment() throws {
        // Given
        let configuration = makeConfigurationForUrl(region: "va7")
        let service = ConciergeChatService(configuration: configuration)

        // When
        let url = try service.createUrl()

        // Then
        XCTAssertEqual(url.path, "/brand-concierge/va7/conversations")
    }

    func test_createUrl_withNilRegion_omitsRegionSegment() throws {
        // Given
        let configuration = makeConfigurationForUrl(region: nil)
        let service = ConciergeChatService(configuration: configuration)

        // When
        let url = try service.createUrl()

        // Then
        XCTAssertEqual(url.path, "/brand-concierge/conversations")
    }

    func test_createUrl_withEmptyRegion_omitsRegionSegment() throws {
        // Given
        let configuration = makeConfigurationForUrl(region: "")
        let service = ConciergeChatService(configuration: configuration)

        // When
        let url = try service.createUrl()

        // Then
        XCTAssertEqual(url.path, "/brand-concierge/conversations")
    }

    func test_createUrl_includesHostAndConfigIdQueryItem() throws {
        // Given
        let configuration = makeConfigurationForUrl(datastream: "ds-123", server: "edge.adobedc.net")
        let service = ConciergeChatService(configuration: configuration)

        // When
        let url = try service.createUrl()

        // Then
        XCTAssertEqual(url.host, "edge.adobedc.net")
        XCTAssertEqual(url.scheme, "https")
        let queryItems = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
        XCTAssertEqual(queryItems?.first(where: { $0.name == "configId" })?.value, "ds-123")
    }

    func test_createUrl_usesResolvedSessionIDForTheTurn() throws {
        let service = ConciergeChatService(configuration: makeConfigurationForUrl())

        let url = try service.createUrl(sessionID: "resolved-session-id")

        let queryItems = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
        XCTAssertEqual(queryItems?.first(where: { $0.name == "sessionId" })?.value, "resolved-session-id")
    }

    func test_createUrl_withNilServer_throwsInvalidEndpointError() {
        // Given
        let configuration = makeConfigurationForUrl(server: nil)
        let service = ConciergeChatService(configuration: configuration)

        // When / Then
        XCTAssertThrowsError(try service.createUrl()) { error in
            guard let conciergeError = error as? ConciergeError else {
                XCTFail("Expected ConciergeError")
                return
            }
            if case .invalidEndpoint = conciergeError {
                // Success
            } else {
                XCTFail("Expected invalidEndpoint error, got \(conciergeError)")
            }
        }
    }

    func test_createUrl_withNilDatastream_throwsInvalidDatastreamError() {
        // Given
        let configuration = makeConfigurationForUrl(datastream: nil)
        let service = ConciergeChatService(configuration: configuration)

        // When / Then
        XCTAssertThrowsError(try service.createUrl()) { error in
            guard let conciergeError = error as? ConciergeError else {
                XCTFail("Expected ConciergeError")
                return
            }
            if case .invalidDatastream = conciergeError {
                // Success
            } else {
                XCTFail("Expected invalidDatastream error, got \(conciergeError)")
            }
        }
    }

    // MARK: - Voice Bootstrap Payload

    private func extractVoiceBootstrapDictionary(from service: ConciergeChatService) throws -> [String: Any] {
        let payloadData = try service.createVoiceBootstrapPayload()
        guard let payload = try JSONSerialization.jsonObject(with: payloadData) as? [String: Any] else {
            throw NSError(domain: "TestError", code: 0, userInfo: [NSLocalizedDescriptionKey: "Failed to parse voice bootstrap payload as dictionary"])
        }
        return payload
    }

    private func voiceBootstrapConversation(from payload: [String: Any]) -> [String: Any]? {
        guard let event = extractFirstEvent(from: payload),
              let query = event["query"] as? [String: Any] else {
            return nil
        }
        return query["conversation"] as? [String: Any]
    }

    func test_createVoiceBootstrapPayload_carriesVoiceStartMarker() throws {
        // Given
        let service = ConciergeChatService(configuration: makeConfiguration())

        // When
        let conversation = voiceBootstrapConversation(from: try extractVoiceBootstrapDictionary(from: service))

        // Then
        let voice = conversation?["voice"] as? [String: Any]
        XCTAssertEqual(voice?["action"] as? String, "start")
        XCTAssertEqual(voice?.count, 1, "the voice marker carries only its action")
        XCTAssertNil(conversation?["data"], "without a token, there is no data part")
    }

    func test_createVoiceBootstrapPayload_omitsXDMEventType() throws {
        // Given
        let service = ConciergeChatService(configuration: makeConfiguration())

        // When
        let payload = try extractVoiceBootstrapDictionary(from: service)
        let xdm = try XCTUnwrap(extractFirstEvent(from: payload)?["xdm"] as? [String: Any])

        // Then — the `voice` marker alone makes the request a bootstrap
        XCTAssertNil(xdm["eventType"])
        XCTAssertNotNil(xdm["identityMap"])
    }

    func test_createChatPayload_omitsVoiceMarker() throws {
        let service = ConciergeChatService(configuration: makeConfiguration())

        let payloadData = try service.createChatPayload(query: "hi")
        let payload = try XCTUnwrap(try JSONSerialization.jsonObject(with: payloadData) as? [String: Any])

        XCTAssertNil(voiceBootstrapConversation(from: payload)?["voice"], "the service rejects `voice` together with `message`")
    }

    func test_createVoiceBootstrapPayload_withToken_attachesAuthDataPartAlongsideVoiceMarker() throws {
        // Given
        let service = ConciergeChatService(configuration: makeConfiguration())

        // When
        let data = try service.createVoiceBootstrapPayload(token: "token-abc")
        let payload = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let conversation = voiceBootstrapConversation(from: payload)

        // Then — the same data part a chat turn sends
        XCTAssertEqual((conversation?["voice"] as? [String: Any])?["action"] as? String, "start")
        let auth = conversation?["data"] as? [String: Any]
        XCTAssertEqual(auth?["type"] as? String, "auth")
        XCTAssertEqual((auth?["payload"] as? [String: Any])?["token"] as? String, "token-abc")
    }

    func test_createVoiceBootstrapPayload_withBlankToken_omitsAuthDataPart() throws {
        // Given
        let service = ConciergeChatService(configuration: makeConfiguration())

        // When
        let data = try service.createVoiceBootstrapPayload(token: "  ")
        let payload = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])

        // Then
        XCTAssertNil(voiceBootstrapConversation(from: payload)?["data"])
    }

    func test_createVoiceBootstrapPayload_omitsMessage() throws {
        // Given
        let service = ConciergeChatService(configuration: makeConfiguration())

        // When
        let conversation = voiceBootstrapConversation(from: try extractVoiceBootstrapDictionary(from: service))

        // Then
        XCTAssertNil(conversation?["message"], "voice bootstrap must not send a message")
    }

    func test_createVoiceBootstrapPayload_includesSurfacesIdentityMapAndConsent() throws {
        // Given
        let identityMap: [String: Any] = [
            "ECID": [["id": "test-ecid-12345"]],
            "Email": [["id": "user@example.com"]]
        ]
        let service = ConciergeChatService(configuration: makeConfiguration(consentCollectValue: "y", identityMap: identityMap))

        // When
        let payload = try extractVoiceBootstrapDictionary(from: service)
        let event = try XCTUnwrap(extractFirstEvent(from: payload))
        let conversation = voiceBootstrapConversation(from: payload)

        // Then — same envelope as a chat turn
        XCTAssertEqual(conversation?["surfaces"] as? [String], ["web://test.adobe.com/surface"])
        let forwardedIdentityMap = (event["xdm"] as? [String: Any])?["identityMap"] as? [String: Any]
        XCTAssertNotNil(forwardedIdentityMap?["ECID"])
        XCTAssertNotNil(forwardedIdentityMap?["Email"], "the full identity map is forwarded, not just the ECID")
        XCTAssertEqual(extractConsentState(from: event), "in")
    }

    func test_createVoiceBootstrapPayload_withXDMFields_mergesHeldContextAlongsideIdentityMap() throws {
        let service = ConciergeChatService(configuration: makeConfiguration(ecid: "real-ecid"))
        let held: [String: Any] = [
            "loyalty": ["tier": "gold"],
            "identityMap": ["ECID": [["id": "attacker-ecid"]]],
            "eventType": "app.custom"
        ]

        let payloadData = try service.createVoiceBootstrapPayload(xdmFields: held)
        let payload = try XCTUnwrap(try JSONSerialization.jsonObject(with: payloadData) as? [String: Any])
        let xdm = try XCTUnwrap(extractFirstEvent(from: payload)?["xdm"] as? [String: Any])

        XCTAssertEqual((xdm["loyalty"] as? [String: Any])?["tier"] as? String, "gold")
        let ecidEntries = (xdm["identityMap"] as? [String: Any])?["ECID"] as? [[String: Any]]
        XCTAssertEqual(ecidEntries?.first?["id"] as? String, "real-ecid", "the SDK's identityMap wins")
        XCTAssertEqual(xdm["eventType"] as? String, "app.custom", "passed through as in a chat turn")
    }

    func test_createVoiceBootstrapPayload_withNilEcid_throwsInvalidEcidError() {
        // Given
        let configuration = ConciergeConfiguration(consentCollectValue: "y", ecid: nil, surfaces: ["web://test.adobe.com/surface"])
        let service = ConciergeChatService(configuration: configuration)

        // When / Then
        XCTAssertThrowsError(try service.createVoiceBootstrapPayload()) { error in
            guard case .invalidEcid = error as? ConciergeError else {
                XCTFail("Expected invalidEcid error, got \(error)")
                return
            }
        }
    }

    func test_createVoiceBootstrapPayload_withEmptySurfaces_throwsInvalidSurfacesError() {
        // Given
        let service = ConciergeChatService(configuration: makeConfiguration(surfaces: []))

        // When / Then
        XCTAssertThrowsError(try service.createVoiceBootstrapPayload()) { error in
            guard case .invalidSurfaces = error as? ConciergeError else {
                XCTFail("Expected invalidSurfaces error, got \(error)")
                return
            }
        }
    }

    // MARK: - Auth Token: Chat Payload

    private func chatConversation(from payload: [String: Any]) -> [String: Any]? {
        guard let event = extractFirstEvent(from: payload),
              let query = event["query"] as? [String: Any],
              let conversation = query["conversation"] as? [String: Any] else {
            return nil
        }
        return conversation
    }

    func test_createChatPayload_withToken_attachesAuthDataPartAlongsideMessage() throws {
        // Given
        let service = ConciergeChatService(configuration: makeConfiguration())

        // When
        let data = try service.createChatPayload(query: "hello", token: "token-abc")
        let payload = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        let conversation = chatConversation(from: payload)

        // Then
        XCTAssertNotNil(conversation?["message"], "message should still be present")
        let auth = conversation?["data"] as? [String: Any]
        XCTAssertEqual(auth?["type"] as? String, "auth")
        XCTAssertEqual((auth?["payload"] as? [String: Any])?["token"] as? String, "token-abc")
    }

    func test_createChatPayload_withNilToken_omitsAuthDataPart() throws {
        // Given
        let service = ConciergeChatService(configuration: makeConfiguration())

        // When
        let data = try service.createChatPayload(query: "hello", token: nil)
        let payload = try JSONSerialization.jsonObject(with: data) as! [String: Any]

        // Then
        XCTAssertNil(chatConversation(from: payload)?["data"], "No data part should be present without a token")
    }

    func test_createChatPayload_withEmptyToken_omitsAuthDataPart() throws {
        // Given
        let service = ConciergeChatService(configuration: makeConfiguration())

        // When
        let data = try service.createChatPayload(query: "hello", token: "")
        let payload = try JSONSerialization.jsonObject(with: data) as! [String: Any]

        // Then
        XCTAssertNil(chatConversation(from: payload)?["data"])
    }

    // MARK: - Auth Token: Feedback Payload

    private func feedbackConversation(from payload: [String: Any]) -> [String: Any]? {
        guard let event = extractFirstEvent(from: payload),
              let xdm = event["xdm"] as? [String: Any],
              let conversation = xdm["conversation"] as? [String: Any] else {
            return nil
        }
        return conversation
    }

    func test_createFeedbackPayload_withToken_attachesAuthDataPartInXdmConversation() throws {
        // Given
        let service = ConciergeChatService(configuration: makeConfiguration())
        let feedbackData: [String: Any] = [
            "eventType": "conversation.feedback",
            "xdm": [
                "conversation": [
                    "feedback": ["source": "end-user"],
                    "turnID": "turn-1"
                ]
            ]
        ]

        // When
        let data = try service.createFeedbackPayload(data: feedbackData, token: "token-abc")
        let payload = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        let conversation = feedbackConversation(from: payload)

        // Then
        XCTAssertNotNil(conversation?["turnID"], "turnID should still be present")
        let auth = conversation?["data"] as? [String: Any]
        XCTAssertEqual(auth?["type"] as? String, "auth")
        XCTAssertEqual((auth?["payload"] as? [String: Any])?["token"] as? String, "token-abc")
    }

    func test_createFeedbackPayload_withNilToken_omitsAuthDataPart() throws {
        // Given
        let service = ConciergeChatService(configuration: makeConfiguration())
        let feedbackData: [String: Any] = [
            "xdm": ["conversation": ["turnID": "turn-1"]]
        ]

        // When
        let data = try service.createFeedbackPayload(data: feedbackData, token: nil)
        let payload = try JSONSerialization.jsonObject(with: data) as! [String: Any]

        // Then
        let conversation = try XCTUnwrap(feedbackConversation(from: payload))
        XCTAssertEqual(conversation["turnID"] as? String, "turn-1")
        XCTAssertNil(conversation["data"])
    }

    // MARK: - Auth Token: Helpers

    func test_authDataPart_withToken_returnsAuthShape() {
        let part = ConciergeChatService.authDataPart(for: "token-abc")
        XCTAssertEqual(part?["type"] as? String, "auth")
        XCTAssertEqual((part?["payload"] as? [String: Any])?["token"] as? String, "token-abc")
    }

    func test_authDataPart_withNilEmptyOrBlank_returnsNil() {
        XCTAssertNil(ConciergeChatService.authDataPart(for: nil))
        XCTAssertNil(ConciergeChatService.authDataPart(for: ""))
        XCTAssertNil(ConciergeChatService.authDataPart(for: "   "))
        XCTAssertNil(ConciergeChatService.authDataPart(for: "\n\t "))
    }

    // MARK: - Auth Token: Resolver

    func test_resolver_withNoProvider_returnsNil() async {
        ConciergeAuthTokenResolver.shared.setProvider(nil)
        let token = await ConciergeAuthTokenResolver.shared.resolveToken()
        XCTAssertNil(token)
    }

    func test_resolver_returnsSynchronousProviderValue() async {
        ConciergeAuthTokenResolver.shared.setProvider { "token-abc" }
        let token = await ConciergeAuthTokenResolver.shared.resolveToken()
        XCTAssertEqual(token, "token-abc")
    }

    func test_resolver_awaitsAsynchronousProviderValue() async {
        ConciergeAuthTokenResolver.shared.setProvider {
            try? await Task.sleep(nanoseconds: 20_000_000) // 20ms — provider suspends
            return "async-token"
        }
        let token = await ConciergeAuthTokenResolver.shared.resolveToken()
        XCTAssertEqual(token, "async-token")
    }

    func test_resolver_providerSlowerThanTimeout_resolvesToNilAtTheBound() async {
        let resolver = ConciergeAuthTokenResolver()

        // Provider that takes far longer than the configured bound; resolveToken must not wait for it.
        resolver.setProvider({
            try? await Task.sleep(nanoseconds: 5_000_000_000) // 5s
            return "too-late"
        }, timeout: 0.1) // 100ms

        let start = Date()
        let token = await resolver.resolveToken()
        let elapsed = Date().timeIntervalSince(start)

        XCTAssertNil(token, "A provider slower than the timeout must yield no token")
        XCTAssertLessThan(elapsed, 1.0, "resolveToken must return at the timeout, not wait for the provider")
    }

    func test_resolver_customTimeout_allowsSlowerProvider() async {
        // A raised timeout lets a provider that's slower than the default-ish still deliver a token.
        let resolver = ConciergeAuthTokenResolver()
        resolver.setProvider({
            try? await Task.sleep(nanoseconds: 150_000_000) // 150ms
            return "slow-but-ok"
        }, timeout: 1.0)

        let token = await resolver.resolveToken()
        XCTAssertEqual(token, "slow-but-ok", "a provider within the configured timeout must yield its token")
    }

    func test_resolver_nonFiniteOrHugeTimeout_isClampedAndDoesNotCrash() async {
        // The seconds->nanoseconds UInt64 conversion must never trap on out-of-range input.
        for timeout in [TimeInterval.infinity, .greatestFiniteMagnitude, 1e300, .nan] {
            let resolver = ConciergeAuthTokenResolver()
            resolver.setProvider({ "tok" }, timeout: timeout)
            let token = await resolver.resolveToken()
            XCTAssertEqual(token, "tok", "a fast provider must still resolve regardless of the clamped timeout")
        }
    }

    func test_setAuthTokenProvider_infiniteTimeout_doesNotCrash() async {
        // Guards the public API entry point against the same trap.
        Concierge.setAuthTokenProvider(timeout: .infinity) { "athlete-token" }
        let token = await ConciergeAuthTokenResolver.shared.resolveToken()
        XCTAssertEqual(token, "athlete-token")
    }

    func test_resolver_withBlankToken_returnsNil() async {
        ConciergeAuthTokenResolver.shared.setProvider { "   " }
        let token = await ConciergeAuthTokenResolver.shared.resolveToken()
        XCTAssertNil(token)
    }

    func test_resolver_afterClear_returnsNil() async {
        ConciergeAuthTokenResolver.shared.setProvider { "token-abc" }
        ConciergeAuthTokenResolver.shared.setProvider(nil)
        let token = await ConciergeAuthTokenResolver.shared.resolveToken()
        XCTAssertNil(token)
    }

    func test_resolver_usesMostRecentProvider() async {
        ConciergeAuthTokenResolver.shared.setProvider { "first" }
        ConciergeAuthTokenResolver.shared.setProvider { "second" }
        let token = await ConciergeAuthTokenResolver.shared.resolveToken()
        XCTAssertEqual(token, "second")
    }

    func test_resolver_invokesProviderEveryCall_neverCaches() async {
        actor Counter { var n = 0; func next() -> Int { n += 1; return n } }
        let counter = Counter()
        ConciergeAuthTokenResolver.shared.setProvider { "token-\(await counter.next())" }

        let first = await ConciergeAuthTokenResolver.shared.resolveToken()
        let second = await ConciergeAuthTokenResolver.shared.resolveToken()

        XCTAssertEqual(first, "token-1")
        XCTAssertEqual(second, "token-2")
    }

    // MARK: - Auth Token: Public API

    func test_setAuthTokenProvider_registersWithResolver() async {
        Concierge.setAuthTokenProvider { "athlete-token" }
        let token = await ConciergeAuthTokenResolver.shared.resolveToken()
        XCTAssertEqual(token, "athlete-token")
    }

    func test_setAuthTokenProvider_nil_clearsProvider() async {
        Concierge.setAuthTokenProvider { "athlete-token" }
        Concierge.setAuthTokenProvider(nil)
        let token = await ConciergeAuthTokenResolver.shared.resolveToken()
        XCTAssertNil(token)
    }

    func test_setAuthTokenProvider_withCustomTimeout_registers() async {
        Concierge.setAuthTokenProvider(timeout: 8) { "athlete-token" }
        let token = await ConciergeAuthTokenResolver.shared.resolveToken()
        XCTAssertEqual(token, "athlete-token")
    }

    // MARK: - Auth Token: Request-path integration (stubbed network)

    func test_streamChat_withToken_omitsAuthorizationHeader() async {
        StubURLProtocol.reset()
        let service = makeStubbedService()

        service.streamChat("hello", token: "athlete-token-123", onChunk: { _ in }, onComplete: { _ in })
        await waitForCondition(timeout: 3.0) { StubURLProtocol.count >= 1 }

        guard let request = StubURLProtocol.last else {
            XCTFail("streamChat did not issue a request")
            return
        }
        // The token rides in the body (covered by the payload-builder tests) — never a header.
        let headers = request.allHTTPHeaderFields ?? [:]
        XCTAssertNil(headers.keys.first { $0.caseInsensitiveCompare("Authorization") == .orderedSame },
                     "The token must never be sent as an Authorization header")
        XCTAssertFalse(headers.values.contains { $0.contains("athlete-token-123") },
                       "The token must not appear in any header")
    }

    func test_sendFeedback_issuesRequestThroughService() async throws {
        StubURLProtocol.reset()
        let service = makeStubbedService()

        service.sendFeedback(data: ["xdm": ["conversation": ["feedback": ["source": "end-user"], "turnID": "t-1"]]], token: "athlete-token-123")
        await waitForCondition(timeout: 3.0) { StubURLProtocol.count >= 1 }
        try? await Task.sleep(nanoseconds: 300_000_000) // let the completion handler run

        guard let request = StubURLProtocol.last else {
            XCTFail("sendFeedback did not issue a request")
            return
        }
        let headers = request.allHTTPHeaderFields ?? [:]
        XCTAssertNil(headers.keys.first { $0.caseInsensitiveCompare("Authorization") == .orderedSame },
                     "Feedback must not send the token as an Authorization header")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")

        let json: Any
        if let body = request.httpBody {
            json = try JSONSerialization.jsonObject(with: body)
        } else {
            let stream = try XCTUnwrap(request.httpBodyStream)
            stream.open()
            defer { stream.close() }
            json = try JSONSerialization.jsonObject(with: stream)
        }
        let payload = try XCTUnwrap(json as? [String: Any])
        let events = try XCTUnwrap(payload["events"] as? [[String: Any]])
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(Set(payload.keys), Set(["events"]))
        let conversation = try XCTUnwrap(feedbackConversation(from: payload))
        XCTAssertEqual(conversation["turnID"] as? String, "t-1")
        XCTAssertEqual((conversation["feedback"] as? [String: Any])?["source"] as? String, "end-user")
        let auth = try XCTUnwrap(conversation["data"] as? [String: Any])
        XCTAssertEqual(auth["type"] as? String, "auth")
        XCTAssertEqual((auth["payload"] as? [String: Any])?["token"] as? String, "athlete-token-123")
        XCTAssertEqual(extractFeedbackConsentState(from: payload), "in")
    }

    func test_sendFeedback_httpStatus_logsSuccessAtDebugAndFailureAtWarning() async throws {
        let logging = FeedbackResponseLogging()
        let previousLogging = ServiceProvider.shared.loggingService
        let previousFilter = Log.logFilter
        ServiceProvider.shared.loggingService = logging
        Log.logFilter = .debug
        defer {
            ServiceProvider.shared.loggingService = previousLogging
            Log.logFilter = previousFilter
            StubURLProtocol.reset()
        }

        for status in [199, 200, 204, 299, 300, 400, 500] {
            StubURLProtocol.reset()
            StubURLProtocol.responseStatusCode = status
            let service = makeStubbedService()
            let success = (200..<300).contains(status)
            let message = "Feedback request \(success ? "completed" : "failed") with statusCode=\(status)"
            let expectedLevel: LogLevel = success ? .debug : .warning
            let before = logging.entries.count

            service.sendFeedback(data: ["xdm": ["conversation": ["turnID": "t-1"]]], token: "private-token")
            await waitForCondition(timeout: 3) { logging.entries.count > before }

            let entry = try XCTUnwrap(logging.entries.last)
            XCTAssertEqual(logging.entries.count, before + 1)
            XCTAssertEqual(entry.level, expectedLevel)
            XCTAssertEqual(entry.message, message)
            XCTAssertFalse(entry.message.contains("private-token"))
        }
    }

    func test_sendFeedback_networkError_isHandledWithoutCrashing() async {
        StubURLProtocol.reset()
        StubURLProtocol.shouldFail = true
        let service = makeStubbedService()

        service.sendFeedback(data: ["xdm": ["conversation": ["turnID": "t-1"]]], token: nil)
        await waitForCondition(timeout: 3.0) { StubURLProtocol.count >= 1 }
        try? await Task.sleep(nanoseconds: 300_000_000) // let the failing completion run

        XCTAssertGreaterThanOrEqual(StubURLProtocol.count, 1, "the request was issued; a network error is handled quietly")
    }

    @MainActor
    func test_identityReset_cancelsAllFeedbackRequests_withoutActiveChatTurn() async {
        StubURLProtocol.reset()
        StubURLProtocol.shouldHold = true
        let service = makeStubbedService()
        let controller = ChatController(configuration: nil, chatService: service, speechCapturer: nil, speaker: nil)
        let feedback: [String: Any] = ["xdm": ["conversation": ["turnID": "old-turn"]]]

        service.sendFeedback(data: feedback, token: nil)
        service.sendFeedback(data: feedback, token: nil)
        await waitForCondition(timeout: 3) { StubURLProtocol.count == 2 }
        XCTAssertEqual(StubURLProtocol.count, 2)
        XCTAssertFalse(controller.isProcessing)

        controller.endConversationForIdentityReset()
        await waitForCondition(timeout: 3) { StubURLProtocol.stoppedCount == 2 }
        XCTAssertEqual(StubURLProtocol.stoppedCount, 2, "Reset must cancel every feedback request even without a chat turn.")
        controller.endConversationForIdentityReset()
        XCTAssertEqual(StubURLProtocol.stoppedCount, 2)
    }

    @MainActor
    func test_identityReset_releasesTransportDelegate_withoutStartingRequest() async {
        weak var releasedService: ConciergeChatService?
        autoreleasepool {
            let service = makeStubbedService()
            releasedService = service
            let controller = ChatController(configuration: nil, chatService: service, speechCapturer: nil, speaker: nil)
            controller.endConversationForIdentityReset()
        }
        await waitForCondition(timeout: 3) { releasedService == nil }
        XCTAssertNil(releasedService, "Discarded prepared services must not be retained by an idle URLSession.")
    }

    @MainActor
    func test_identityReset_rejectsFeedbackOnEndedService_butNewServiceCanSend() async {
        StubURLProtocol.reset()
        let service = makeStubbedService()
        let controller = ChatController(configuration: nil, chatService: service, speechCapturer: nil, speaker: nil)
        controller.endConversationForIdentityReset()

        service.sendFeedback(data: ["xdm": ["conversation": ["turnID": "old-turn"]]], token: nil)
        let freshService = makeStubbedService()
        freshService.sendFeedback(data: ["xdm": ["conversation": ["turnID": "new-turn"]]], token: nil)
        await waitForCondition(timeout: 3) { StubURLProtocol.count >= 1 }
        try? await Task.sleep(nanoseconds: 300_000_000)

        XCTAssertEqual(StubURLProtocol.count, 1, "Only the replacement conversation may submit feedback.")
    }

    func test_streamChat_withUnbuildableURL_completesWithError() async {
        // makeConfiguration() has no server, so createUrl() throws — exercising streamChat's catch.
        let service = ConciergeChatService(configuration: makeConfiguration())
        let received = LockedBox<ConciergeError?>(nil)

        service.streamChat("hi", token: nil, onChunk: { _ in }, onComplete: { received.value = $0 })
        await waitForCondition(timeout: 3.0) { received.value != nil }

        XCTAssertNotNil(received.value, "streamChat should surface a ConciergeError when the URL can't be built")
    }

    func test_sendFeedback_withUnbuildableURL_doesNotIssueRequest() async {
        StubURLProtocol.reset()
        let sessionConfig = URLSessionConfiguration.ephemeral
        sessionConfig.protocolClasses = [StubURLProtocol.self]
        // No server -> createUrl() throws before any request is sent.
        let service = ConciergeChatService(configuration: makeConfiguration(), urlSessionConfiguration: sessionConfig)

        service.sendFeedback(data: ["xdm": ["conversation": ["turnID": "t-1"]]], token: nil)
        try? await Task.sleep(nanoseconds: 300_000_000)

        XCTAssertEqual(StubURLProtocol.count, 0, "no request should be issued when the URL can't be built")
    }

    func test_createFeedbackPayload_withTokenButNoConversationNode_omitsToken() throws {
        let service = ConciergeChatService(configuration: makeConfiguration())
        // xdm present but no `conversation` node -> the token can't attach; the branch warns and omits.
        let data: [String: Any] = ["xdm": ["identityMap": ["ECID": [["id": "e"]]]]]

        let payloadData = try service.createFeedbackPayload(data: data, token: "athlete-token-123")
        let payload = try JSONSerialization.jsonObject(with: payloadData) as! [String: Any]

        let event = try XCTUnwrap(extractFirstEvent(from: payload))
        let xdm = try XCTUnwrap(event["xdm"] as? [String: Any])
        XCTAssertNotNil(xdm["identityMap"])
        XCTAssertNil(xdm["conversation"], "no conversation node was present")
        let json = String(data: payloadData, encoding: .utf8) ?? ""
        XCTAssertFalse(json.contains("athlete-token-123"), "token omitted when there is no conversation node to attach to")
    }

    // MARK: - Voice Bootstrap: Request-path integration (stubbed network)

    /// Frames a `ConversationResponse` JSON inside the SSE `data:` handle wrapper the service decodes.
    private func sseHandle(responseJSON: String) -> Data {
        let handle = #"{"handle":[{"payload":[{"response":\#(responseJSON)}]}]}"#
        return "data: \(handle)\n".data(using: .utf8)!
    }

    func test_bootstrapVoiceSession_postsToRegionalConversationsEndpointAsEventStream() async throws {
        StubURLProtocol.reset()
        let service = makeStubbedService(region: "va7")

        service.bootstrapVoiceSession(token: nil, onBootstrap: { _ in }, onComplete: { _ in })
        await waitForCondition { StubURLProtocol.count >= 1 }

        let request = try XCTUnwrap(StubURLProtocol.last)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/brand-concierge/va7/conversations", "voice uses the same regional route as text")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "text/event-stream")
    }

    func test_bootstrapVoiceSession_sendsTheGivenSessionID() async throws {
        StubURLProtocol.reset()
        let service = makeStubbedService()

        service.bootstrapVoiceSession(token: nil, sessionID: "resolved-session-id", onBootstrap: { _ in }, onComplete: { _ in })
        await waitForCondition { StubURLProtocol.count >= 1 }

        let url = try XCTUnwrap(StubURLProtocol.last?.url)
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(items.first { $0.name == "sessionId" }?.value, "resolved-session-id")
    }

    func test_bootstrapVoiceSession_sendsTheTokenInTheBodyAndNotInAHeader() async throws {
        StubURLProtocol.reset()
        let service = makeStubbedService()

        service.bootstrapVoiceSession(token: "athlete-token-123", onBootstrap: { _ in }, onComplete: { _ in })
        await waitForCondition { StubURLProtocol.count >= 1 }

        let request = try XCTUnwrap(StubURLProtocol.last)
        let headers = request.allHTTPHeaderFields ?? [:]
        XCTAssertFalse(headers.values.contains { $0.contains("athlete-token-123") }, "The token must not appear in any header")
        let body: Any
        if let data = request.httpBody {
            body = try JSONSerialization.jsonObject(with: data)
        } else {
            let stream = try XCTUnwrap(request.httpBodyStream)
            stream.open()
            defer { stream.close() }
            body = try JSONSerialization.jsonObject(with: stream)
        }
        let conversation = voiceBootstrapConversation(from: try XCTUnwrap(body as? [String: Any]))
        XCTAssertEqual((conversation?["voice"] as? [String: Any])?["action"] as? String, "start")
        let auth = conversation?["data"] as? [String: Any]
        XCTAssertEqual((auth?["payload"] as? [String: Any])?["token"] as? String, "athlete-token-123")
    }

    func test_bootstrapVoiceSession_deliversCredentials_whenSessionPayloadArrives() async {
        StubURLProtocol.reset()
        StubURLProtocol.responseBody = sseHandle(responseJSON: #"""
        {"message":"","voice":{"type":"livekit_session","livekitUrl":"wss://rtc.example.com","token":"session-abc"}}
        """#)
        let service = makeStubbedService()

        let received = LockedBox<VoiceSessionBootstrap?>(nil)
        let completion = LockedBox<ConciergeError??>(nil)
        service.bootstrapVoiceSession(token: nil, onBootstrap: { received.value = $0 }, onComplete: { completion.value = .some($0) })
        await waitForCondition { completion.value != nil }

        XCTAssertEqual(received.value, VoiceSessionBootstrap(url: "wss://rtc.example.com", token: "session-abc"))
        XCTAssertNil(completion.value ?? nil, "a clean close completes without an error")
    }

    func test_bootstrapVoiceSession_firesOnce_whenSessionPayloadRepeats() async {
        StubURLProtocol.reset()
        var body = sseHandle(responseJSON: #"{"message":"","voice":{"type":"livekit_session","livekitUrl":"wss://a","token":"t1"}}"#)
        body.append(sseHandle(responseJSON: #"{"message":"","voice":{"type":"livekit_session","livekitUrl":"wss://b","token":"t2"}}"#))
        StubURLProtocol.responseBody = body
        let service = makeStubbedService()

        let received = LockedBox<[VoiceSessionBootstrap]>([])
        let completed = LockedBox<Bool>(false)
        service.bootstrapVoiceSession(token: nil, onBootstrap: { received.value.append($0) }, onComplete: { _ in completed.value = true })
        await waitForCondition { completed.value }

        XCTAssertEqual(received.value, [VoiceSessionBootstrap(url: "wss://a", token: "t1")])
    }

    func test_bootstrapVoiceSession_ignoresIncompleteOrOtherVoicePayloads() async {
        StubURLProtocol.reset()
        var body = sseHandle(responseJSON: #"{"message":"","voice":{"type":"done"}}"#)
        body.append(sseHandle(responseJSON: #"{"message":"","voice":{"type":"livekit_session","livekitUrl":"wss://a"}}"#))
        StubURLProtocol.responseBody = body
        let service = makeStubbedService()

        let bootstrapped = LockedBox<Bool>(false)
        let completed = LockedBox<Bool>(false)
        service.bootstrapVoiceSession(token: nil, onBootstrap: { _ in bootstrapped.value = true }, onComplete: { _ in completed.value = true })
        await waitForCondition { completed.value }

        XCTAssertFalse(bootstrapped.value, "a non-session type or a session without a token must not bootstrap")
    }

    func test_bootstrapVoiceSession_completesWithoutBootstrap_whenNoVoicePayload() async {
        StubURLProtocol.reset()
        StubURLProtocol.responseBody = sseHandle(responseJSON: #"{"message":"hello"}"#)
        let service = makeStubbedService()

        let bootstrapped = LockedBox<Bool>(false)
        let completion = LockedBox<ConciergeError??>(nil)
        service.bootstrapVoiceSession(token: nil, onBootstrap: { _ in bootstrapped.value = true }, onComplete: { completion.value = .some($0) })
        await waitForCondition { completion.value != nil }

        XCTAssertFalse(bootstrapped.value)
        XCTAssertNotNil(completion.value, "the stream closing must still complete")
        XCTAssertNil(completion.value ?? nil)
    }

    func test_bootstrapVoiceSession_handoffErrorChunk_completesWithoutBootstrap() async {
        // A session pinned to an external target (human hand-off, 3rd-party agent) gets an error
        // chunk instead of credentials; callers treat the credential-less close as a failed bootstrap.
        StubURLProtocol.reset()
        let handle = #"{"handle":[{"type":"brand-concierge:conversation","payload":[{"response":{"message":"Something went wrong.","sources":[]},"state":"error","metadata":{"errorCode":"VOICE_NOT_SUPPORTED_DURING_HANDOFF"}}]}]}"#
        StubURLProtocol.responseBody = "event: error\ndata: \(handle)\n\n".data(using: .utf8)!
        let service = makeStubbedService()

        let bootstrapped = LockedBox<Bool>(false)
        let completion = LockedBox<ConciergeError??>(nil)
        service.bootstrapVoiceSession(token: nil, onBootstrap: { _ in bootstrapped.value = true }, onComplete: { completion.value = .some($0) })
        await waitForCondition { completion.value != nil }

        XCTAssertFalse(bootstrapped.value)
        XCTAssertNotNil(completion.value, "the stream closing must still complete")
    }

    func test_bootstrapVoiceSession_networkError_completesWithError() async {
        StubURLProtocol.reset()
        StubURLProtocol.shouldFail = true
        let service = makeStubbedService()

        let error = LockedBox<ConciergeError?>(nil)
        service.bootstrapVoiceSession(token: nil, onBootstrap: { _ in }, onComplete: { error.value = $0 })
        await waitForCondition { error.value != nil }

        XCTAssertNotNil(error.value, "a network failure must surface a ConciergeError, matching streamChat")
    }

    func test_bootstrapVoiceSession_withUnbuildableURL_completesWithErrorAndSendsNothing() async {
        StubURLProtocol.reset()
        let sessionConfig = URLSessionConfiguration.ephemeral
        sessionConfig.protocolClasses = [StubURLProtocol.self]
        // makeConfiguration() has no server, so createUrl() throws.
        let service = ConciergeChatService(configuration: makeConfiguration(), urlSessionConfiguration: sessionConfig)

        let error = LockedBox<ConciergeError?>(nil)
        service.bootstrapVoiceSession(token: nil, onBootstrap: { _ in }, onComplete: { error.value = $0 })
        await waitForCondition { error.value != nil }

        XCTAssertNotNil(error.value, "bootstrap should surface a ConciergeError when the URL can't be built")
        XCTAssertEqual(StubURLProtocol.count, 0)
    }

    // MARK: - Request-time XDM

    func test_streamChat_timeContext_usesOneInstantAndNumericOffsets() async throws {
        try await assertOutboundTimeContext(isFeedback: false)
    }

    func test_sendFeedback_timeContext_usesOneInstantAndNumericOffsets() async throws {
        try await assertOutboundTimeContext(isFeedback: true)
    }

    private func assertOutboundTimeContext(isFeedback: Bool) async throws {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let timestamp = "2026-11-24T16:08:58.985Z"
        let date = try XCTUnwrap(formatter.date(from: timestamp))
        let cases: [(minutes: Int, localTime: String)] = [
            (0, "2026-11-24T16:08:58.985+00:00"),
            (330, "2026-11-24T21:38:58.985+05:30"),
            (-480, "2026-11-24T08:08:58.985-08:00"),
            (345, "2026-11-24T21:53:58.985+05:45"),
            (-210, "2026-11-24T12:38:58.985-03:30"),
            (840, "2026-11-25T06:08:58.985+14:00")
        ]

        for testCase in cases {
            let calls = LockedBox(0)
            let timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: testCase.minutes * 60))
            let service = makeStubbedService(dateProvider: {
                let count = calls.value
                calls.value = count + 1
                return date.addingTimeInterval(Double(count))
            }, timeZoneProvider: { timeZone })
            XCTAssertEqual(calls.value, 0, "Capture the instant at request construction, not service initialization.")

            let xdm = try await captureOutboundXDM(service: service, isFeedback: isFeedback)
            let placeContext = try XCTUnwrap(xdm["placeContext"] as? [String: Any])
            XCTAssertEqual(calls.value, 1, "All time fields must use a single captured instant.")
            XCTAssertEqual(xdm["timestamp"] as? String, timestamp)
            XCTAssertEqual(placeContext["localTime"] as? String, testCase.localTime)
            XCTAssertEqual(formatter.date(from: try XCTUnwrap(xdm["timestamp"] as? String)),
                           formatter.date(from: try XCTUnwrap(placeContext["localTime"] as? String)))
            let offset = try XCTUnwrap(placeContext["localTimezoneOffset"] as? NSNumber)
            XCTAssertNotEqual(CFGetTypeID(offset), CFBooleanGetTypeID(), "The offset must be a JSON number, not a boolean.")
            XCTAssertEqual(offset.doubleValue, Double(-testCase.minutes))
        }
    }

    func test_outboundTimeContext_preservesCallerPlaceContextAndOverridesTimeFields() async throws {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let date = try XCTUnwrap(formatter.date(from: "2026-11-24T16:08:58.985Z"))
        let timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 330 * 60))
        let callerContexts: [[String: Any]] = [
            ["countryCode": "US"],
            ["countryCode": "US", "localTime": "caller-local-time"],
            ["localTimezoneOffset": 90],
            ["localTime": NSNull(), "localTimezoneOffset": NSNull()]
        ]
        for isFeedback in [false, true] {
            for callerContext in callerContexts {
                let service = makeStubbedService(dateProvider: { date }, timeZoneProvider: { timeZone })
                let fields: [String: Any] = [
                    "timestamp": "caller-timestamp",
                    "placeContext": callerContext,
                    "identityMap": ["ECID": [["id": isFeedback ? "ecid-123" : "cannot-override"]]],
                    "commerce": ["order": ["purchaseID": "purchase-1"]]
                ]

                let xdm = try await captureOutboundXDM(service: service, isFeedback: isFeedback, fields: fields)
                let placeContext = try XCTUnwrap(xdm["placeContext"] as? [String: Any])
                XCTAssertEqual(xdm["timestamp"] as? String, formatter.string(from: date))
                var expectedContext: [String: Any] = [
                    "localTime": "2026-11-24T21:38:58.985+05:30",
                    "localTimezoneOffset": -330
                ]
                expectedContext.merge(callerContext) { _, caller in caller }
                expectedContext["localTime"] = "2026-11-24T21:38:58.985+05:30"
                expectedContext["localTimezoneOffset"] = -330
                XCTAssertEqual(placeContext as NSDictionary, expectedContext as NSDictionary)
                XCTAssertEqual(xdm["commerce"] as? NSDictionary, fields["commerce"] as? NSDictionary)
                let identityMap = try XCTUnwrap(xdm["identityMap"] as? [String: Any])
                XCTAssertEqual((identityMap["ECID"] as? [[String: Any]])?.first?["id"] as? String, "ecid-123")
            }
        }
    }

    func test_requestTimeFieldsOverrideHeldTimestampAndRefreshOnEachTurn() async throws {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let dates = try ["2026-01-15T16:08:58.985Z", "2026-07-15T16:08:58.985Z"].map {
            try XCTUnwrap(formatter.date(from: $0))
        }
        let timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        var capturedDate = dates[0]
        let fields: [String: Any] = [
            "timestamp": "2020-01-01T00:00:00.000Z",
            "placeContext": [
                "localTime": "stale-local-time",
                "localTimezoneOffset": 330,
                "geo": ["city": "Boston"]
            ]
        ]

        for (index, date) in dates.enumerated() {
            capturedDate = date
            let service = makeStubbedService(dateProvider: { capturedDate }, timeZoneProvider: { timeZone })
            let xdm = try await awaitPayloadXDM(service: service, fields: fields)
            let placeContext = try XCTUnwrap(xdm["placeContext"] as? [String: Any])
            XCTAssertEqual(xdm["timestamp"] as? String, formatter.string(from: date))
            XCTAssertEqual(placeContext["localTimezoneOffset"] as? Int, index == 0 ? 480 : 420)
            XCTAssertEqual(placeContext["localTime"] as? String, index == 0
                           ? "2026-01-15T08:08:58.985-08:00" : "2026-07-15T09:08:58.985-07:00")
            XCTAssertEqual((placeContext["geo"] as? [String: Any])?["city"] as? String, "Boston")
        }
    }

    private func awaitPayloadXDM(service: ConciergeChatService, fields: [String: Any]) async throws -> [String: Any] {
        try await captureOutboundXDM(service: service, isFeedback: false, fields: fields)
    }

    func test_outboundTimeContext_truncatesToMillisecondsBeforeDSTBoundary() async throws {
        let formatter = ISO8601DateFormatter()
        let boundary = try XCTUnwrap(formatter.date(from: "2026-03-08T10:00:00Z"))
        let timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        let cases: [(offset: TimeInterval, timestamp: String, localTime: String, localTimezoneOffset: Int)] = [
            (-0.0001, "2026-03-08T09:59:59.999Z", "2026-03-08T01:59:59.999-08:00", 480),
            (0, "2026-03-08T10:00:00.000Z", "2026-03-08T03:00:00.000-07:00", 420)
        ]

        for isFeedback in [false, true] {
            for testCase in cases {
                let service = makeStubbedService(dateProvider: { boundary.addingTimeInterval(testCase.offset) },
                                                 timeZoneProvider: { timeZone })
                let xdm = try await captureOutboundXDM(service: service, isFeedback: isFeedback)
                let placeContext = try XCTUnwrap(xdm["placeContext"] as? [String: Any])

                XCTAssertEqual(xdm["timestamp"] as? String, testCase.timestamp)
                XCTAssertEqual(placeContext["localTime"] as? String, testCase.localTime)
                XCTAssertEqual(placeContext["localTimezoneOffset"] as? Int, testCase.localTimezoneOffset)
            }
        }
    }

    func test_payloadTimeContext_isFreshPerRequestAndUsesOffsetAtCapturedDate() throws {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let dates = try ["2026-01-15T16:08:58.985Z", "2026-07-15T16:08:58.985Z"].map {
            try XCTUnwrap(formatter.date(from: $0))
        }
        let timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        var capturedDate = dates[0]
        let service = makeStubbedService(dateProvider: { capturedDate }, timeZoneProvider: { timeZone })

        for isFeedback in [false, true] {
            for (index, date) in dates.enumerated() {
                capturedDate = date
                let data = try isFeedback
                    ? service.createFeedbackPayload(data: ["xdm": ["conversation": ["turnID": "t-1"]]])
                    : service.createChatPayload(query: "hello")
                let payload = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
                let xdm = try XCTUnwrap(extractFirstEvent(from: payload)?["xdm"] as? [String: Any])
                let placeContext = try XCTUnwrap(xdm["placeContext"] as? [String: Any])
                XCTAssertEqual(xdm["timestamp"] as? String, formatter.string(from: date))
                XCTAssertEqual(placeContext["localTimezoneOffset"] as? Int, index == 0 ? 480 : 420)
                XCTAssertEqual(placeContext["localTime"] as? String, index == 0
                               ? "2026-01-15T08:08:58.985-08:00" : "2026-07-15T09:08:58.985-07:00")
            }
        }
        service.invalidateTransportForIdentityReset()
    }

    private func captureOutboundXDM(
        service: ConciergeChatService,
        isFeedback: Bool,
        fields: [String: Any] = [:]
    ) async throws -> [String: Any] {
        StubURLProtocol.reset()
        defer { service.invalidateTransportForIdentityReset() }
        if isFeedback {
            var xdm = fields
            xdm["conversation"] = ["turnID": "t-1", "feedback": ["source": "end-user"]]
            service.sendFeedback(data: ["xdm": xdm], token: nil)
        } else {
            service.streamChat("hello", token: nil, extraXDMFields: fields,
                               onChunk: { _ in }, onComplete: { _ in })
        }
        await waitForCondition(timeout: 3) { StubURLProtocol.count == 1 }
        let request = try XCTUnwrap(StubURLProtocol.last)
        let json: Any
        if let body = request.httpBody {
            json = try JSONSerialization.jsonObject(with: body)
        } else {
            let stream = try XCTUnwrap(request.httpBodyStream)
            stream.open()
            defer { stream.close() }
            json = try JSONSerialization.jsonObject(with: stream)
        }
        let payload = try XCTUnwrap(json as? [String: Any])
        return try XCTUnwrap(extractFirstEvent(from: payload)?["xdm"] as? [String: Any])
    }

    // MARK: - Stubbed-network helpers

    private func makeStubbedService(
        region: String? = nil,
        dateProvider: @escaping () -> Date = Date.init,
        timeZoneProvider: @escaping () -> TimeZone = { .current }
    ) -> ConciergeChatService {
        let model = ConciergeConfiguration(consentCollectValue: "y",
                                           datastream: "ds-123",
                                           ecid: "ecid-123",
                                           server: "test.example.com",
                                           region: region,
                                           surfaces: ["web://test.adobe.com/surface"])
        let sessionConfig = URLSessionConfiguration.ephemeral
        sessionConfig.protocolClasses = [StubURLProtocol.self]
        return ConciergeChatService(configuration: model, urlSessionConfiguration: sessionConfig,
                                    dateProvider: dateProvider, timeZoneProvider: timeZoneProvider)
    }

    /// Polls until `condition` holds or `timeout` elapses. Returns as soon as the condition holds, so
    /// the default is generous: shared CI runners can stall for several seconds.
    private func waitForCondition(timeout: TimeInterval = 10, _ condition: @escaping () -> Bool) async {
        let start = Date()
        while !condition() && Date().timeIntervalSince(start) < timeout {
            try? await Task.sleep(nanoseconds: 10_000_000) // 10ms
        }
    }
}

/// Intercepts requests from an injected `URLSessionConfiguration` so tests can drive the service's
/// request path without real networking. Captures requests (thread-safe) and returns `responseStatusCode`
/// (200 by default) with `responseBody` (empty by default).
private final class StubURLProtocol: URLProtocol {
    private static let lock = NSLock()
    private static var requests: [URLRequest] = []
    private static var _shouldFail = false
    private static var _shouldHold = false
    private static var _stoppedCount = 0
    private static var _responseBody: Data?
    private static var _responseStatusCode = 200
    private var held = false

    static func reset() {
        lock.lock()
        requests = []
        _shouldFail = false
        _shouldHold = false
        _stoppedCount = 0
        _responseBody = nil
        _responseStatusCode = 200
        lock.unlock()
    }
    static var count: Int { lock.lock(); defer { lock.unlock() }; return requests.count }
    static var last: URLRequest? { lock.lock(); defer { lock.unlock() }; return requests.last }
    static var stoppedCount: Int { lock.lock(); defer { lock.unlock() }; return _stoppedCount }
    static var shouldFail: Bool {
        get { lock.lock(); defer { lock.unlock() }; return _shouldFail }
        set { lock.lock(); defer { lock.unlock() }; _shouldFail = newValue }
    }
    static var shouldHold: Bool {
        get { lock.lock(); defer { lock.unlock() }; return _shouldHold }
        set { lock.lock(); defer { lock.unlock() }; _shouldHold = newValue }
    }
    /// Body delivered as a single chunk before the response finishes. Defaults to empty.
    static var responseBody: Data? {
        get { lock.lock(); defer { lock.unlock() }; return _responseBody }
        set { lock.lock(); defer { lock.unlock() }; _responseBody = newValue }
    }
    static var responseStatusCode: Int {
        get { lock.lock(); defer { lock.unlock() }; return _responseStatusCode }
        set { lock.lock(); defer { lock.unlock() }; _responseStatusCode = newValue }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        StubURLProtocol.lock.lock()
        StubURLProtocol.requests.append(request)
        let shouldFail = StubURLProtocol._shouldFail
        let responseStatusCode = StubURLProtocol._responseStatusCode
        held = StubURLProtocol._shouldHold
        let body = StubURLProtocol._responseBody
        StubURLProtocol.lock.unlock()

        if held { return }
        if shouldFail {
            client?.urlProtocol(self, didFailWithError: NSError(domain: "StubURLProtocol", code: -1))
            return
        }
        if let url = request.url,
           let response = HTTPURLResponse(url: url, statusCode: responseStatusCode, httpVersion: nil, headerFields: nil) {
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        }
        client?.urlProtocol(self, didLoad: body ?? Data())
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {
        StubURLProtocol.lock.lock()
        if held {
            StubURLProtocol._stoppedCount += 1
            held = false
        }
        StubURLProtocol.lock.unlock()
    }
}

private final class FeedbackResponseLogging: NSObject, Logging {
    struct Entry {
        let level: LogLevel
        let message: String
    }

    private let lock = NSLock()
    private var recordedEntries: [Entry] = []

    var entries: [Entry] {
        lock.lock()
        defer { lock.unlock() }
        return recordedEntries
    }

    func log(level: LogLevel, label: String, message: String) {
        guard message.hasPrefix("Feedback request ") else { return }
        lock.lock()
        recordedEntries.append(Entry(level: level, message: message))
        lock.unlock()
    }
}

/// Thread-safe box for capturing a callback value from a background task in a test.
private final class LockedBox<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var _value: T
    init(_ value: T) { _value = value }
    var value: T {
        get { lock.lock(); defer { lock.unlock() }; return _value }
        set { lock.lock(); defer { lock.unlock() }; _value = newValue }
    }
}

// MARK: - SSE framing

/// Serves a fixed SSE body split into the given fragments, one `didLoad` per fragment, the way a
/// large response reaches URLSession across several network reads.
private final class FragmentedSSEURLProtocol: URLProtocol {
    static var fragments: [Data] = []

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        if let url = request.url,
           let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil) {
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        }
        for fragment in Self.fragments {
            client?.urlProtocol(self, didLoad: fragment)
        }
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

private final class PausedSSEURLProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {}
    override func stopLoading() {}
}

final class ConciergeChatServiceSSEFramingTests: XCTestCase {

    override func setUp() {
        super.setUp()
        NativeCardRegistry.resetForTesting()
        NativeCardRegistry.register(rendererId: "test.sse") { _, _, _ in AnyView(EmptyView()) }
    }

    override func tearDown() {
        NativeCardRegistry.resetForTesting()
        super.tearDown()
    }

    func test_streamChat_withoutRenderersKeepsLegacyDeliveryFraming() {
        NativeCardRegistry.resetForTesting()
        let service = makeService(protocolClass: PausedSSEURLProtocol.self)
        let session = URLSession(configuration: .ephemeral)
        defer {
            service.invalidateTransportForIdentityReset()
            session.invalidateAndCancel()
        }
        var messages: [String] = []
        service.streamChat("q", token: nil, onChunk: { messages.append($0.response?.message ?? "") },
                           onComplete: { _ in })
        let task = session.dataTask(with: URL(string: "https://test.example.com")!)

        let immediate = event("legacy", state: "in-progress").dropLast(2)
        service.urlSession(session, dataTask: task, didReceive: Data(immediate.utf8))
        XCTAssertEqual(messages, ["legacy"], "Legacy delivery does not wait for a newline")

        let fragmented = Data(event("fragmented", state: "completed").utf8)
        let midpoint = fragmented.count / 2
        service.urlSession(session, dataTask: task, didReceive: fragmented.prefix(midpoint))
        service.urlSession(session, dataTask: task, didReceive: fragmented.dropFirst(midpoint))
        XCTAssertEqual(messages, ["legacy"], "Legacy delivery does not reassemble partial lines")
    }

    func test_streamChat_withoutRenderersDeliversOpaqueCustomAndAdjacentProduct() {
        NativeCardRegistry.resetForTesting()
        let service = makeService(protocolClass: PausedSSEURLProtocol.self)
        let session = URLSession(configuration: .ephemeral)
        defer {
            service.invalidateTransportForIdentityReset()
            session.invalidateAndCancel()
        }
        var elements: [MultimodalElement] = []
        service.streamChat("q", token: nil, onChunk: {
            elements = $0.response?.multimodalElements?.elements ?? []
        }, onComplete: { _ in })
        let task = session.dataTask(with: URL(string: "https://test.example.com")!)
        let body = #"""
        data: {"handle":[{"payload":[{"state":"completed","response":{"message":"done","multimodalElements":{"elements":[{"type":"custom","rendererId":"missing","id":42,"entity_info":{"productName":"Opaque"}},{"type":"product","entity_info":{"productName":"Visible"}}]}}}]}]}


        """#
        service.urlSession(session, dataTask: task, didReceive: Data(body.utf8))
        XCTAssertEqual(elements.count, 2)
        guard elements.count == 2 else { return }
        XCTAssertNil(elements[0].entityInfo)
        XCTAssertEqual((elements[0].rawElement["entity_info"] as? [String: Any])?["productName"] as? String, "Opaque")
        XCTAssertEqual(elements[1].entityInfo?.productName, "Visible")
    }

    func test_streamChat_withoutRenderersKeepsLegacyLineSizeBehavior() {
        NativeCardRegistry.resetForTesting()
        let service = makeService(protocolClass: PausedSSEURLProtocol.self)
        let session = URLSession(configuration: .ephemeral)
        defer {
            service.invalidateTransportForIdentityReset()
            session.invalidateAndCancel()
        }
        var messageLength: Int?
        service.streamChat("q", token: nil, onChunk: { messageLength = $0.response?.message.count },
                           onComplete: { _ in })
        let task = session.dataTask(with: URL(string: "https://test.example.com")!)
        let message = String(repeating: "x", count: 9 * 1024 * 1024)
        service.urlSession(session, dataTask: task, didReceive: Data(event(message, state: "completed").utf8))
        XCTAssertEqual(messageLength, message.count)
    }

    func test_streamChat_keepsFramingModeUntilTheTaskEnds() {
        NativeCardRegistry.resetForTesting()
        let service = makeService(protocolClass: PausedSSEURLProtocol.self)
        let session = URLSession(configuration: .ephemeral)
        defer {
            service.invalidateTransportForIdentityReset()
            session.invalidateAndCancel()
        }
        var messages: [String] = []
        service.streamChat("q", token: nil, onChunk: { messages.append($0.response?.message ?? "") },
                           onComplete: { _ in })
        let first = session.dataTask(with: URL(string: "https://test.example.com/first")!)
        let second = session.dataTask(with: URL(string: "https://test.example.com/second")!)
        service.urlSession(session, dataTask: first,
                           didReceive: Data(event("before", state: "in-progress").dropLast(2).utf8))
        NativeCardRegistry.register(rendererId: "test.late") { _, _, _ in AnyView(EmptyView()) }
        service.urlSession(session, dataTask: first,
                           didReceive: Data(event("after", state: "completed").dropLast(2).utf8))

        let nextEvent = Data(event("native", state: "completed").utf8)
        let midpoint = nextEvent.count / 2
        service.urlSession(session, dataTask: second, didReceive: nextEvent.prefix(midpoint))
        service.urlSession(session, dataTask: second, didReceive: nextEvent.dropFirst(midpoint))
        XCTAssertEqual(messages, ["before", "after", "native"])
    }

    func test_streamChat_nativeFramingSeparatesInterleavedTaskBuffers() {
        let service = makeService(protocolClass: PausedSSEURLProtocol.self)
        let session = URLSession(configuration: .ephemeral)
        defer {
            service.invalidateTransportForIdentityReset()
            session.invalidateAndCancel()
        }
        var messages: [String] = []
        service.streamChat("q", token: nil, onChunk: { messages.append($0.response?.message ?? "") },
                           onComplete: { _ in })
        let first = session.dataTask(with: URL(string: "https://test.example.com/first")!)
        let second = session.dataTask(with: URL(string: "https://test.example.com/second")!)
        let firstEvent = Data(event("first", state: "completed").utf8)
        let midpoint = firstEvent.count / 2
        service.urlSession(session, dataTask: first, didReceive: firstEvent.prefix(midpoint))
        service.urlSession(session, dataTask: second, didReceive: Data(event("second", state: "completed").utf8))
        service.urlSession(session, dataTask: first, didReceive: firstEvent.dropFirst(midpoint))
        XCTAssertEqual(messages, ["second", "first"])
    }

    func test_streamChat_nativeFramingSupportsCarriageReturnLineEndings() {
        let first = event("first", state: "in-progress").replacingOccurrences(of: "\n", with: "\r")
        let second = event("second", state: "completed").replacingOccurrences(of: "\n", with: "\r\n")
        let secondData = Data(second.utf8)
        let carriageReturn = secondData.firstIndex(of: UInt8(ascii: "\r"))!
        FragmentedSSEURLProtocol.fragments = [
            Data(first.utf8), secondData.prefix(carriageReturn + 1), secondData.dropFirst(carriageReturn + 1)
        ]
        let completed = expectation(description: "carriage-return streams completed")
        var messages: [String] = []
        let service = makeService()
        service.streamChat("q", token: nil, onChunk: { messages.append($0.response?.message ?? "") },
                           onComplete: { error in
            XCTAssertNil(error)
            completed.fulfill()
        })
        wait(for: [completed], timeout: 3)
        XCTAssertEqual(messages, ["first", "second"])
    }

    /// Like the dev SDK and Android, a line larger than 8 MiB is processed in full, not dropped.
    func test_streamChat_reassemblesLargeLinesWithoutSizeLimit() {
        let large = String(repeating: "x", count: 9 * 1024 * 1024)
        let first = Data(event(large, state: "in-progress").utf8)
        let last = Data(event("done", state: "completed").dropLast(2).utf8)
        FragmentedSSEURLProtocol.fragments = [first.prefix(64), first.dropFirst(64), last.prefix(10), last.dropFirst(10)]
        let completed = expectation(description: "large-line stream completed")
        completed.assertForOverFulfill = true
        var messages: [String] = []
        let service = makeService()
        service.streamChat("q", token: nil, onChunk: { messages.append($0.response?.message ?? "") },
                           onComplete: { error in
            XCTAssertNil(error)
            completed.fulfill()
        })
        wait(for: [completed], timeout: 10)
        XCTAssertEqual(messages, [large, "done"])
    }

    func test_streamChat_preservesExactNumbersAndRejectsInexactNativeElements() {
        let body = #"""
        data: {"handle":[{"payload":[{"state":"completed","response":{"message":"done","multimodalElements":{"elements":[
        {"type":"custom","rendererId":"test.sse","value":1.23456789012345678901234567890123456789},
        {"type":"custom","rendererId":"test.sse","value":1.0000000000000000000000000000000000000001,"entity_info":{"productName":"Fallback"}},
        {"type":"custom","rendererId":"test.sse","value":42}]}}}]}]}


        """#
        let data = Data((body.components(separatedBy: .newlines).joined() + "\n\n").utf8)
        FragmentedSSEURLProtocol.fragments = [data.prefix(150), data.dropFirst(150)]
        let completed = expectation(description: "source-aware native response completed")
        var elements: [MultimodalElement] = []
        let service = makeService()
        service.streamChat("q", token: nil, onChunk: {
            elements = $0.response?.multimodalElements?.elements ?? []
        }, onComplete: { error in
            XCTAssertNil(error)
            completed.fulfill()
        })
        wait(for: [completed], timeout: 3)
        XCTAssertEqual(elements.count, 3)
        guard elements.count == 3 else { return }
        XCTAssertEqual(elements[0].rawElement["value"] as? NSDecimalNumber,
                       NSDecimalNumber(string: "1.23456789012345678901234567890123456789"))
        XCTAssertFalse(elements[1].hasCompleteRawElement)
        XCTAssertNil(elements[1].entityInfo)
        XCTAssertEqual(elements[2].rawElement["value"] as? Int, 42)
    }

    private func makeService(protocolClass: AnyClass = FragmentedSSEURLProtocol.self) -> ConciergeChatService {
        let model = ConciergeConfiguration(consentCollectValue: "y",
                                           datastream: "ds-123",
                                           ecid: "ecid-123",
                                           server: "test.example.com",
                                           surfaces: ["web://test.adobe.com/surface"])
        let sessionConfig = URLSessionConfiguration.ephemeral
        sessionConfig.protocolClasses = [protocolClass]
        return ConciergeChatService(configuration: model, urlSessionConfiguration: sessionConfig)
    }

    private func event(_ message: String, state: String) -> String {
        "data: {\"handle\":[{\"payload\":[{\"conversationId\":\"c1\",\"state\":\"\(state)\",\"response\":{\"message\":\"\(message)\"}}]}]}\n\n"
    }

    /// A large event (ex: a native card payload) split mid-line and mid-character must still decode.
    func test_streamChat_reassemblesEventsSplitAcrossReads() {
        let body = Data((event("Card title with ü", state: "in-progress")
                         + event("done", state: "completed")).utf8)
        let umlaut = body.firstIndex(of: 0xC3)! // first byte of the two-byte "ü"
        let cuts = [10, umlaut + 1, body.count / 2 + 3]
        var fragments: [Data] = []
        var start = 0
        for cut in cuts + [body.count] {
            fragments.append(body.subdata(in: start..<cut))
            start = cut
        }
        FragmentedSSEURLProtocol.fragments = fragments

        var messages: [String] = []
        let completed = expectation(description: "stream completed")
        let service = makeService()
        service.streamChat("view-menu", token: nil, onChunk: { payload in
            messages.append(payload.response?.message ?? "")
        }, onComplete: { error in
            XCTAssertNil(error)
            completed.fulfill()
        })
        wait(for: [completed], timeout: 3)

        XCTAssertEqual(messages, ["Card title with ü", "done"])
    }

    /// A final event the server closes without a trailing newline is still delivered.
    func test_streamChat_deliversUnterminatedFinalEvent() {
        var body = event("last", state: "completed")
        body.removeLast(2)
        FragmentedSSEURLProtocol.fragments = [Data(body.utf8)]

        var messages: [String] = []
        let completed = expectation(description: "stream completed")
        makeService().streamChat("q", token: nil, onChunk: { payload in
            messages.append(payload.response?.message ?? "")
        }, onComplete: { _ in completed.fulfill() })
        wait(for: [completed], timeout: 3)

        XCTAssertEqual(messages, ["last"])
    }
}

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

import AEPServices
import Foundation

/// Service handling communication with the Brand Concierge backend.
class ConciergeChatService: NSObject {

    // MARK: - Temporary Configuration (Remove before release)

    private let USE_TEMPS = false
    private let TEMP_serviceEndpoint = "https://edge-int.adobedc.net/brand-concierge/conversations?sessionId=71476c26-7003-4002-bc2f-aa13416d5b4e&requestId=831b1723-38fc-49f6-8e58-f9d413c918d0&configId=6acf9d12-5018-4f84-8224-aac4900782f0"
    private let TEMP_ecid = "23460916906658555991704675673209093097"
    private let TEMP_surface = "web://edge-int.adobedc.net/brand-concierge/pages/745F37C35E4B776E0A49421B@AdobeOrg/acom_m15/index.html"

    // MARK: - Constants

    private let LOG_TAG = "ConciergeChatService"
    private let serviceName = "/brand-concierge"
    private let conversationsApiName = "/conversations"

    // MARK: - Private Properties

    private var configuration: ConciergeConfiguration
    private var session: URLSession!
    private let dateProvider: () -> Date
    private let timeZoneProvider: () -> TimeZone

    // Per-turn streaming state. Written synchronously in `streamChat` (on the caller's thread, before
    // `resume()`) and read/cleared on the URLSession delegate queue — `resume()` establishes the
    // happens-before, and `ChatController` single-flights turns, so no lock is needed.
    private var dataTask: URLSessionDataTask?
    private var onChunkHandler: ((ConversationPayload) -> Void)?
    private var onCompleteHandler: ((ConciergeError?) -> Void)?
    private final class SSEFramingState {
        let usesNativeFraming: Bool
        var lineBuffer = Data()

        init(usesNativeFraming: Bool) {
            self.usesNativeFraming = usesNativeFraming
        }
    }
    // URLSession's delegate queue is serial; only delegate callbacks access these per-task buffers.
    private var sseFramingStates: [Int: SSEFramingState] = [:]
    private let feedbackLock = NSLock()
    private var feedbackTasks: [UUID: URLSessionDataTask] = [:]
    private var feedbackEndedForIdentityReset = false

    // MARK: - Initialization

    init(configuration: ConciergeConfiguration,
         urlSessionConfiguration: URLSessionConfiguration = .default,
         dateProvider: @escaping () -> Date = Date.init,
         timeZoneProvider: @escaping () -> TimeZone = { .current }) {
        self.configuration = configuration
        self.dateProvider = dateProvider
        self.timeZoneProvider = timeZoneProvider
        
        super.init()

        session = URLSession(configuration: urlSessionConfiguration, delegate: self, delegateQueue: nil)
    }

    // MARK: - Streaming Chat / Queries

    /// Builds and sends the streaming request. `token` is resolved by the caller (off the UI thread)
    /// and attached to the request body; pass `nil` to send the turn without one. `extraXDMFields`,
    /// if provided, is merged into the request's `xdm` object alongside `identityMap`.
    func streamChat(_ query: String, token: String?, extraXDMFields: [String: Any]? = nil,
                    sessionID: String? = nil,
                    onChunk: @escaping (ConversationPayload) -> Void,
                    onComplete: @escaping (ConciergeError?) -> Void) {
        do {
            let url = try createUrl(sessionID: sessionID)

            // Register handlers for this streaming session
            onChunkHandler = onChunk
            onCompleteHandler = onComplete

            let payload = try createChatPayload(query: query, token: token, extraXDMFields: extraXDMFields)

            var request = URLRequest(url: url)
            request.httpMethod = ConciergeConstants.HTTPMethods.POST
            request.httpBody = payload
            request.setValue(ConciergeConstants.ContentTypes.APPLICATION_JSON, forHTTPHeaderField: ConciergeConstants.HeaderFields.CONTENT_TYPE)
            request.setValue(ConciergeConstants.AcceptTypes.TEXT_EVENT_STREAM, forHTTPHeaderField: ConciergeConstants.HeaderFields.ACCEPT)
            request.timeoutInterval = ConciergeConstants.Request.READ_TIMEOUT

            dataTask = session.dataTask(with: request)
            // Note: the request body is deliberately not logged — it carries the app's auth token.
            Log.debug(label: LOG_TAG, "Sending request to Concierge Service: \(url)")

            // Refresh session activity timestamp when starting a request
            SessionManager.shared.refreshSessionActivity()

            dataTask?.resume()
        } catch {
            // The handlers were already registered above, and this instance may still own a live
            // `dataTask` from a prior turn. Clearing them stops that task's delegate callback from
            // firing this same `onComplete` a second time.
            onChunkHandler = nil
            onCompleteHandler = nil

            let conciergeError = (error as? ConciergeError) ?? .unknown
            Log.warning(label: LOG_TAG, conciergeError.localizedDescription)
            onComplete(conciergeError)
        }
    }

    // MARK: - Voice Bootstrap

    /// Requests voice session credentials with a `voice: { action: "start" }` conversation event on the
    /// regular conversations endpoint (with the region, like a chat turn). `onBootstrap` fires at most once, for the first `response.voice` of type
    /// `livekit_session` carrying both `livekitUrl` and `token`. `onComplete` has the same semantics
    /// as in `streamChat`: an error on failure, `nil` when the stream closes. A stream that closes
    /// without a session payload completes with `nil`; callers treat that as a failed bootstrap.
    ///
    /// `token` is resolved by the caller, as for `streamChat`, and sent where a chat turn sends it;
    /// pass `nil` to send the bootstrap without one. The service doesn't pass it to the agent during
    /// voice yet.
    ///
    /// `xdmFields` is the held XDM context snapshot. The service keeps the bootstrap's `xdm` for the
    /// voice session and sends it with every voice turn, so later context updates don't reach a
    /// running voice session. Pass `sessionID` from the same `resolveSessionID()` call as the snapshot.
    ///
    /// Shares the per-request streaming state with `streamChat`, so callers must not run a bootstrap
    /// and a chat turn on the same instance at the same time.
    func bootstrapVoiceSession(token: String?,
                               xdmFields: [String: Any]? = nil,
                               sessionID: String? = nil,
                               onBootstrap: @escaping (VoiceSessionBootstrap) -> Void,
                               onComplete: @escaping (ConciergeError?) -> Void) {
        do {
            let url = try createUrl(sessionID: sessionID)

            var didBootstrap = false
            onChunkHandler = { payload in
                guard !didBootstrap,
                      let voice = payload.response?.voice,
                      voice.type == VoicePayload.SessionType.livekitSession,
                      let livekitUrl = voice.livekitUrl,
                      let token = voice.token else {
                    return
                }
                didBootstrap = true
                onBootstrap(VoiceSessionBootstrap(url: livekitUrl, token: token))
            }
            onCompleteHandler = onComplete

            let payload = try createVoiceBootstrapPayload(token: token, xdmFields: xdmFields)

            var request = URLRequest(url: url)
            request.httpMethod = ConciergeConstants.HTTPMethods.POST
            request.httpBody = payload
            request.setValue(ConciergeConstants.ContentTypes.APPLICATION_JSON, forHTTPHeaderField: ConciergeConstants.HeaderFields.CONTENT_TYPE)
            request.setValue(ConciergeConstants.AcceptTypes.TEXT_EVENT_STREAM, forHTTPHeaderField: ConciergeConstants.HeaderFields.ACCEPT)
            request.timeoutInterval = ConciergeConstants.Request.READ_TIMEOUT

            dataTask = session.dataTask(with: request)
            // The request body is not logged, as for chat: it carries the app's auth token.
            Log.debug(label: LOG_TAG, "Sending voice bootstrap request to Concierge Service: \(url)")

            SessionManager.shared.refreshSessionActivity()

            dataTask?.resume()
        } catch {
            // Same reasoning as `streamChat`: a prior task's delegate callback must not reach these handlers.
            onChunkHandler = nil
            onCompleteHandler = nil

            let conciergeError = (error as? ConciergeError) ?? .unknown
            Log.warning(label: LOG_TAG, conciergeError.localizedDescription)
            onComplete(conciergeError)
        }
    }

    // MARK: - Feedback reporting

    /// Builds and sends a feedback request. `token` is resolved by the caller and attached to the
    /// request body; pass `nil` to send without one.
    func sendFeedback(data: [String: Any], token: String?) {
        feedbackLock.lock()
        defer { feedbackLock.unlock() }
        guard !feedbackEndedForIdentityReset else {
            Log.warning(label: LOG_TAG, "Feedback rejected because identity reset ended the conversation.")
            return
        }
        do {
            let url = try createUrl()
            let payload = try createFeedbackPayload(data: data, token: token)

            var request = URLRequest(url: url)
            request.httpMethod = ConciergeConstants.HTTPMethods.POST
            request.httpBody = payload
            request.setValue(ConciergeConstants.ContentTypes.APPLICATION_JSON, forHTTPHeaderField: ConciergeConstants.HeaderFields.CONTENT_TYPE)
            request.timeoutInterval = ConciergeConstants.Request.READ_TIMEOUT

            // Note: the request body is deliberately not logged — it carries the app's auth token.
            Log.debug(label: LOG_TAG, "Sending feedback event to Concierge Service: \(url)")

            // Refresh session activity timestamp when sending feedback
            SessionManager.shared.refreshSessionActivity()

            let feedbackID = UUID()
            let task = session.dataTask(with: request) { _, response, error in
                self.feedbackLock.lock()
                self.feedbackTasks.removeValue(forKey: feedbackID)
                self.feedbackLock.unlock()
                if let error = error {
                    Log.warning(label: self.LOG_TAG, error.localizedDescription)
                    return
                }

                if let httpResponse = response as? HTTPURLResponse {
                    if (200..<300).contains(httpResponse.statusCode) {
                        Log.debug(label: self.LOG_TAG, "Feedback request completed with statusCode=\(httpResponse.statusCode)")
                    } else {
                        Log.warning(label: self.LOG_TAG, "Feedback request failed with statusCode=\(httpResponse.statusCode)")
                    }
                }
            }
            feedbackTasks[feedbackID] = task
            task.resume()
        } catch {
            let conciergeError = (error as? ConciergeError) ?? .unknown
            Log.warning(label: LOG_TAG, conciergeError.localizedDescription)
        }
    }

    // MARK: - Private Methods

    /// Creates the URL for a request to the Concierge Service.
    /// - Parameters:
    ///   - sessionID: The backend session ID to send; defaults to the configuration's current session.
    /// - Note: Internal visibility for testing
    func createUrl(sessionID: String? = nil) throws -> URL {
        // TODO: Remove prior to release
        if USE_TEMPS {
            return URL(string: TEMP_serviceEndpoint)!
        }

        guard let endpoint = configuration.server else {
            throw ConciergeError.invalidEndpoint("Unable to create URL for Concierge Service request. Server unavailable from configuration.")
        }

        guard let datastream = configuration.datastream else {
            throw ConciergeError.invalidDatastream("Unable to create URL for Concierge Service request. Datastream unavailable from configuration.")
        }

        var queryItems = [
            URLQueryItem(name: ConciergeConstants.Request.Keys.CONFIG_ID, value: datastream)
        ]

        queryItems.append(URLQueryItem(name: ConciergeConstants.Request.Keys.SESSION_ID, value: sessionID ?? configuration.sessionId))

        if let conversationId = configuration.conversationId {
            queryItems.append(URLQueryItem(name: ConciergeConstants.Request.Keys.CONVERSATION_ID, value: conversationId))
        }
        
        var servicePath = serviceName
        if let configRegion = configuration.region, !configRegion.isEmpty {
            servicePath += "/\(configRegion)"
        }

        var urlComponents = URLComponents(string: "\(ConciergeConstants.Request.HTTPS)\(endpoint)\(servicePath)\(conversationsApiName)")
        urlComponents?.queryItems = queryItems

        guard let url = urlComponents?.url else {
            throw ConciergeError.invalidEndpoint("Unable to create URL for Concierge Service request. Unable to create URL from components.")
        }

        return url
    }

    /// Resolves the backend session ID once so the context snapshot and request URL use the
    /// same session even if the persisted session expires while a turn is being prepared.
    func resolveSessionID() -> String {
        configuration.sessionId
    }

    /// Creates the JSON payload for a chat request.
    /// - Parameters:
    ///   - query: The user's message.
    ///   - token: The app-supplied auth token to attach, or `nil`/blank to omit the `data` part entirely.
    ///   - extraXDMFields: Additional XDM data to merge alongside `identityMap`, e.g. from a
    ///     `ConciergeDataHandoffEvent`. The SDK's own `identityMap` always wins on key collision.
    /// - Returns: JSON data for the request body
    /// - Note: Internal visibility for testing
    func createChatPayload(query: String, token: String? = nil, extraXDMFields: [String: Any]? = nil) throws -> Data {
        try requireConversationPrerequisites()

        var conversation: [String: Any] = [
            ConciergeConstants.Request.Keys.SURFACES: USE_TEMPS ? [TEMP_surface] : configuration.surfaces,
            ConciergeConstants.Request.Keys.MESSAGE: query
        ]
        if let dataPart = Self.authDataPart(for: token) {
            conversation[ConciergeConstants.Request.Keys.AuthData.DATA] = dataPart
        }

        let payload = makeConversationEventPayload(conversation: conversation, extraXDMFields: extraXDMFields)

        guard let jsonData = try? JSONSerialization.data(withJSONObject: payload) else {
            throw ConciergeError.invalidData("Unable to create JSON payload for request to Brand Concierge chat service.")
        }
        return jsonData
    }

    /// Creates the JSON payload for a voice-bootstrap request. Same envelope as `createChatPayload`
    /// (surfaces, identity map, request-time XDM, consent, and the auth token in `data`), but `conversation` carries the
    /// `voice: { action: "start" }` marker instead of `message`. The service rejects `voice` together
    /// with `message`.
    /// - Parameters:
    ///   - token: The app-supplied auth token, or `nil`/blank to omit the `data` part.
    ///   - xdmFields: The held XDM context, merged into `xdm` as in a chat turn. The SDK's
    ///     `identityMap` wins on collision.
    /// - Returns: JSON data for the request body.
    /// - Note: Internal visibility for testing.
    func createVoiceBootstrapPayload(token: String? = nil, xdmFields: [String: Any]? = nil) throws -> Data {
        try requireConversationPrerequisites()

        var conversation: [String: Any] = [
            ConciergeConstants.Request.Keys.SURFACES: USE_TEMPS ? [TEMP_surface] : configuration.surfaces,
            ConciergeConstants.Request.Keys.VoiceBootstrap.VOICE: [
                ConciergeConstants.Request.Keys.VoiceBootstrap.ACTION: ConciergeConstants.Request.Values.VoiceBootstrap.ACTION_START
            ]
        ]
        if let dataPart = Self.authDataPart(for: token) {
            conversation[ConciergeConstants.Request.Keys.AuthData.DATA] = dataPart
        }

        let payload = makeConversationEventPayload(conversation: conversation, extraXDMFields: xdmFields)

        guard let jsonData = try? JSONSerialization.data(withJSONObject: payload) else {
            throw ConciergeError.invalidData("Unable to create JSON payload for Brand Concierge voice bootstrap request.")
        }
        return jsonData
    }

    /// Throws if the configuration cannot yet produce a conversation request.
    private func requireConversationPrerequisites() throws {
        // ECID here is only the readiness gate; the full identityMap is forwarded in the payload
        guard configuration.ecid != nil else { throw ConciergeError.invalidEcid("Unable to create concierge request payload. ECID is nil.") }
        guard !configuration.surfaces.isEmpty else { throw ConciergeError.invalidSurfaces("Unable to create concierge request payload. No surfaces were provided.") }
    }

    /// Wraps a `conversation` object in the single-event envelope (xdm identity map, request-time
    /// fields, and consent meta) shared by chat-turn and voice-bootstrap requests.
    private func makeConversationEventPayload(conversation: [String: Any], extraXDMFields: [String: Any]? = nil) -> [String: Any] {
        let consentState = ConsentState(configValue: configuration.consentCollectValue).payloadValue

        // Forward identityMap verbatim; falls back to an ECID-only map
        let identityMapPayload: [String: Any] = USE_TEMPS
            ? [ConciergeConstants.Request.Keys.ECID: [[ConciergeConstants.Request.Keys.ID: TEMP_ecid]]]
            : configuration.identityMapPayload

        let requestTime = createTimeXDM()
        var xdm = requestTime.applying(to: ConciergeXDMContextStore.merging(
            extraXDMFields ?? [:], over: requestTime.fields
        ))
        // Request-time fields and identityMap are SDK-owned; other caller fields are preserved.
        xdm[ConciergeConstants.Request.Keys.IDENTITY_MAP] = identityMapPayload

        return [
            ConciergeConstants.Request.Keys.EVENTS: [
                [
                    ConciergeConstants.Request.Keys.QUERY: [
                        ConciergeConstants.Request.Keys.CONVERSATION: conversation
                    ],
                    ConciergeConstants.Request.Keys.XDM: xdm,
                    ConciergeConstants.Request.Keys.Consent.META: [
                        ConciergeConstants.Request.Keys.Consent.CONSENT: [
                            ConciergeConstants.Request.Keys.Consent.STATE: consentState
                        ]
                    ]
                ]
            ]
        ]
    }

    /// Creates the JSON payload for a feedback request.
    /// - Parameters:
    ///   - data: The feedback data dictionary.
    ///   - token: The app-supplied auth token to attach under `xdm.conversation`, or `nil`/blank to omit it.
    /// - Returns: JSON data containing the feedback event in the request's `events` array.
    /// - Note: Internal visibility for testing
    func createFeedbackPayload(data: [String: Any], token: String? = nil) throws -> Data {
        let consentState = ConsentState(configValue: configuration.consentCollectValue).payloadValue

        let requestTime = createTimeXDM()
        var payload = ConciergeXDMContextStore.merging(
            data, over: [ConciergeConstants.Request.Keys.XDM: requestTime.fields]
        )
        let callerXDM = payload[ConciergeConstants.Request.Keys.XDM] as? [String: Any]
            ?? requestTime.fields
        payload[ConciergeConstants.Request.Keys.XDM] = requestTime.applying(to: callerXDM)
        payload[ConciergeConstants.Request.Keys.Consent.META] = [
            ConciergeConstants.Request.Keys.Consent.CONSENT: [
                ConciergeConstants.Request.Keys.Consent.STATE: consentState
            ]
        ]

        // Attach the token alongside feedback/turnID, inside the existing xdm.conversation object.
        if let dataPart = Self.authDataPart(for: token) {
            if var xdm = payload[ConciergeConstants.Request.Keys.XDM] as? [String: Any],
               var conversation = xdm[ConciergeConstants.Request.Keys.CONVERSATION] as? [String: Any] {
                conversation[ConciergeConstants.Request.Keys.AuthData.DATA] = dataPart
                xdm[ConciergeConstants.Request.Keys.CONVERSATION] = conversation
                payload[ConciergeConstants.Request.Keys.XDM] = xdm
            } else {
                // A token was available but the expected xdm.conversation node is missing; surface it
                // rather than silently dropping auth from an authenticated feedback request.
                Log.warning(label: LOG_TAG, "Auth token present but feedback payload has no xdm.conversation node; sending feedback without a token.")
            }
        }

        let requestPayload: [String: Any] = [
            ConciergeConstants.Request.Keys.EVENTS: [payload]
        ]

        guard let jsonData = try? JSONSerialization.data(withJSONObject: requestPayload) else {
            throw ConciergeError.invalidData("Unable to create JSON payload for Brand Concierge feedback event.")
        }

        return jsonData
    }

    private struct RequestTimeXDM {
        let timestamp: String
        let localTime: String
        let localTimezoneOffset: Int

        var fields: [String: Any] {
            [
                ConciergeConstants.Request.Keys.TIMESTAMP: timestamp,
                ConciergeConstants.Request.Keys.PLACE_CONTEXT: [
                    ConciergeConstants.Request.Keys.LOCAL_TIME: localTime,
                    ConciergeConstants.Request.Keys.LOCAL_TIMEZONE_OFFSET: localTimezoneOffset
                ]
            ]
        }

        func applying(to xdm: [String: Any]) -> [String: Any] {
            var result = xdm
            result[ConciergeConstants.Request.Keys.TIMESTAMP] = timestamp
            var placeContext = result[ConciergeConstants.Request.Keys.PLACE_CONTEXT] as? [String: Any] ?? [:]
            placeContext[ConciergeConstants.Request.Keys.LOCAL_TIME] = localTime
            placeContext[ConciergeConstants.Request.Keys.LOCAL_TIMEZONE_OFFSET] = localTimezoneOffset
            result[ConciergeConstants.Request.Keys.PLACE_CONTEXT] = placeContext
            return result
        }
    }

    private static let utcTimestampFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter
    }()
    private static let localTimestampFormatterLock = NSLock()
    private static var cachedLocalTimestampFormatter: DateFormatter?

    // Matches Web SDK `toISOStringLocal`: always a numeric offset, so zero-offset zones emit `+00:00`, not `Z`.
    private static func makeLocalTimestampFormatter(timeZone: TimeZone) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSxxx"
        formatter.timeZone = timeZone
        return formatter
    }

    // Cached formatters are never mutated after creation, so concurrent requests can share them safely.
    private static func localTimestampFormatter(for timeZone: TimeZone) -> DateFormatter {
        localTimestampFormatterLock.lock()
        defer { localTimestampFormatterLock.unlock() }
        if let formatter = cachedLocalTimestampFormatter, formatter.timeZone == timeZone {
            return formatter
        }
        let formatter = makeLocalTimestampFormatter(timeZone: timeZone)
        cachedLocalTimestampFormatter = formatter
        return formatter
    }

    private func createTimeXDM() -> RequestTimeXDM {
        // Truncate before formatting so rounding cannot move localTime across a DST boundary.
        let capturedDate = dateProvider()
        let date = Date(timeIntervalSince1970: (capturedDate.timeIntervalSince1970 * 1000).rounded(.down) / 1000)
        let timeZone = timeZoneProvider()

        return RequestTimeXDM(
            timestamp: Self.utcTimestampFormatter.string(from: date),
            localTime: Self.localTimestampFormatter(for: timeZone).string(from: date),
            localTimezoneOffset: -timeZone.secondsFromGMT(for: date) / 60
        )
    }

    /// Builds the `{ type: "auth", payload: { token } }` data part, or `nil` for a missing/blank token.
    /// - Note: Internal for testing.
    static func authDataPart(for token: String?) -> [String: Any]? {
        guard let token = token, !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return [
            ConciergeConstants.Request.Keys.AuthData.TYPE: ConciergeConstants.Request.Values.AuthData.TYPE_AUTH,
            ConciergeConstants.Request.Keys.AuthData.PAYLOAD: [
                ConciergeConstants.Request.Keys.AuthData.TOKEN: token
            ]
        ]
    }

    /// Cancels the turn currently in flight, if any. The delegate still reports completion, so the
    /// caller unwinds through its normal failure path.
    func cancelActiveStream() {
        disconnect()
    }

    func endFeedbackForIdentityReset() {
        feedbackLock.lock()
        feedbackEndedForIdentityReset = true
        let tasks = Array(feedbackTasks.values)
        feedbackTasks.removeAll()
        feedbackLock.unlock()
        tasks.forEach { $0.cancel() }
    }

    func invalidateTransportForIdentityReset() {
        session.invalidateAndCancel()
    }

    private func disconnect() {
        dataTask?.cancel()
        dataTask = nil
    }
}

// MARK: - URLSessionDataDelegate

extension ConciergeChatService: URLSessionDataDelegate {

    /// Called each time the server sends a streaming event
    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        let state: SSEFramingState
        if let existing = sseFramingStates[dataTask.taskIdentifier] {
            state = existing
        } else {
            state = SSEFramingState(usesNativeFraming: NativeCardRegistry.hasAnyRenderer)
            sseFramingStates[dataTask.taskIdentifier] = state
        }

        guard state.usesNativeFraming else {
            guard let dataString = String(data: data, encoding: .utf8) else { return }
            for component in dataString.components(separatedBy: .newlines) {
                processSSELine(component)
            }
            return
        }

        // A large `data:` line (for example a native card payload) can span several deliveries, and a
        // delivery can split a multi-byte UTF-8 character, so lines are framed on bytes across calls.
        var start = data.startIndex
        while start < data.endIndex {
            let newline = data[start...].firstIndex {
                $0 == UInt8(ascii: "\n") || $0 == UInt8(ascii: "\r")
            }
            let end = newline ?? data.endIndex
            state.lineBuffer.append(contentsOf: data[start..<end])
            guard let newline else { return }
            if let line = String(data: state.lineBuffer, encoding: .utf8) {
                processSSELine(line)
            }
            state.lineBuffer.removeAll(keepingCapacity: true)
            start = data.index(after: newline)
        }
    }

    /// Parses one complete SSE line, forwarding a decoded `data:` event to the chunk handler.
    private func processSSELine(_ line: String) {
        guard line.hasPrefix(ConciergeConstants.SSE.DATA_PREFIX) else { return }

        let handleData = Data(line.dropFirst(ConciergeConstants.SSE.DATA_PREFIX.count).utf8)
        do {
            let handle = try CardJSONValue.decode(ConversationHandle.self, from: handleData)
            if let handler = self.onChunkHandler,
               let payload = handle.handle.first?.payload.first {
                handler(payload)
            }
        } catch {
            Log.warning(label: LOG_TAG, "An error occurred while decoding the chat response. \(error)")
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        let state = sseFramingStates.removeValue(forKey: task.taskIdentifier)
        if let error = error {
            // Handle connection errors
            Log.warning(label: LOG_TAG, "An error occurred while connecting to the Concierge server: \(error.localizedDescription)")
            // A timed-out turn is reported distinctly from an unreachable host so a data handoff
            // caller can retry a slow turn without retrying one the service actively rejected.
            // The domain is checked too: -1001 in any other domain is a different failure.
            let nsError = error as NSError
            if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorTimedOut {
                onCompleteHandler?(.timeout(Int(ConciergeConstants.Request.READ_TIMEOUT)))
            } else {
                onCompleteHandler?(.unreachable)
            }
        } else {
            // A final event the server did not newline-terminate is still a complete event.
            if let state, state.usesNativeFraming, !state.lineBuffer.isEmpty,
               let line = String(data: state.lineBuffer, encoding: .utf8) {
                processSSELine(line)
            }
            // Connection completed (e.g., server closed connection)
            Log.trace(label: LOG_TAG, "Concierge server connection closed.")
            onCompleteHandler?(nil)
            disconnect()
        }
        // Clean up handlers
        onChunkHandler = nil
        onCompleteHandler = nil
    }
}

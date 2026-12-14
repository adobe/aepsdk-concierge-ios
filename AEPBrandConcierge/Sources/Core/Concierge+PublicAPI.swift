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
import AEPCore
import AEPServices

/// Public API extensions for showing/hiding the Concierge chat UI.
public extension Concierge {
    /// Registers a native SwiftUI renderer for an exact, case-sensitive custom element renderer ID.
    /// The last registration wins for future cards; already rendered cards keep their renderer.
    static func registerCardRenderer(rendererId: String, _ renderer: @escaping ConciergeCardRenderer) {
        NativeCardRegistry.register(rendererId: rendererId, renderer: renderer)
    }

    // MARK: - Tracking

    /// Enables tracking of user interactions with the concierge chat interface.
    ///
    /// Tracking is **disabled by default**. Call this once during app setup to start forwarding
    /// Concierge notification events to Adobe Experience Platform Edge Network. Until this is
    /// called, the SDK dispatches no Edge events for chat interactions.
    static func setEdgeTrackingEnabled(enable: Bool) {
        ConciergeEventTracker.enableTracking(enable: enable)
    }

    // MARK: - Authentication

    /// Registers the provider the SDK consults for an auth token before every chat and feedback turn.
    ///
    /// The closure is `async`, so it works synchronously (`{ tokenCache.current }`) or asynchronously
    /// (`{ await tokenCache.freshToken() }`). It's consulted fresh each turn (never cached) and awaited
    /// off the UI thread. Returning `nil`/blank — or not returning within `timeout` — sends the turn
    /// without a token; pass `nil` to clear.
    ///
    /// - Important: Supply only the opaque, app-minted token your backend expects — never a raw Auth0
    ///   (or other identity-provider) token. The SDK attaches it verbatim as its own request-body field
    ///   (never a header, never merged into the identity payload) and never inspects it.
    /// - Parameters:
    ///   - timeout: How long to await the provider before sending the turn without a token. Defaults
    ///     to 3 seconds; raise it if minting the token may take longer.
    ///   - provider: A closure returning the current token, or `nil` to clear the provider.
    static func setAuthTokenProvider(timeout: TimeInterval = 3,
                                     _ provider: (@Sendable () async -> String?)?) {
        ConciergeAuthTokenResolver.shared.setProvider(provider, timeout: timeout)
    }

    // MARK: - Voice

    /// Registers the app's voice transport, which carries voice conversations. The chat shows the
    /// voice button only while a transport is registered. See `VoiceTransport`.
    ///
    /// Applies to chats already open and to chats opened later. A running voice conversation keeps the
    /// transport it started with; after `nil`, the voice button disappears once no conversation runs.
    /// Register one long-lived instance, for example at app launch. The SDK keeps a strong reference
    /// to it until it is replaced or cleared. Can be called from any thread.
    ///
    /// - Parameter transport: The app's transport, or `nil` to turn voice conversations off.
    static func setVoiceTransport(_ transport: VoiceTransport?) {
        ConciergeVoiceTransportHolder.shared.set(transport)
    }

    // MARK: - XDM Context

    /// Applies a JSON Merge Patch (RFC 7396) to the SDK's held XDM context, which is merged into
    /// every outbound conversational turn — both organic chat messages and `sendDataHandoff`
    /// turns. Not applied to feedback submissions.
    ///
    /// Existing keys in the held context are recursively merged with (and overwritten by)
    /// `fields`' values; new top-level or nested keys are added without disturbing sibling data.
    /// A value of `NSNull()` for an object key in `fields` removes that key from the held
    /// context at that nesting level — e.g. `["fan": ["seatSection": NSNull()]]` removes only
    /// `fan.seatSection`, leaving the rest of `fan` untouched. Arrays replace wholesale;
    /// `NSNull()` values inside arrays are preserved as JSON null, not treated as deletions.
    ///
    /// Settable at any time, including before the first message of a conversation. Updates are
    /// local and do not create or refresh a backend session. Context is scoped to the active
    /// backend session and is discarded when that session expires or the chat-service identity
    /// changes. An update made after expiry clears stale fields and is held for the next session.
    /// Reopening alone does not bind pending context. A subsequent update binds context to an
    /// existing active session; otherwise, a turn adopts the pending context.
    /// Use `NSNull()` patches to clear sensitive fields proactively (e.g. on logout).
    ///
    /// Synchronous and local to the SDK — no network round trip, no timeout. Validated
    /// immediately and throws if `fields` is not JSON-serializable or uses the reserved
    /// `identityMap` top-level key (which always wins over held context regardless).
    static func updateXDMContext(_ fields: [String: Any]) throws {
        try ConciergeIdentityBoundary.shared.synchronized {
            try ConciergeXDMContextStore.shared.update(fields)
        }
    }

    // MARK: - Data Handoff

    /// Hands data to the Concierge SDK to forward toward the agent pipeline (Brand Concierge /
    /// Product Advisor), outside of normal user-typed chat - e.g. the result of a native checkout flow.
    ///
    /// - Parameters:
    ///   - routingHint: An optional keyword consumed by Brand Concierge's current phrase-based
    ///     router (e.g. "successful-checkout"). Defaults to empty, which is appropriate when the
    ///     XDM fields provide sufficient routing context.
    ///   - xdmFields: Arbitrary XDM-shaped data merged into the root of the XDM object the SDK
    ///     forwards alongside the routing hint - an ordinary nested dictionary, e.g.
    ///     `["commerce": ["order": ["purchaseID": "123"]]]`. Must be non-empty, JSON-serializable
    ///     (see `JSONSerialization.isValidJSONObject`), and must not use `identityMap` as a
    ///     top-level key. Unlike `updateXDMContext`, `NSNull()` values in handoff fields are sent
    ///     as JSON null rather than removing keys from the held context.
    ///   - localMessage: Optional text to render immediately in the chat transcript as a local,
    ///     non-networked message. `nil`/empty -> nothing shown locally; the conversation only gets
    ///     whatever Product Advisor eventually replies with.
    ///   - completion: Called on the main actor after the handoff stream completes, and always
    ///     within `DATA_HANDOFF_TURN_TIMEOUT` - the turn carries a wall-clock cap, so a slow or
    ///     stalled backend can't leave the callback hanging. Success means the Concierge service
    ///     completed the stream; it does not imply a particular business action was performed by
    ///     Brand Concierge or Product Advisor. If another turn is active, the callback receives
    ///     `.chatInProgress` immediately; the app may retry after the chat returns to an idle state.
    ///
    ///     A failure leaves nothing in the transcript - the user never asked for this turn, so the
    ///     SDK does not render an error for it. The app owns the failure UX.
    static func sendDataHandoff(
        routingHint: String = "",
        xdmFields: [String: Any],
        localMessage: String? = nil,
        completion: (@MainActor (Result<Void, ConciergeDataHandoffError>) -> Void)? = nil
    ) {
        let payload = ConciergeDataHandoffEvent(routingHint: routingHint, xdmFields: xdmFields, localMessage: localMessage)
        let event = Event(name: ConciergeConstants.EventName.DATA_HANDOFF,
                          type: ConciergeConstants.EventType.concierge,
                          source: EventSource.requestContent,
                          data: [ConciergeConstants.DataHandoffEventData.Key.PAYLOAD: payload])

        MobileCore.dispatch(event: event, timeout: ConciergeConstants.Request.dataHandoffResponseTimeout) { response in
            guard let completion = completion else { return }
            let accepted = response?.data?[ConciergeConstants.DataHandoffEventData.Key.ACCEPTED] as? Bool ?? false
            let errorCode = response?.data?[ConciergeConstants.DataHandoffEventData.Key.ERROR_CODE] as? String
            let errorMessage = response?.data?[ConciergeConstants.DataHandoffEventData.Key.ERROR_MESSAGE] as? String
            let result: Result<Void, ConciergeDataHandoffError>
            if accepted {
                result = .success(())
            } else if let errorCode, let error = ConciergeDataHandoffError(code: errorCode, message: errorMessage) {
                result = .failure(error)
            } else {
                result = .failure(.noResponse)
            }
            Task { @MainActor in
                completion(result)
            }
        }
    }

    // MARK: - SwiftUI Presentation APIs

    /// Shows the Concierge chat UI on top of the wrapped SwiftUI view hierarchy.
    ///
    /// - Parameters:
    ///   - surfaces: The surfaces to use for the chat experience.
    ///   - title: Optional title shown in the chat header.
    ///   - subtitle: Optional subtitle shown under the title.
    ///   - speechCapturer: Optional speech capture implementation to use.
    ///   - textSpeaker: Optional text-to-speech implementation to use.
    ///   - handleLink: Optional callback invoked when a link is tapped in the chat.
    ///     Return `true` to claim the link (the SDK takes no action). Return `false` to let the SDK handle it normally.
    static func show(surfaces: [String], title: String? = nil, subtitle: String? = nil, speechCapturer: SpeechCapturing? = nil, textSpeaker: TextSpeaking? = nil, handleLink: ((URL) -> Bool)? = nil) {
        fetchChatConfiguration(forSurfaces: surfaces) { config, generation in
            applyPresentationConfiguration(title: title, subtitle: subtitle, speechCapturer: speechCapturer, textSpeaker: textSpeaker, handleLink: handleLink)

            guard let session = resolvePresentationSession(configuration: config, generation: generation) else { return }
            showConciergeOverlay(session: session, generation: generation)
        }
    }

    /// Wraps the app's content so the Concierge chat overlay can be presented.
    ///
    /// Place the returned view near the app root to enable overlay presentation
    /// triggered by the `show(...)` APIs.
    ///
    /// - Parameters:
    ///   - content: The app's SwiftUI content.
    ///   - surfaces: The surfaces to use for the chat experience when using the floating button.
    ///   - title: Optional title shown in the chat header for subsequent sessions.
    ///   - subtitle: Optional subtitle shown under the title for subsequent sessions.
    ///   - hideButton: Whether to hide the floating button.
    ///   - handleLink: Optional callback invoked when a link is tapped in the chat.
    ///     Return `true` to claim the link (the SDK takes no action). Return `false` to let the SDK handle it normally.
    /// - Returns: A view that renders `content` and conditionally overlays the chat UI.
    static func wrap<Content: View>(
        _ content: Content,
        surfaces: [String] = [],
        title: String? = nil,
        subtitle: String? = nil,
        hideButton: Bool = false,
        handleLink: ((URL) -> Bool)? = nil
    ) -> some View {
        // wrap() is called inside a SwiftUI body and re-evaluates on every state change.
        // Only overwrite values that are explicitly provided to avoid resetting state
        // set by a prior show() call (e.g. the link interceptor for an active chat session).
        if let title = title { self.chatTitle = title }
        if let subtitle = subtitle { self.chatSubtitle = subtitle }
        if !surfaces.isEmpty { self.surfaces = surfaces }
        if let handleLink = handleLink {
            self.linkInterceptor = ConciergeLinkInterceptor(handleLink: handleLink)
        }
        return ConciergeWrapper(content: content, hideButton: hideButton)
    }

    /// Hides the chat overlay if it is currently presented.
    static func hide() {
        Task { @MainActor in
            // Hide SwiftUI overlay if present
            ConciergeOverlayManager.shared.hideChat()

            // Remove UIKit hosted controller if present
            if let controller = Concierge.presentedUIKitController {
                controller.willMove(toParent: nil)
                controller.view.removeFromSuperview()
                controller.removeFromParent()
                Concierge.presentedUIKitController = nil
            }
        }
    }

    // MARK: - UIKit Presentation API

    /// Presents the chat UI from a UIKit context by embedding a SwiftUI `ChatView`
    /// inside a `UIHostingController` and adding it as a child of the provided
    /// view controller.
    /// - Parameters:
    ///   - presentingViewController: The view controller that will host the chat UI.
    ///   - surfaces: The surfaces to use for the chat experience.
    ///   - title: Optional title displayed in the chat header.
    ///   - subtitle: Optional subtitle displayed under the title.
    ///   - speechCapturer: Optional speech capture implementation to use.
    ///   - textSpeaker: Optional text-to-speech implementation to use.
    ///   - handleLink: Optional callback invoked when a link is tapped in the chat.
    ///     Return `true` to claim the link (the SDK takes no action). Return `false` to let the SDK handle it normally.
    static func present(on presentingViewController: UIViewController, surfaces: [String], title: String? = nil, subtitle: String? = nil, speechCapturer: SpeechCapturing? = nil, textSpeaker: TextSpeaking? = nil, handleLink: ((URL) -> Bool)? = nil) {
        fetchChatConfiguration(forSurfaces: surfaces) { config, generation in
            applyPresentationConfiguration(title: title, subtitle: subtitle, speechCapturer: speechCapturer, textSpeaker: textSpeaker, handleLink: handleLink)

            guard let session = resolvePresentationSession(configuration: config, generation: generation) else { return }
            attachConciergeUIKitHost(session: session, presentingViewController: presentingViewController, generation: generation)
        }
    }
}

// MARK: - Internal presentation helpers

extension Concierge {

    /// Overwrites the stored presentation properties with the given values.
    static func applyPresentationConfiguration(
        title: String?,
        subtitle: String?,
        speechCapturer: SpeechCapturing?,
        textSpeaker: TextSpeaking?,
        handleLink: ((URL) -> Bool)?
    ) {
        self.chatTitle = title ?? ConciergeConstants.Defaults.TITLE
        self.chatSubtitle = subtitle
        self.speechCapturer = speechCapturer
        self.textSpeaker = textSpeaker
        self.linkInterceptor = handleLink.map { ConciergeLinkInterceptor(handleLink: $0) } ?? ConciergeLinkInterceptor()
    }

    /// Re-presents the Concierge chat overlay using the currently stored configuration
    /// (title, subtitle, link interceptor, speech capturer, etc.) without overwriting any values.
    ///
    /// Used by the floating button and other internal re-show paths where the customer's
    /// previously configured values should be preserved.
    static func reshow() {
        fetchChatConfiguration(forSurfaces: surfaces) { config, generation in
            guard let session = resolvePresentationSession(configuration: config, generation: generation) else { return }
            showConciergeOverlay(session: session, generation: generation)
        }
    }

    /// Resolves the `URLSessionConfiguration` for a new chat session's network service: the SDK's
    /// normal configuration, unless a `#if DEBUG`-only testing override has been set via
    /// `urlSessionConfigurationForTesting`.
    static func resolvedURLSessionConfiguration() -> URLSessionConfiguration {
        var configuration = URLSessionConfiguration.default
        #if DEBUG
        if let testingConfiguration = urlSessionConfigurationForTesting {
            configuration = testingConfiguration
        }
        #endif
        return configuration
    }

    /// Returns the current `ConciergeChatSession` if its service identity (ECID, server, datastream, surfaces),
    /// title, and subtitle all match the incoming values, and the server session has not expired;
    /// otherwise creates and stores a new session. A presentation-only title/subtitle change
    /// creates a new chat session but does not clear held XDM context.
    ///
    /// This is the single decision point for chat reuse across both SwiftUI and UIKit presentation paths.
    /// The `ChatController` inside the returned session retains all messages and the chat
    /// service from prior interactions when a match is found.
    ///
    /// - Parameter configuration: The freshly fetched configuration from the `SHOW_UI` response event.
    /// - Returns: An existing or newly created session.
    @MainActor
    static func resolveSession(configuration: ConciergeConfiguration, preservingContext: Bool = false) -> ConciergeChatSession {
        let preparation = prepareSession(configuration: configuration, preservingContext: preservingContext)
        if let existing = preparation.existing { return existing }
        let session = makeSession(configuration: configuration, sessionID: preparation.sessionID)
        currentSession = session
        return session
    }

    @MainActor
    private static func prepareSession(configuration: ConciergeConfiguration, preservingContext: Bool) -> (existing: ConciergeChatSession?, sessionID: String) {
        let resolvedTitle = chatTitle
        let resolvedSubtitle = chatSubtitle
        let sessionWasActive = SessionManager.shared.isSessionActive
        let sessionID = configuration.sessionId

        if let existing = currentSession,
           sessionWasActive,
           existing.sessionID == sessionID,
           existing.matches(configuration: configuration, title: resolvedTitle, subtitle: resolvedSubtitle) {
            return (existing, sessionID)
        }

        if let existing = currentSession {
            let sameServiceIdentity = existing.configuration.hasSameChatServiceIdentity(as: configuration)
            if !sameServiceIdentity && !preservingContext {
                ConciergeXDMContextStore.shared.clear()
            } else if existing.sessionID != sessionID {
                ConciergeXDMContextStore.shared.discardExpiredContext(for: sessionID)
                if sessionWasActive,
                   existing.controller.lastTurnSessionID == sessionID,
                   existing.matches(configuration: configuration, title: resolvedTitle, subtitle: resolvedSubtitle) {
                    existing.rebind(to: sessionID)
                    return (existing, sessionID)
                }
            }
        }

        return (nil, sessionID)
    }

    @MainActor
    static func resolvePresentationSession(configuration: ConciergeConfiguration, generation: Int) -> ConciergeChatSession? {
        let boundary = ConciergeIdentityBoundary.shared
        let preparation = boundary.synchronized { () -> (existing: ConciergeChatSession?, sessionID: String)? in
            guard boundary.admits(generation) else { return nil }
            return prepareSession(configuration: configuration, preservingContext: false)
        }
        guard let preparation else {
            Log.warning(label: ConciergeConstants.LOG_TAG, "Discarding stale chat presentation after identity reset.")
            return nil
        }
        let session = preparation.existing ?? makeSession(
            configuration: configuration, sessionID: preparation.sessionID, identityGeneration: generation)
        let accepted = boundary.synchronized {
            guard boundary.admits(generation) else { return false }
            currentSession = session
            return true
        }
        guard accepted else {
            discardPresentation(session: session)
            return nil
        }
        return session
    }

    @MainActor
    private static func discardPresentation(session: ConciergeChatSession) {
        session.controller.endConversationForIdentityReset()
        if currentSession === session { currentSession = nil }
        Log.warning(label: ConciergeConstants.LOG_TAG, "Discarding stale chat presentation after identity reset.")
    }

    @MainActor
    static func showConciergeOverlay(session: ConciergeChatSession, generation: Int) {
        guard ConciergeIdentityBoundary.shared.admits(generation) else {
            discardPresentation(session: session)
            return
        }
        let overlay = ConciergeOverlayManager.shared
        let previousView = overlay.chatView
        let wasVisible = overlay.showingConcierge
        overlay.showChat(makeChatView(session: session))
        guard ConciergeIdentityBoundary.shared.admits(generation) else {
            discardPresentation(session: session)
            overlay.replaceChat(previousView)
            if !wasVisible { overlay.hideChat() }
            return
        }
    }

    @MainActor
    static func makeSession(configuration: ConciergeConfiguration, sessionID: String, identityGeneration: Int? = nil) -> ConciergeChatSession {
        ConciergeChatSession(
            configuration: configuration,
            sessionID: sessionID,
            title: chatTitle,
            subtitle: chatSubtitle,
            speechCapturer: speechCapturer,
            textSpeaker: textSpeaker,
            dispatch: { event in MobileCore.dispatch(event: event) },
            urlSessionConfiguration: resolvedURLSessionConfiguration(),
            identityGeneration: identityGeneration
        )
    }
}

// MARK: - Shared presentation internals

extension Concierge {

    /// Dispatches a `SHOW_UI` event to retrieve the `ConciergeConfiguration` needed to present the chat.
    ///
    /// The event triggers the extension's `handleShowChatUIRequestEvent`.
    /// If the response is missing, malformed, or times out (ex: configuration or Edge Identity not yet available),
    /// the completion is not called and a warning is logged.
    ///
    /// - Parameters:
    ///   - surfaces: The surface identifiers for this chat experience.
    ///   - completion: Called on the main actor with the resolved configuration. Not called on failure.
    static func fetchChatConfiguration(
        forSurfaces surfaces: [String],
        completion: @escaping @MainActor (ConciergeConfiguration, Int) -> Void
    ) {
        let generation = ConciergeIdentityBoundary.shared.synchronized {
            ConciergeIdentityBoundary.shared.generation
        }
        let showEvent = Event(name: ConciergeConstants.EventName.SHOW_UI,
                              type: ConciergeConstants.EventType.concierge,
                              source: EventSource.requestContent,
                              data: [ConciergeConstants.EventData.Key.SURFACES: surfaces])

        MobileCore.dispatch(event: showEvent, timeout: ConciergeConstants.DEFAULT_TIMEOUT) { responseEvent in
            guard let responseEvent = responseEvent,
                  let eventData = responseEvent.data,
                  let config = eventData[ConciergeConstants.EventData.Key.CONFIG] as? ConciergeConfiguration else {
                Log.warning(label: ConciergeConstants.LOG_TAG, "Unable to show chat UI - configuration is not available.")
                return
            }
            Task { @MainActor in
                guard ConciergeIdentityBoundary.shared.admits(generation) else {
                    Log.warning(label: ConciergeConstants.LOG_TAG, "Discarding stale chat configuration after identity reset.")
                    return
                }
                completion(config, generation)
            }
        }
    }

    /// Creates a new `ChatView` bound to the given session's `ChatController`.
    ///
    /// The view is lightweight and stateless; all conversation state lives on the controller.
    ///
    /// - Parameter session: The session whose controller the view will observe.
    /// - Returns: A configured `ChatView` ready for embedding in a SwiftUI overlay or UIKit host.
    @MainActor
    static func makeChatView(session: ConciergeChatSession) -> ChatView {
        ChatView(
            controller: session.controller,
            title: session.title,
            subtitle: session.subtitle,
            onClose: { Concierge.hide() }
        )
    }

    #if DEBUG
    /// Test-fixture setup only; normal presentation tests must use `present` to exercise generation fencing.
    @MainActor
    static func attachConciergeUIKitHost(
        configuration: ConciergeConfiguration,
        presentingViewController: UIViewController,
        preservingContext: Bool = false
    ) {
        removeConciergeUIKitHost()
        let session = resolveSession(configuration: configuration, preservingContext: preservingContext)
        attachConciergeUIKitHost(session: session, presentingViewController: presentingViewController)
    }
    #endif

    @MainActor
    private static func removeConciergeUIKitHost() {
        if let previousHosting = presentedUIKitController {
            detachConciergeUIKitHost(previousHosting)
            presentedUIKitController = nil
        }
    }

    @MainActor
    private static func detachConciergeUIKitHost(_ hosting: UIViewController) {
        hosting.willMove(toParent: nil)
        hosting.view.removeFromSuperview()
        hosting.removeFromParent()
    }

    @MainActor
    static func attachConciergeUIKitHost(session: ConciergeChatSession, presentingViewController: UIViewController, generation: Int? = nil) {
        if let generation, !ConciergeIdentityBoundary.shared.admits(generation) {
            discardPresentation(session: session)
            return
        }
        if generation == nil { removeConciergeUIKitHost() }
        let view = makeChatView(session: session)

        let hosting = ConciergeHostingController(chatView: view)
        if generation == nil { presentedUIKitController = hosting }

        presentingViewController.addChild(hosting)
        hosting.view.translatesAutoresizingMaskIntoConstraints = false
        presentingViewController.view.addSubview(hosting.view)
        NSLayoutConstraint.activate([
            hosting.view.leadingAnchor.constraint(equalTo: presentingViewController.view.leadingAnchor),
            hosting.view.trailingAnchor.constraint(equalTo: presentingViewController.view.trailingAnchor),
            hosting.view.topAnchor.constraint(equalTo: presentingViewController.view.topAnchor),
            hosting.view.bottomAnchor.constraint(equalTo: presentingViewController.view.bottomAnchor)
        ])
        hosting.didMove(toParent: presentingViewController)
        if let generation {
            let previousHosting = presentedUIKitController
            let accepted = ConciergeIdentityBoundary.shared.synchronized {
                guard ConciergeIdentityBoundary.shared.admits(generation) else { return false }
                presentedUIKitController = hosting
                return true
            }
            if accepted {
                if let previousHosting { detachConciergeUIKitHost(previousHosting) }
            } else {
                detachConciergeUIKitHost(hosting)
                discardPresentation(session: session)
            }
        }
    }
}

## Brand Concierge (AEPBrandConcierge) Implementation Guide

### Overview

Brand Concierge serves to provide an in app conversational UI (a chat surface) that can be embedded into a host app with minimal UI wiring, connect that UI to Adobe Experience Platform by using AEP SDK shared state (Configuration + Edge Identity) to derive the service configuration needed to run a session, and enable brand controlled experiences through configuration and theming.

The Brand Concierge UI is presented in two steps:

- **Enable UI presentation** by wrapping the app's SwiftUI root with `Concierge.wrap(...)`
- **Open the chat** by calling `Concierge.show(...)`

Internally, `Concierge.show(...)` dispatches an event in the Adobe Experience Platform Mobile SDK that the Concierge extension handles to build a `ConciergeConfiguration`, then the SwiftUI overlay presents `ChatView`.

![Brand Concierge overview flow](bc-overview-diagram.svg)

---

## Pre requisites

### Required SDK modules

The host app needs these AEP modules available and registered:

- **AEPCore** (MobileCore, Configuration shared state comes from `configureWith(appId:)`)
- **AEPEdgeIdentity**
- **AEPBrandConcierge**

### iOS version

- Minimum iOS 15.0+

### Permissions for speech to text (optional)

Speech to text uses iOS Speech + microphone APIs. Add these to the app's `Info.plist`:

- **`NSMicrophoneUsageDescription`**
- **`NSSpeechRecognitionUsageDescription`**

The SDK handles permission requests internally when the user taps the microphone button; no additional permission-request code is required from the host app.

### Voice (optional)

Spoken conversations with the agent need a Brand Concierge version that includes `VoiceTransport` (5.10.3 and earlier don't), Xcode 16.3 or later, a LiveKit dependency in your app, and voice enabled for your Brand Concierge by Adobe. See [Optional: voice conversations](../getting-started.md#optional-voice-conversations) for the setup steps and limitations.

---

## Installation

Add Brand Concierge alongside the other AEP SDK extensions using Swift Package Manager, CocoaPods, or by adding the XCFramework directly.

### Swift Package Manager

To add the package from Xcode, select **File -> Add Package Dependencies…** and enter `https://github.com/adobe/aepsdk-concierge-ios.git`.

To add it via a `Package.swift` file instead, add the package to your dependencies:

```swift
dependencies: [
    .package(url: "https://github.com/adobe/aepsdk-concierge-ios.git", .upToNextMajor(from: "5.0.0")),
    .package(url: "https://github.com/adobe/aepsdk-core-ios.git", .upToNextMajor(from: "5.7.0")),
    .package(url: "https://github.com/adobe/aepsdk-edgeidentity-ios.git", .upToNextMajor(from: "5.0.0"))
]
```

Then add the products to the target's dependencies:

```swift
.product(name: "AEPBrandConcierge", package: "aepsdk-concierge-ios"),
.product(name: "AEPCore", package: "aepsdk-core-ios"),
.product(name: "AEPEdgeIdentity", package: "aepsdk-edgeidentity-ios"),
```

### CocoaPods

[CocoaPods trunk is read-only](https://blog.cocoapods.org/CocoaPods-Specs-Repo/). These instructions apply to previously published versions; use Swift Package Manager for new AEPBrandConcierge releases.

Add the following to the app's `Podfile`:

```ruby
pod 'AEPBrandConcierge', '~> 5.0'
pod 'AEPCore', '~> 5.7'
pod 'AEPEdgeIdentity', '~> 5.0'
```

Then run `pod install`.

### Binaries

To add the XCFramework directly, run the following from the repository root:

```bash
make archive
```

This generates `AEPBrandConcierge.xcframework` under the `build` folder. Drag and drop it into your app target in Xcode.

---

## Configuration

### Step 1: Register the Brand Concierge extension

Import the required frameworks and register the extensions in `application(_:didFinishLaunchingWithOptions:)` in your `AppDelegate`:

```swift
import AEPBrandConcierge
import AEPCore
import AEPEdgeIdentity
import UIKit

class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions _: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let extensions = [
            Concierge.self,
            Identity.self
        ]

        MobileCore.registerExtensions(extensions) {
            MobileCore.configureWith(appId: "YOUR_APP_ID")
        }

        return true
    }
}
```

Replace `YOUR_APP_ID` with your mobile property App ID from Adobe Data Collection. For full setup instructions see the [Adobe Experience Platform Mobile SDK getting started guide](https://developer.adobe.com/client-sdks/home/getting-started/).

### Step 2: Validate the Brand Concierge configuration keys

If you set the Adobe Experience Platform SDK log level to trace:

```swift
MobileCore.setLogLevel(.trace)
```

you can then inspect the app logs to confirm that extension shared states are being set with the expected values.

Brand Concierge expects the following keys to be present in the Configuration shared state:

- **`concierge.server`**: String (server host or base domain used by Concierge requests)
- **`concierge.configId`**: String (datastream ID)
- **`concierge.region`**: String, optional (region segment inserted into the Concierge request path, e.g. `va7`; omit to use the default region)

The full Edge Identity `identityMap` (including the ECID) is read from Edge Identity shared state and forwarded to Brand Concierge requests. Surfaces are not a Configuration key; they are supplied per session via the `surfaces:` parameter on `Concierge.wrap(...)`, `Concierge.show(...)`, or `Concierge.present(on:...)`.

Another option for validation is to use Adobe Assurance. Refer to the [Mobile SDK validation guide](https://developer.adobe.com/client-sdks/home/getting-started/validate/).

---

## Optional styling

### Theme injection (recommended)

The UI reads styling from the SwiftUI environment value `conciergeTheme`. A theme JSON can be loaded and applied above `Concierge.wrap(...)` so both the floating button and the overlay share it:

```swift
let theme = ConciergeThemeLoader.load(from: "theme-default", in: .main) ?? ConciergeThemeLoader.default()

var body: some View {
    Concierge.wrap(AppRootView(), surfaces: ["my-surface"], hideButton: true)
        .conciergeTheme(theme)
}
```

More information regarding theme customization can be found in the [style-guide](./style-guide.md).

---

## Identities

Brand Concierge forwards the full Edge Identity `identityMap` on every chat and feedback request. The ECID is always included automatically. To send additional identities (e.g. `hashedEmail`, `CRMID`, or a custom namespace), set them via the Edge Identity extension's [`updateIdentities` API](https://developer.adobe.com/client-sdks/edge/identity-for-edge-network/api-reference/#updateidentities) — they are forwarded verbatim, so lowercasing/hashing is the app's responsibility.

Namespace priority and identity-graph rules are configured server-side in Adobe Experience Platform; the SDK does not interpret or relabel namespaces.

### Resetting identities

Call the following Core API when the host app changes users or signs out:

```swift
MobileCore.resetIdentities()
```

Concierge then ends the current conversation locally:

- **Cleared:** backend session, transcript, unsent draft, held XDM context and in-flight work (chat, data handoff, feedback, speech capture, speech output and voice conversation). Nothing is retried under the new identity.
- **Retained:** token-provider and voice transport registrations, configuration, consent, surfaces and server-side conversation history. The host remains responsible for sign-out and clearing its auth token.
- **UI:** a visible chat stays open with input disabled until Concierge is ready again; a hidden chat stays hidden. `show`/`present` calls made during reset are ignored, and data handoffs during reset complete with `noActiveSession`.

Sending resumes, with a new `sessionId`, once Edge Identity reports reset complete and refreshed identity and configuration are available. This requires the **AEPEdgeIdentity** extension to be registered. If reset is still pending after five seconds, Concierge logs a warning describing what it is waiting on.

**Custom components:**
- Custom `TextSpeaking` implementations should implement `stopSpeaking()` to cancel active and scheduled speech output. The default implementation does nothing.

After reset, if a conversation was in progress, Concierge dispatches a **Brand Concierge Conversation Ended** event (`com.adobe.eventType.concierge` / `com.adobe.eventSource.notification`, `conciergeEventType: concierge:conversation:ended`) for Event Hub/Assurance diagnostics. It includes `reason: identity_reset`, `epochTime` (Unix ms), `hadActiveTurn`, and the previous `sessionId`/`conversationId` when available. It contains no transcript, XDM, identity or token data, and is not sent to Edge.

## XDM context

Chat, data handoff and feedback requests add ISO-8601 millisecond `timestamp` (UTC) and
`placeContext.localTime` (device timezone) from one instant per request, plus numeric
`placeContext.localTimezoneOffset` using the XDM convention (minutes west of UTC; UTC+05:30 is -330).
These generated fields are SDK-owned and override matching caller values; other `placeContext`
fields are preserved.

Use `Concierge.updateXDMContext(_:)` to hold app-provided XDM data. The SDK sends it with every
later chat message (typed, dictated, or a tapped prompt suggestion), every voice conversation, and
every data handoff. Feedback requests don't include it.

```swift
try Concierge.updateXDMContext([
    "loyalty": ["tier": "gold"],
    "commerce": ["currencyCode": "USD"]
])

// Remove a key
try Concierge.updateXDMContext(["loyalty": ["tier": NSNull()]])
```

- **Merging:** Each update is applied as an RFC 7396 JSON Merge Patch. Dictionaries merge
  recursively, arrays and scalar values replace the existing value, and an `NSNull()` dictionary
  value removes that key. There is no reset API. To remove context, send `NSNull()` values.
- **Allowed values:** anything `JSONSerialization.isValidJSONObject` accepts: strings, finite
  numbers, booleans, dictionaries with `String` keys, and arrays of these values. An `NSNull()`
  inside an array is sent as JSON null. The top-level `identityMap` key is reserved for the SDK.
  Invalid input throws `ConciergeXDMContextError.invalidValue` or `.reservedKeyCollision`.
- **Lifetime:** Context is held in memory for the current Concierge session (30 minutes of
  inactivity). Updating it doesn't start or extend a session. If no session exists yet, the next
  chat message adopts the context. When a session expires, its context is not sent with later
  requests, and the next update starts from an empty context. `MobileCore.resetIdentities()` also
  clears it, as does showing chat with a different ECID, server, datastream, region or surfaces.
- **Timing:** A chat message captures the context when it's sent. Updates made after that don't
  change a message that's already in flight.
- **Voice conversations:** A voice conversation captures the context once, when it starts. The
  service uses that context for every spoken turn and every prompt suggestion tapped during the
  conversation, and the Query Submitted event for a tapped suggestion carries the same context.
  Updates made during the conversation apply from the next voice conversation or typed message.
- **Data handoffs:** The handoff's `xdmFields` are deep-merged over the held context, and the
  handoff values win. `NSNull()` in a handoff is sent as JSON null rather than removing a key. The
  held context itself isn't changed.
- **Visibility:** The context is included in the **Brand Concierge Query Submitted** Event Hub
  event, so Assurance and other listening extensions can read it. The SDK doesn't forward it to
  Edge tracking.

---

## Authentication

If your backend requires proof of the user's identity, register a token provider to supply an app-minted authentication token. Brand Concierge attaches it to every chat and feedback request until the provider is cleared. It's also sent when a voice conversation starts, but the voice agent doesn't receive it yet.

The provider closure is `async`, so it serves both integration styles with the same API:

```swift
import AEPBrandConcierge

// Synchronous — you keep the current token in memory:
Concierge.setAuthTokenProvider {
    myAuthTokenCache.currentToken // return the current token, or nil to send the turn without one
}

// Asynchronous — you mint or refresh on demand:
Concierge.setAuthTokenProvider {
    await myAuthTokenCache.freshToken()
}

// Raise the timeout if minting the token can take longer than the 3-second default:
Concierge.setAuthTokenProvider(timeout: 8) {
    await myAuthTokenCache.freshToken()
}
```

Register the provider once, typically alongside extension registration during app setup. Pass `nil` to `setAuthTokenProvider(_:)` to clear a previously registered provider.

- The provider is consulted once per turn (chat and feedback) and when a voice conversation starts — the token is never cached, so refreshed or rotated tokens are picked up on the next turn. The SDK `await`s the closure on a background task, so it never blocks the UI, whether it returns instantly or performs asynchronous work.
- Returning `nil` or a blank value — or not returning within the timeout (`3` seconds by default; adjust with the `timeout:` parameter) — sends the turn without a token rather than failing it (a token that never resolves can't stall the conversation). The token travels as its own request-body field — never as an `Authorization` header, and never merged into the identity payload.
- Supply only the opaque, app-minted token your backend expects. Never pass a raw Auth0 (or other identity-provider) token — the SDK attaches the value verbatim and must never receive the underlying credential.

---

## Data Handoff

Sometimes the app needs to hand the SDK data that didn't originate from something the user typed or said in chat — for example, the result of a native checkout flow that completed entirely outside the chat UI. `Concierge.sendDataHandoff(...)` forwards that data into the agent pipeline (Brand Concierge / Product Advisor) directly.

```swift
import AEPBrandConcierge

Concierge.sendDataHandoff(
    routingHint: "successful-checkout",
    xdmFields: [
        "commerce": ["order": ["purchaseID": orderId, "priceTotal": 129.99, "currencyCode": "USD"]]
    ],
    localMessage: "Your order is confirmed!"
) { accepted, rejectReason in
    // accepted == true  -> the SDK received and validated the payload's shape.
    // accepted == false -> rejected; check rejectReason and fix the payload before retrying.
}
```

#### `Concierge.sendDataHandoff(routingHint:xdmFields:localMessage:completion:)`

- **`routingHint`**: A keyword consumed only by Brand Concierge's current phrase-based router (e.g. `"successful-checkout"`) — the end user never sees it, and it is not conversational content. Defaults to empty, which is appropriate when `xdmFields` carries the routing context on its own.
- **`xdmFields`** *(required)*: Arbitrary XDM-shaped data merged into the root of the XDM object the SDK forwards alongside the routing hint — an ordinary nested dictionary, e.g. `["commerce": ["order": ["purchaseID": "123"]]]`. Must be non-empty, follow the [XDM context](#xdm-context) value rules, and must not use `identityMap` as a top-level key (reserved by the SDK). These fields are deep-merged over any held XDM context.
- **`localMessage`**: Optional text rendered immediately in the chat transcript as a local, non-networked message, distinct from the data forwarded to Brand Concierge. `nil`/empty -> nothing shown locally; the conversation only gets whatever Product Advisor eventually replies with.
- **`completion`**: Optional closure called exactly once with the outcome, on the main actor, and always within 60 seconds — a handoff turn is bounded on both ends, so the callback can't be left hanging by a slow or stalled backend. It receives a `Result<Void, ConciergeDataHandoffError>`. `.success` means Brand Concierge completed the turn and its response was rendered into the transcript — not merely that the payload passed validation. On `.failure`, the error is a typed `ConciergeDataHandoffError`:

  | Error | `code` | Meaning |
  | --- | --- | --- |
  | `missingEventData` | `missing_event_data` | No payload arrived at all — an internal wiring issue, not something a caller can trigger directly. |
  | `emptyXdmFields` | `empty_xdm_fields` | `xdmFields` was empty. |
  | `invalidXdmFieldValue` | `invalid_xdm_field_value` | `xdmFields` contained a value that isn't JSON-serializable. |
  | `reservedKeyCollision` | `reserved_key_collision` | `xdmFields` used a reserved top-level key (e.g. `identityMap`). |
  | `noActiveSession` | `no_active_session` | No Concierge chat session was active, or the existing one had expired. Show or resolve a session, then retry. |
  | `chatInProgress` | `chat_in_progress` | Another turn is already being processed. Nothing was started or rendered; retry once the chat is idle. |
  | `deliveryFailed(String?)` | `delivery_failed` | Brand Concierge returned an error or the request couldn't be completed. Carries the underlying service detail when available. |
  | `emptyResponse` | `empty_response` | The stream completed with no renderable content. |
  | `deliveryTimeout` | `delivery_timeout` | The backend produced no response at all within 10 seconds, or the turn ran past its 60-second ceiling. A turn that is actively streaming is never cut off at the 10-second mark, so a slow-but-healthy reply still renders. The in-flight request is cancelled, so a retry starts a clean turn rather than racing the original. Distinct from `deliveryFailed` so a slow turn can be retried without retrying a rejected one. |
  | `noResponse` | `no_response` | The extension itself never responded — an internal failure, distinct from the backend timing out, which reports `deliveryTimeout`. |

  `code` is a public, stable identifier intended for analytics and crash reporting, so an app can
  report a failure without switching over every case. They are a stable contract and will not
  change for an existing case.

  A failed handoff leaves **nothing** in the chat transcript: the streaming placeholder is removed
  and the chat returns to idle. A handoff is initiated by app code, not by the user, so an error
  bubble would appear unprompted for something the user never asked for. Any `localMessage` already
  rendered stays, since the user has seen it.

  This means the app owns the failure UX. If a failed handoff needs to be visible, present it in
  app UI on `.failure` - the SDK will not show it. (This is the inverse of a user-typed turn, where
  the SDK does render the failure because the user is waiting on a visible answer.)

---

## Native card renderers

Register a SwiftUI renderer by its `rendererId`. Only elements with `"type": "custom"` are matched;
each element's `rendererId` selects its renderer, so one response can contain multiple custom
renderers alongside built-in element types. Built-in types always keep their built-in rendering,
even when a renderer ID has the same value as the built-in type. Each matched custom element becomes
its own card, at its natural height and the full transcript width. Custom `entity_info` is opaque
renderer-owned data and is never rendered as a built-in card. An unregistered custom element is
omitted and a warning is logged.

```swift
import SwiftUI
import AEPBrandConcierge

// Once at app start, after MobileCore setup.
Concierge.registerCardRenderer(rendererId: "myapp.appointment") { element, cardContext, saveState in
    AnyView(AppointmentCard(element: element, cardContext: cardContext, saveState: saveState))
}
```

#### `Concierge.registerCardRenderer(rendererId:_:)`

- **`rendererId`** *(required)*: The exact, case-sensitive ID used by a custom response element.
  Blank registration IDs are ignored. A custom element must include a nonblank string
  `rendererId`; otherwise it is dropped and a warning is logged. Registering the same ID again
  replaces its renderer for cards created afterwards; existing cards keep their renderer.
- **`renderer`** *(required)*: A `ConciergeCardRenderer` that returns the card as an `AnyView`.

The renderer receives:

- **`element`**: The complete element JSON, including unknown fields and `NSNull` values. Numbers
  are `NSNumber`s that you can read with `as? Int` or `as? Double`. Non-integer numbers and integers
  outside the 64-bit range are `NSDecimalNumber`s; read them directly when precision matters.
  The optional payload `rendererContext` is metadata inside this dictionary (for example
  `element["rendererContext"] as? [String: Any]`). The SDK doesn't validate your fields, so handle
  missing or unexpected values. The SDK preserves custom `entity_info` and `rendererContext`
  unchanged within the element safety limits, including when a renderer isn't registered.
- **`cardContext`**: The SDK's card state and flags, rebuilt on every render. This is separate from
  the payload's `element["rendererContext"]`:

  | Key | Value |
  | --- | --- |
  | `cardId` | Stable ID for this card |
  | `sequence` | `Int`. The card's activation order in the chat: increases in transcript order and is never reused. Compare it only between cards of the same chat. |
  | `isLatest` | `true` while this is the newest card of its `rendererId` in the chat |
  | `isBusy` | `true` while a chat or data handoff turn is in progress |
  | `isStale` | Currently always `false`; reserved for possible future session-expiry handling. Session expiry or replacement does not mark cards stale. |
  | `sessionId`, `conversationId`, `interactionId` | IDs of the response that created the card; each may be absent |
  | `state` | The card's last saved state, if any |

- **`saveState`**: Replaces the card's private state, which comes back in `cardContext["state"]` on the
  next render. To change one key, merge with the current state first. It can be called from any
  thread, is applied on the main thread, and is never sent to Brand Concierge. State lasts as long
  as the chat's transcript, including while the row is off screen, and isn't persisted across app
  restarts. `MobileCore.resetIdentities()` removes the chat's native cards together with their rows,
  and saves made after a card is removed are ignored.

Element JSON and saved state must be JSON within a depth of 64 and 100,000 values. An element that
exceeds these limits, contains a number that can't be represented exactly, or reuses another
element's `id` for the same `rendererId` in the same response is omitted with a warning. IDs are
deduplicated independently for each renderer; elements without an ID use their position within the
response, scoped by `rendererId`. Invalid saves are logged and ignored.

When a response renders a native card, its prompt suggestions appear below the response's built-in
product card, or below its last native card if it has no product card. Native cards don't emit the
`concierge:cards:rendered` tracking event; track their impressions in the app.

To style cards with your own theme values, read them from the chat's theme with
`@Environment(\.conciergeTheme)`, for example `theme.cssVariables["--myapp-accent-color"]`. See
[App-owned CSS variables](./style-guide.md#app-owned-css-variables).

### Card actions

Cards talk back to Brand Concierge with the existing APIs: [`sendDataHandoff`](#data-handoff)
starts a turn with data, and [`updateXDMContext`](#xdm-context) holds committed facts that later
turns need. Keep drafts and unsubmitted input in `saveState`, not in the XDM context, which is sent
with every later turn.

Each card gates its own controls:

- Disable `sendDataHandoff` controls while `isBusy` or `isStale`, and on tap, since `isBusy` can lag
  a tap. Re-enable them in the completion handler if the turn never started.
- Read `isBusy`, `isStale` and `isLatest` from the current `cardContext` instead of copying them into
  `@State`.
- Checking `isStale` prepares for possible future staleness support; it does not currently cancel
  asynchronous actions. Manage cancellation in the app when needed.
- Keep workflow flags such as `confirmed` in `saveState`, so recreating the view never sends an
  action again. The SDK doesn't deduplicate handoffs.
- Call SDK APIs and `saveState` from actions and completion handlers, never from `body`.

Card order comes from the SDK, not the view lifecycle. SwiftUI doesn't create transcript rows in
transcript order, so the card whose `onAppear` ran last isn't necessarily the newest. Use `isLatest`
when only the newest card of a renderer ID should be actionable, and `sequence` for other cross-card rules.
Older cards stay active unless the card disables its own controls.

```swift
struct AppointmentCard: View {
    let element: [String: Any]
    let cardContext: [String: Any]
    let saveState: ([String: Any]) -> Void

    /// Covers only the moment between a tap and the next render.
    @State private var isPending = false

    private var state: [String: Any] { cardContext["state"] as? [String: Any] ?? [:] }
    private var isConfirmed: Bool { state["status"] as? String == "confirmed" }
    private var canAct: Bool {
        cardContext["isLatest"] as? Bool == true
            && cardContext["isBusy"] as? Bool != true
            && cardContext["isStale"] as? Bool != true
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(element["title"] as? String ?? "Appointment").font(.headline)
            if isConfirmed {
                Text("Confirmed")
            } else {
                Button("Confirm", action: confirm)
                    .disabled(!canAct || isPending)
            }
        }
        .padding()
    }

    private func confirm() {
        guard canAct, !isPending else { return }
        isPending = true
        let previousState = state
        // saveState replaces the whole dictionary, so merge first.
        saveState(state.merging(["status": "confirmed"]) { _, new in new })
        Concierge.sendDataHandoff(
            routingHint: "confirm-appointment",
            xdmFields: ["_myapp": ["appointmentId": element["id"] as? String ?? ""]]
        ) { result in
            isPending = false
            switch result {
            case .failure(.chatInProgress), .failure(.noActiveSession):
                saveState(previousState) // The turn never started, so the user can try again.
            default:
                break // The request was sent; stay confirmed rather than risk a duplicate.
            }
        }
    }
}
```

---

## Basic usage

### Data handoff

Use `Concierge.sendDataHandoff(...)` when an app flow such as checkout has native
transaction data that should be forwarded into the existing Concierge conversation:

```swift
Concierge.sendDataHandoff(
    routingHint: "successful-checkout",
    xdmFields: [
        "commerce": [
            "order": [
                "purchaseID": order.id
            ]
        ]
    ],
    localMessage: "Your order is confirmed!"
) { result in
    switch result {
    case .success:
        analytics.track("concierge_handoff_delivered")

    case .failure(let error):
        // `code` is stable, so reporting needs no per-case mapping.
        analytics.track("concierge_handoff_failed", ["code": error.code])

        switch error {
        case .chatInProgress, .deliveryTimeout:
            pendingHandoff = order          // safe to retry
        case .noActiveSession:
            Concierge.show(surfaces: surfaces)
            pendingHandoff = order
        case .deliveryFailed, .emptyResponse, .noResponse:
            // Nothing was rendered in the transcript, so the app owns this failure.
            showCheckoutBanner("We couldn't load your recommendations.")
        case .missingEventData, .emptyXdmFields, .invalidXdmFieldValue, .reservedKeyCollision:
            assertionFailure("Bad handoff payload: \(error.localizedDescription)")
        }
    }
}
```

The handoff requires an active Concierge session, but the chat does not need to be
visible while the app is collecting checkout data. The checkout screen can be
dismissed after submitting the handoff so the existing Concierge session displays
the local message and the streamed Brand Concierge/Product Advisor response.

The callback completes after the forwarding stream finishes, reporting either the
delivered response or the first error encountered along the way. A handoff submitted
while another chat turn is still processing, or while a voice conversation is running,
is rejected immediately with `ConciergeDataHandoffError.chatInProgress`; the SDK does
not queue or retain it, and nothing is rendered for the rejected handoff — not even
`localMessage`. The host app owns the retry and can resubmit the same handoff once the
in-flight turn finishes, whether it succeeded or failed, or once the voice conversation
ends. An empty `routingHint` is allowed when the XDM fields
provide the necessary routing context.

### API reference

Brand Concierge requires a list of **surface identifiers** to resolve the correct chat configuration on the BC server. Every chat session is started with surfaces, either directly via `show(...)` / `present(on:...)` or, when using the built-in floating button, via the value stored by `wrap(...)`.

#### `Concierge.wrap(_:surfaces:title:subtitle:hideButton:handleLink:)`

> [!IMPORTANT]: The `surfaces`, `title`, `subtitle`, and `handleLink` parameters on `wrap(...)` only apply when chat is triggered via the built-in floating button. When chat is triggered via `Concierge.show(...)` or `Concierge.present(on:...)`, the values passed to those APIs are used instead.

- **`content`** *(required)*: The SwiftUI content to wrap.
- **`surfaces`**: Surfaces for the chat session. Sent to the Brand Concierge server to resolve the chat configuration.
- **`title`**: Header title text shown at the top of the chat.
- **`subtitle`**: Header subtitle text shown at the top of the chat.
- **`hideButton`**: When `true`, hides the built-in floating button so chat can be triggered from custom host-app UI. Defaults to `false`.
- **`handleLink`**: Optional callback invoked before the SDK's default link routing. Return `true` to claim the URL; return `false` to let the SDK handle it normally.

#### `Concierge.show(surfaces:title:subtitle:speechCapturer:textSpeaker:handleLink:)`

- **`surfaces`** *(required)*: Surfaces for this chat session. Sent to the Brand Concierge server to resolve the chat configuration.
- **`title`**: Header title text shown at the top of the chat for this session.
- **`subtitle`**: Header subtitle text shown at the top of the chat for this session.
- **`speechCapturer`**: Custom `SpeechCapturing` implementation. If `nil`, the SDK creates the default speech capturer internally.
- **`textSpeaker`**: Custom `TextSpeaking` implementation. If `nil`, text to speech is disabled.
- **`handleLink`**: Optional callback invoked before the SDK's default link routing. Return `true` to claim the URL; return `false` to let the SDK handle it normally.

#### `Concierge.present(on:surfaces:title:subtitle:speechCapturer:textSpeaker:handleLink:)`

- **`on presentingViewController`** *(required)*: The UIKit view controller that will host the chat UI as a child view controller, filling its view.
- **`surfaces`** *(required)*: Surfaces for this chat session. Sent to the Brand Concierge server to resolve the chat configuration.
- **`title`**: Header title text shown at the top of the chat for this session.
- **`subtitle`**: Header subtitle text shown at the top of the chat for this session.
- **`speechCapturer`**: Custom `SpeechCapturing` implementation. If `nil`, the SDK creates the default speech capturer internally.
- **`textSpeaker`**: Custom `TextSpeaking` implementation. If `nil`, text to speech is disabled.
- **`handleLink`**: Optional callback invoked before the SDK's default link routing. Return `true` to claim the URL; return `false` to let the SDK handle it normally.

#### `Concierge.setVoiceTransport(_:)`

- **`transport`**: The app's `VoiceTransport`, which carries voice conversation audio, or `nil` to turn voice conversations off. Applies to chats that are already open and to chats opened later; a running voice conversation keeps the transport it started with. Can be called from any thread. See [Optional: voice conversations](../getting-started.md#optional-voice-conversations).

### Option A - Manual API call (no floating button)

Use this for full control over where the entry point lives.

1) Wrap the root content and hide the built in button:

```swift
Concierge.wrap(AppRootView(), surfaces: ["my-surface"], hideButton: true)
```

2) Trigger chat from custom host-app UI:

```swift
Button("Chat") {
    Concierge.show(surfaces: ["my-surface"], title: "Concierge", subtitle: "Powered by Adobe")
}
```

### Option B - Floating button (built in)

Use this for a drop-in entry point.

```swift
Concierge.wrap(AppRootView(), surfaces: ["my-surface"]) // hideButton defaults to false
```

This renders a floating button in the bottom trailing corner; tapping it calls `Concierge.show(surfaces:)`.

### Closing the UI

From code, the overlay can be dismissed with:

```swift
Concierge.hide()
```

### UIKit usage

Use this for UIKit-based apps that present Concierge from a `UIViewController`.

#### Present the chat UI

Call `Concierge.present(on:surfaces:title:subtitle:)` from the view controller that should host the chat UI:

```swift
import AEPBrandConcierge

final class MyViewController: UIViewController {
    @objc private func openChat() {
        Concierge.present(on: self, surfaces: ["my-surface"], title: "Concierge", subtitle: "Powered by Adobe")
    }
}
```

#### Dismiss the chat UI

To dismiss the presented UI, call:

```swift
Concierge.hide()
```

---

## Link Handling

### Universal links

To have the SDK open http/https URLs natively in the host app instead of the in-app WebView, configure [Associated Domains](https://developer.apple.com/documentation/bundleresources/entitlements/com_apple_developer_associated-domains) for the app and host an `apple-app-site-association` file on the associated domain. When the domain is verified, tapping a link for that domain in the chat will navigate within the app instead of the WebView.

Alternatively, use the `handleLink` callback to intercept specific domains and handle them with custom navigation logic without requiring domain verification.

### Default behavior

When a user taps a link in the chat, the SDK routes it through `ConciergeLinkHandler` using the following flow:

1. **Custom scheme URLs** (e.g. `myapp://`, `mailto:`, `tel:`) — opened immediately via the system (deep link).
2. **http/https URLs** — the system is first asked to open the URL as a universal link. If the host app has registered the URL's domain via [Associated Domains](https://developer.apple.com/documentation/bundleresources/entitlements/com_apple_developer_associated-domains), the app handles the navigation natively. Otherwise, the URL falls back to the in-app WebView overlay.

**Default link handling flow:** `handleLink` callback (if provided) -> deep link / universal link check -> WebView overlay.

### Custom link handling

All three public APIs accept an optional `handleLink` closure that is called before the SDK's default routing. Return `true` to claim the URL (the SDK takes no further action). Return `false` to let the SDK handle it normally.

#### SwiftUI — `Concierge.wrap()`

```swift
Concierge.wrap(
    AppRootView(),
    surfaces: ["my-surface"],
    hideButton: true,
    handleLink: { url in
        if url.scheme == "myapp" {
            Concierge.hide()
            // Navigate to in-app destination
            return true
        }
        return false
    }
)
```

#### SwiftUI — `Concierge.show()`

```swift
Concierge.show(
    surfaces: ["my-surface"],
    title: "Concierge",
    subtitle: "Powered by Adobe",
    handleLink: { url in
        if url.host == "myapp.example.com" {
            Concierge.hide()
            return true
        }
        return false
    }
)
```

#### UIKit — `Concierge.present(on:)`

```swift
Concierge.present(
    on: self,
    surfaces: ["my-surface"],
    title: "Concierge",
    subtitle: "Powered by Adobe",
    handleLink: { url in
        if url.scheme == "myapp" {
            Concierge.hide()
            // Navigate using UIKit navigation
            return true
        }
        return false
    }
)
```

When `handleLink` returns `true`, the SDK does not open the WebView overlay or perform any further link routing. When it returns `false` or is not provided, the SDK uses the default flow (deep link check -> universal link check -> WebView overlay).

### CTA summary

A standalone CTA button (`entity_info.primary`) carries `text` (the label), `url` (the destination), and an optional `summary` (for example, a conversation summary for a support handoff). The summary is never displayed. When the user taps the button, the SDK appends it to the destination URL as a percent-encoded `summary` query parameter:

```json
"primary": {
  "text": "Chat now",
  "url": "https://www.example.com/support",
  "summary": "The customer asked about a refund for order 12345."
}
```

opens `https://www.example.com/support?summary=The%20customer%20asked%20about%20a%20refund%20for%20order%2012345.`

- The summary is trimmed and appended only when it is a non-blank string.
- Only `http` and `https` URLs are modified; any other URL (for example `tel:` or `myapp://`) opens unchanged. The summary is added to any existing query and placed before any `#fragment`.
- If adding the summary would make the URL longer than 2,048 characters (measured after percent-encoding), the summary is left out and the original URL opens unchanged. The summary is never cut.
- If the URL already has a `summary` query parameter (matched case-insensitively, including percent-encoded names), the existing value is kept and the URL opens unchanged.
- CTA buttons whose `text` or `url` is missing or blank are not shown.
- CTA buttons without a summary, and product card actions, open exactly the URL the backend sent, as before.
- Your `handleLink` callback receives the URL **with** the summary appended.
- The `CTA Button Clicked` and `Link Clicked` tracking events report the original URL, without the summary.

> **Privacy:** Query parameters can appear in browser history, server logs, and referrer headers. Keep sensitive personal data out of summaries, and only use them with brand-owned destination pages.

### In-app WebView overlay link handling

Links clicked *inside* the in-app WebView overlay (ex: links on a page that has already loaded in the overlay) follow their own routing rules, independent of the `handleLink` callback:

- **`http` / `https` / `about` URLs**: Loaded within the WebView.
- **Non-web schemes** (ex: `mailto:`, `tel:`, `sms:`, `myapp://`): The WebView cancels the navigation and forwards the URL to the system via `UIApplication.open`, which routes it to the appropriate handler app (Mail, Phone, Messages, a custom deep-link destination, etc.).

No additional configuration is required for this behavior. Universal-link forwarding for in-chat links (the `handleLink` -> universal link -> WebView fallback described above) applies only to links tapped in chat messages; it is not re-evaluated for links inside an already loaded WebView page.